From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 19:07:33 +0100
Subject: [PATCH] mm/readahead: skip read_pages() on cache hits with no
 pending I/O
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-perf-readahead-empty-batch-v1-1-70940599ad55@gmail.com>
X-B4-Tracking: v=1; b=H4sIAORqKWsC/yWNwQrDIBBEfyXsuUvV0BT6K6UHNWu1oJXVhJaQf
 6+ml4E3DG82KMSBCtyGDZjWUMI7NZCnAazX6UkY5saghJqkUhIzsUMmPWvfAinm+kWjq/U4KjJ
 iupjraAU0QWZy4XPI748/l8W8yNZu7AujC6FhnazvVcfz6grGePzAvv8A6FtJnqEAAAA=
X-Change-ID: 20261221-perf-readahead-empty-batch-32eb065b73c0
To: "Matthew Wilcox (Oracle)" <willy@infradead.org>, 
 Jan Kara <jack@suse.cz>, Andrew Morton <akpm@linux-foundation.org>
Cc: linux-fsdevel@vger.kernel.org, linux-mm@kvack.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797876461; l=2655;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=2C20SLVKKqpTXsA/1TJoEfQF1GIOuV4NtUIP8VsEnS8=;
 b=VQJBAT21Wj5mqQlvu32vOkBj9JFOf9Di4Y629qwM36Ye9FwoFnMjEh1Qm1957lvnLATSmkQ7N
 H45km5lDN5mCHU5eqW9+hMDyKIHMNagiK6AoCgNQ5pm+EnROlxdUjYR
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a cache hit, page_cache_ra_unbounded() calls read_pages() to
submit any folios accumulated before the hit. For a run of cached
pages, only the first hit can have anything to submit.

read_pages() already returns early for an empty batch, but both GCC
and Clang kept it out of line and set up its stack frame before
checking the count. Check readahead_count() at the cache hit too.
This avoids 32 empty calls in the loop for a fully cached 128 KiB
request with 4 KiB folios.

I timed repeated POSIX_FADV_WILLNEED calls on a fully cached ext4
file in x86-64 KVM guests on a Ryzen 7 9800X3D. Median reductions in
elapsed time per call across paired boots were

                         128 KiB     2 MiB
  GCC 16.2                 16.6%     18.0%
  Clang 23.1               11.2%     16.8%
  Clang 23.1 ThinLTO        4.7%     11.5%

With GCC the median time per 128 KiB call fell from 203 to 170 ns.
A hit that does flush a batch now tests the count twice. In a
follow-up test with 64-page requests, alternating cached and missing
pages took 0.4% longer on ext4 with Clang. A cached second half took
0.7% longer on ext2 with Clang ThinLTO.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
I used a single vCPU and 4 KiB pages on a7074f67f842. I set
read_ahead_kb to 2048 on the RAM disk backing ext4, read an 8 MiB
file into cache and timed advice starting at offset zero. I took
the median of seven batches per boot after one warmup batch, with
8000 calls per batch at 128 KiB and 727 at 2 MiB. I balanced boot
order on each host CPU across 20 pairs per compiler and 12 for ThinLTO.
The first two builds used frame pointers. The ThinLTO build also
changed other settings, including ORC unwinding and preemption.

Replaying MADV_WILLNEED over 47 cached LibreOffice files on an
NVMe-backed ext4 guest disk took 67 us before and 51 us after with
GCC.
---
 mm/readahead.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/mm/readahead.c b/mm/readahead.c
index 6e5563290287ed..a0cf0dada3d039 100644
--- a/mm/readahead.c
+++ b/mm/readahead.c
@@ -279,7 +279,8 @@ void page_cache_ra_unbounded(struct readahead_control *ractl,
 			 * have a stable reference to this page, and it's
 			 * not worth getting one just for that.
 			 */
-			read_pages(ractl);
+			if (readahead_count(ractl))
+				read_pages(ractl);
 			ractl->_index += min_nrpages;
 			i = ractl->_index - index;
 			continue;

---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261221-perf-readahead-empty-batch-32eb065b73c0

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

