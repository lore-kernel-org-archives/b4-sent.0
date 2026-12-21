From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 11:22:28 +0100
Subject: [PATCH] mm/madvise: skip the shmem swapin walk when nothing is
 swapped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-submit-shmem-willneed-zero-v1-1-fcbdd62406dd@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOP9KGsC/yWMwQ6CMBBEf4Xs2Y3SAyT+ivFAy1TW0EK6gEbCv
 9tq5vQmM28nRRIoXaudEjZRmWKG+lSRG7r4AEufmczFNLUxNetqgyysQ0Dgl4xjBHr+IE3ce2t
 y2qb1oCyYE7y8f/Lb/c/5/YRbirEsbKdgm7rohlIVPG9eOQSekTwdxxdAosmroQAAAA==
X-Change-ID: 20261221-submit-shmem-willneed-zero-dfb2b2b767fe
To: Lorenzo Stoakes <ljs@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, 
 Suren Baghdasaryan <surenb@google.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: Vlastimil Babka <vbabka@kernel.org>, 
 Shakeel Butt <shakeel.butt@linux.dev>, Pedro Falcato <pfalcato@suse.de>, 
 David Hildenbrand <david@kernel.org>, Jann Horn <jannh@google.com>, 
 linux-mm@kvack.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797848551; l=2457;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=exjJu2s4UjgyeUzbV+n+p69FdW4ZcIuCN5dCiqFH+/k=;
 b=1gS86eg1PImeZSiRB//ebSGJ+52MWMIGNxCNvzArEzGwlouGq1fClkUJGWK+m5hB3ITJJHhbp
 oTziQRydSSIAF3sfgS1EIV3vA/Vh1/bVq3WiCbExQlY6g1nlXHm+gg5
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MADV_WILLNEED walks the shmem page cache looking for swap entries
even when all populated folios are resident. Check the inode's
swap count first, as shmem_swap_usage() does.

Shmem increments the count before publishing swap entries. The
lockless check can miss a concurrent swapout, just as the walk can
miss one after passing its index. This is best-effort prefetch.
Keep the private CoW walk and the LRU drain in madvise_willneed().

I timed repeated MADV_WILLNEED calls on resident ranges of a shared
256 MiB memfd populated at 4 KiB intervals. The table shows median
ns per call over 24 pairs of boots on a Ryzen 7 9800X3D with one
pinned KVM vCPU. I alternated the boot order between pairs.

    Range     before     after
   64 KiB        109        77
    1 MiB        520        76
   16 MiB       7107        80
  256 MiB     112633       129

With pages swapped out elsewhere in the same object, advising a
resident 16 MiB range still took about 7.1 us in both kernels.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
For the resident ranges I took the median of seven batches per boot.

I also timed advice plus first touch of 16 MiB swapped to zram.
The median slowdown was 2% across pairs with one cycle per boot
and a zram stats read between the two timed intervals.

With 11 measured cycles per boot and no intervening stats read,
total time rose 1.1% in separate builds and fell 0.5% when I toggled
the check at boot in the same image. Both 95% bootstrap intervals
for total time included zero change. First touch alone took 0.7%
longer in the separate builds.

I also checked private CoW swapin, concurrent pageout, swapoff and
readback with shmem huge pages.
---
 mm/madvise.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/mm/madvise.c b/mm/madvise.c
index ebb4ce7daf6cb1..adbd756993a168 100644
--- a/mm/madvise.c
+++ b/mm/madvise.c
@@ -249,6 +249,10 @@ static void shmem_swapin_range(struct vm_area_struct *vma,
 	struct folio *folio;
 	struct swap_io_ctx ctx = {};
 
+	/* No swap entries to prefetch in this shmem object. */
+	if (!READ_ONCE(SHMEM_I(mapping->host)->swapped))
+		return;
+
 	rcu_read_lock();
 	xas_for_each(&xas, folio, end_index) {
 		unsigned long addr;

---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261221-submit-shmem-willneed-zero-dfb2b2b767fe

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

