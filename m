From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 08:54:18 -0600
Subject: [PATCH] mm/rmap: batch TLB flushes in page_vma_mkclean_one()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mm-rmap-mkclean-batch-tlb-v1-1-c41dd0132d1a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJkPOWsC/x3MwQqEIBCA4VeJOTegbmzaq8QezB1rKC00loXw3
 ZOO3+H/L8iUmDIMzQWJfpx5jxWybcAtNs6E/K0GJVQvpFAYAqZgDwyr28hGnOzpFjy3CTsjvXb
 m9TZaQ+2PRJ7/z3v8lHIDixQsPGsAAAA=
To: ljs@kernel.org, david@kernel.org, akpm@linux-foundation.org
Cc: lance.yang@linux.dev, linux-mm@kvack.org, riel@surriel.com, 
 vbabka@kernel.org, harry@kernel.org, willy@infradead.org, 
 liam@infradead.org, linux-kernel@vger.kernel.org, 
 Fedor Truntsev <ftruncev@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798901657; l=5642;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=GRts7LAwE1crk2HAJKhMo0Qdy/sNrjfw8/er05kUj1g=;
 b=ndQaC7AUqYE0sgJgyrJa/J2o3BbdYbrmT8U20oJn11jkauxDz6BPZNUr0qpKbkQbvMoI8/n5A
 ya+XHxZUO5MAunepUnw1JBTqvs9Crmm9Ox83EFCBWrgFto/jZ5+3+Dt
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When cleaning a PTE-mapped large folio (via folio_mkclean()) or a
multi-page range (via mapping_wrprotect_range()), page_vma_mkclean_one()
currently calls ptep_clear_flush() on every single PTE inside the
page_vma_mapped_walk() loop while holding the PTE spinlock.

On multi-CPU processes with shared file mappings, writeback / fsync() /
msync() of a single 2 MiB large folio fires up to 512 synchronous
cross-CPU TLB shootdown IPIs under the PTE lock.

On architectures that use the generic ptep_clear_flush()
(!defined(__HAVE_ARCH_PTEP_CLEAR_FLUSH)), batch PTE TLB invalidations
when pvmw->nr_pages > 1 following the same pattern as
mm/mapping_dirty_helpers.c:

- Bracket the walk with inc_tlb_flush_pending(mm) /
  dec_tlb_flush_pending(mm) so concurrent walkers observe the pending
  flush.
- Use ptep_get_and_clear() + set_pte_at() inside the loop and track the
  dirty/writable virtual address span [flush_start, flush_end).
- Perform a single flush_tlb_range() after releasing the PTE lock and
  before mmu_notifier_invalidate_range_end(&range) (flushing the full
  range if mm_tlb_flush_nested(mm) is set; single-page walkers also
  check mm_tlb_flush_pending(mm)).
- Preserve single-page (pvmw->nr_pages == 1) and arch-specific
  ptep_clear_flush() behavior unchanged.

Tested on Linux 7.4.0 x86_64 KVM (AMD Ryzen 9 7950X, 16 vCPU,
CONFIG_TRANSPARENT_HUGEPAGE=y, CONFIG_LOCKDEP=y, 0 warnings) with 16
threads sharing an mm, dirtying a 32 MiB MAP_SHARED file on Btrfs and
running msync(MS_SYNC) across 5 rounds (2 interleaved pairs):

  Pair 1:
    Before: 21684.56 ms (4336.91 ms/rnd) | TLB IPIs: 289,909 (57,981/rnd)
    After:    441.66 ms (  88.33 ms/rnd) | TLB IPIs:   3,883 (   776/rnd)
            (49.1x faster msync, 74.7x fewer TLB shootdown IPIs)

  Pair 2:
    Before: 15359.04 ms (3071.81 ms/rnd) | TLB IPIs: 310,851 (62,170/rnd)
    After:    524.41 ms ( 104.88 ms/rnd) | TLB IPIs:   4,120 (   824/rnd)
            (29.3x faster msync, 75.4x fewer TLB shootdown IPIs)

Verified data integrity with a 12-thread concurrent dirty-write +
4-thread concurrent msync(MS_SYNC) stress test followed by post-msync
write-protect re-dirtying and drop_caches=3 disk read-back across 5
rounds (20,480/20,480 pages matched, 0 mismatches, 0 lockdep warnings).

Compiled with W=1 (0 warnings) for CONFIG_TRANSPARENT_HUGEPAGE=y/n and
CONFIG_MMU_NOTIFIER=y/n.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
mm/rmap: batch TLB flushes in page_vma_mkclean_one()
---
 mm/rmap.c | 44 +++++++++++++++++++++++++++++++++++++++++---
 1 file changed, 41 insertions(+), 3 deletions(-)

diff --git a/mm/rmap.c b/mm/rmap.c
index 93355f076..e3fb9125e 100644
--- a/mm/rmap.c
+++ b/mm/rmap.c
@@ -1123,16 +1123,26 @@ static int page_vma_mkclean_one(struct page_vma_mapped_walk *pvmw)
 {
 	int cleaned = 0;
 	struct vm_area_struct *vma = pvmw->vma;
+	struct mm_struct *mm = vma->vm_mm;
 	struct mmu_notifier_range range;
 	unsigned long address = pvmw->address;
+#ifndef __HAVE_ARCH_PTEP_CLEAR_FLUSH
+	unsigned long flush_start = ULONG_MAX;
+	unsigned long flush_end = 0;
+	bool batch = pvmw->nr_pages > 1;
+#endif
 
 	/*
 	 * We have to assume the worse case ie pmd for invalidation. Note that
 	 * the folio can not be freed from this function.
 	 */
 	mmu_notifier_range_init(&range, MMU_NOTIFY_PROTECTION_PAGE, 0,
-				vma->vm_mm, address, vma_address_end(pvmw));
+				mm, address, vma_address_end(pvmw));
 	mmu_notifier_invalidate_range_start(&range);
+#ifndef __HAVE_ARCH_PTEP_CLEAR_FLUSH
+	if (batch)
+		inc_tlb_flush_pending(mm);
+#endif
 
 	while (page_vma_mapped_walk(pvmw)) {
 		int ret = 0;
@@ -1154,10 +1164,23 @@ static int page_vma_mkclean_one(struct page_vma_mapped_walk *pvmw)
 				continue;
 
 			flush_cache_page(vma, address, pte_pfn(entry));
+#ifndef __HAVE_ARCH_PTEP_CLEAR_FLUSH
+			if (batch) {
+				entry = ptep_get_and_clear(mm, address, pte);
+				if (pte_accessible(mm, entry)) {
+					flush_start = min(flush_start, address);
+					flush_end = max(flush_end,
+							address + PAGE_SIZE);
+				}
+			} else {
+				entry = ptep_clear_flush(vma, address, pte);
+			}
+#else
 			entry = ptep_clear_flush(vma, address, pte);
+#endif
 			entry = pte_wrprotect(entry);
 			entry = pte_mkclean(entry);
-			set_pte_at(vma->vm_mm, address, pte, entry);
+			set_pte_at(mm, address, pte, entry);
 			ret = 1;
 		} else {
 #ifdef CONFIG_TRANSPARENT_HUGEPAGE
@@ -1179,7 +1202,7 @@ static int page_vma_mkclean_one(struct page_vma_mapped_walk *pvmw)
 			entry = pmdp_invalidate(vma, address, pmd);
 			entry = pmd_wrprotect(entry);
 			entry = pmd_mkclean(entry);
-			set_pmd_at(vma->vm_mm, address, pmd, entry);
+			set_pmd_at(mm, address, pmd, entry);
 			ret = 1;
 #else
 			/* unexpected pmd-mapped folio? */
@@ -1191,7 +1214,22 @@ static int page_vma_mkclean_one(struct page_vma_mapped_walk *pvmw)
 			cleaned++;
 	}
 
+#ifndef __HAVE_ARCH_PTEP_CLEAR_FLUSH
+	if (batch) {
+		if (mm_tlb_flush_nested(mm))
+			flush_tlb_range(vma, range.start, range.end);
+		else if (flush_start < flush_end)
+			flush_tlb_range(vma, flush_start, flush_end);
+	} else if (mm_tlb_flush_pending(mm)) {
+		flush_tlb_range(vma, range.start, range.end);
+	}
+#endif
+
 	mmu_notifier_invalidate_range_end(&range);
+#ifndef __HAVE_ARCH_PTEP_CLEAR_FLUSH
+	if (batch)
+		dec_tlb_flush_pending(mm);
+#endif
 
 	return cleaned;
 }

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-mm-rmap-mkclean-batch-tlb-491f8c936988

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

