MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-jammy-2026-72200-v1-1-10798c0c9691@certik.com>
References: <20261211-jammy-2026-72200-v1-0-10798c0c9691@certik.com>
In-Reply-To: <20261211-jammy-2026-72200-v1-0-10798c0c9691@certik.com>
From: Dickson Wu <dickson.wu@certik.com>
Date: Wed, 03 Jun 2026 17:41:09 +0000
Subject: [SRU][Jammy][PATCH 1/1] ntfs: detect mapping-pairs LCN accumulator
 overflow
To: kernel-team@lists.ubuntu.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797027496; l=2100;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=h33kxYyazO2V8c7iOpVLI6T0r4bn6RyxRWX5ScyyX/w=;
 b=4Rrs2ba5IqgjzcuWH/jhoMQ/eRU2yFg98THTE2PSKNZjY1seVI/QwpxcxGX4qiABXntnNSsyy
 A1FPc7V8UYdAx6ejyODRNLgXajA6/5MS4vJCRmjf7zzVJ+dga2eBuTD
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Samuel Moelius <sam.moelius@trailofbits.com>

The NTFS mapping-pairs parser accumulates relative LCN deltas in a
signed integer.  A corrupted attribute can drive that addition past
the representable range.

One corrupt runlist shape sets the accumulated LCN to S64_MAX and
then adds a delta of 1 in the next mapping-pairs entry.

Signed overflow is undefined and can turn an invalid runlist into a
different set of physical clusters.

Check the LCN addition for overflow before storing the next run.

Cc: stable@vger.kernel.org # v7.1
Assisted-by: Codex:gpt-5.5-cyber-preview
Signed-off-by: Samuel Moelius <sam.moelius@trailofbits.com>
Reviewed-by: Hyunchul Lee <hyc.lee@gmail.com>
Signed-off-by: Namjae Jeon <linkinjeon@kernel.org>

(cherry picked from commit ec4f061f2219e0f0c6465d56d0380bf749235a53)

CVE-2026-72200
Signed-off-by: Dickson Wu <dickson.wu@certik.com>

---
Clean cherry pick.

Tested on 29d6deffc4ca6f73143cae15da680259895be0d6:
Both kernels built fs/ntfs/runlist.o with W=1 and matching diagnostics,
built bzImage and booted under KVM. The initial builds configured
legacy NTFS as a module. The independent boots enabled it as built-in.
The malformed mapping-pairs case was outside runtime coverage.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 fs/ntfs/runlist.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs/runlist.c b/fs/ntfs/runlist.c
index d8e8aa7b5bc0..cbb6576cf725 100644
--- a/fs/ntfs/runlist.c
+++ b/fs/ntfs/runlist.c
@@ -860,7 +860,11 @@ struct runlist_element *ntfs_mapping_pairs_decompress(const struct ntfs_volume *
 			for (deltaxcn = (s8)buf[b--]; b > b2; b--)
 				deltaxcn = (deltaxcn << 8) + buf[b];
 			/* Change the current lcn to its new value. */
-			lcn += deltaxcn;
+			if (unlikely(check_add_overflow(lcn, deltaxcn, &lcn))) {
+				ntfs_error(vol->sb,
+						"LCN overflow in mapping pairs array.");
+				goto err_out;
+			}
 #ifdef DEBUG
 			/*
 			 * On NTFS 1.2-, apparently can have lcn == -1 to
