From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 09:09:38 +0100
Subject: [PATCH] btrfs: count repeated bytes a word at a time in the
 compression heuristic
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-submit-btrfs-compression-heuristic-v1-1-342ea1ad4258@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMHeKGsC/2WNwQrCMBBEf6Xs2cU2hVL8FfGwSbdmxaSSTYtQ+
 u8mevT4hpk3OygnYYVLs0PiTVSWWKA7NeA8xTujTIXBtGbojGlRVxsko81pVnRLeCXWOkLPaxL
 N4tC2/TiS6WmYCIqoVGZ5f0+utx8Xy4NdrubasKSMNlF0vkYVz/8PgSQ+JTIcxwcF8+ysuAAAA
 A==
X-Change-ID: 20261220-submit-btrfs-compression-heuristic-b0388a23a6da
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840582; l=4638;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=pmBEMIHvIPqoqbKNZstkvaJKD4k0NAUXDArgQ64jw0A=;
 b=0vmXKxnBy/Zg8nbosiI2xQvdCpRREwOhJAHF33QwMCe4jEsHZ9VILxmPuNBjhy6xq5CfzXx3Q
 hSenCzy9bTVCijoO5SJfNyhRf0Kzco53YAnxtfYJuaWYYRRABZcv1dz
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A varying header in each record can make the two halves of a sample
differ even when most of the sample is padding. In that case the
compression heuristic builds a histogram and repeatedly increments
the same counter, with each update depending on the previous one.

Load a machine word with memcpy() and compare it with its low byte
replicated across the word. If all bytes match, add the word size
to the counter once. Unroll the short loop that counts mixed words
and count any trailing bytes individually. This gives the same
histogram on either byte order and needs no extra workspace.

For example, consider 128 KiB of 4 KiB records with a 64-byte header
and zero padding. The heuristic samples 16 header bytes and 240
padding bytes per record. On a 64-bit machine this takes at most
1472 counter updates instead of 8192.

I measured buffered writes through fsync in a two-vCPU x86-64 KVM
guest backed by NVMe with compress=zstd. For 64 MiB of records
with pseudorandom headers, elapsed time fell from 23.97 to 21.94 ms
with zero padding (8.5%) and from 23.11 to 21.67 ms with space
padding (6.2%). With one random byte in every eight and zeros
elsewhere it fell from 69.14 to 66.91 ms (3.2%).

Writing a 57.5 MiB SQLite database after clearing alternate rows
took 56.98 ms instead of 58.53 ms (2.6%).

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
I timed 1 MiB buffered writes through file fsync. I took the median
of three trials per boot and report the geometric mean across 16
paired rounds for the generated records and 12 for SQLite.

The Linux source tar and JSON log results were within run-to-run
variation. Two long stalls skewed the random write result (18.7%
slower). In a separate 12-round control the patch was 5.1% faster
and two runs of the same upstream kernel differed by 20.4%.

All 58 tests in the Btrfs compress group of fstests passed on
x86-64. I also booted i386, arm64 and big-endian s390x kernels,
checked compressed extents and compared the files byte for byte
after remounting.

I cross-built fs/btrfs for i386, arm, arm64, riscv64, powerpc64
and s390x. On each target under QEMU I compared the extracted
heuristic with upstream on 203492 cases and checked all 256
histogram bins on another 83968 samples. All matched.
---
 fs/btrfs/compression.c | 35 ++++++++++++++++++++++++++++-------
 1 file changed, 28 insertions(+), 7 deletions(-)

diff --git a/fs/btrfs/compression.c b/fs/btrfs/compression.c
index ad90e14032dbb3..bc08f579312952 100644
--- a/fs/btrfs/compression.c
+++ b/fs/btrfs/compression.c
@@ -21,6 +21,8 @@
 #include <linux/sched/mm.h>
 #include <linux/log2.h>
 #include <linux/shrinker.h>
+#include <linux/unroll.h>
+#include <linux/wordpart.h>
 #include "misc.h"
 #include "ctree.h"
 #include "fs.h"
@@ -1477,6 +1479,31 @@ static u32 byte_set_size(const struct heuristic_ws *ws)
 	return byte_set_size;
 }
 
+/*
+ * Consecutive copies of a byte, such as padding in fixed-size records,
+ * otherwise cause a chain of dependent updates to the same counter.
+ */
+static void count_bytes(struct heuristic_ws *ws)
+{
+	const u8 *data = ws->sample;
+	unsigned long word;
+	size_t i;
+
+	memset(ws->bucket, 0, sizeof(ws->bucket));
+	for (i = 0; i + sizeof(word) <= ws->sample_size; i += sizeof(word)) {
+		memcpy(&word, data + i, sizeof(word));
+		if (word == REPEAT_BYTE((u8)word)) {
+			ws->bucket[(u8)word].count += sizeof(word);
+			continue;
+		}
+		unrolled_full
+		for (u32 j = 0; j < sizeof(word); j++)
+			ws->bucket[data[i + j]].count++;
+	}
+	for (; i < ws->sample_size; i++)
+		ws->bucket[data[i]].count++;
+}
+
 static bool sample_repeated_patterns(struct heuristic_ws *ws)
 {
 	const u32 half_of_sample = ws->sample_size / 2;
@@ -1546,7 +1573,6 @@ int btrfs_compress_heuristic(struct btrfs_inode *inode, u64 start, u64 end)
 	struct list_head *ws_list = get_workspace(fs_info, 0, 0);
 	struct heuristic_ws *ws;
 	u32 i;
-	u8 byte;
 	int ret = 0;
 
 	ws = list_entry(ws_list, struct heuristic_ws, list);
@@ -1558,12 +1584,7 @@ int btrfs_compress_heuristic(struct btrfs_inode *inode, u64 start, u64 end)
 		goto out;
 	}
 
-	memset(ws->bucket, 0, sizeof(*ws->bucket)*BUCKET_SIZE);
-
-	for (i = 0; i < ws->sample_size; i++) {
-		byte = ws->sample[i];
-		ws->bucket[byte].count++;
-	}
+	count_bytes(ws);
 
 	i = byte_set_size(ws);
 	if (i < BYTE_SET_THRESHOLD) {

---
base-commit: 1e61db4fe7c354e8414e0ea90424301678ab0d41
change-id: 20261220-submit-btrfs-compression-heuristic-b0388a23a6da

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

