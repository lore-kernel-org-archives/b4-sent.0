From: Peter Favrholdt <linux@how.dk>
Date: Sun, 27 Dec 2026 15:56:35 +0100
Subject: [PATCH] arm64: hibernate: clean and invalidate pages to PoC across
 snapshot and restore
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-arm64-hibernate-poc-v1-1-244055d0b6b0@how.dk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDtgJm2kvUpxkaSjjmCUiS2Ce
 HfTdvkW/++QWYUzPKodlD+SZU4F5lJBHHzqGeVVDFSTM0QNep3cFQcJrMmvjMscsaE6OOusvd0
 NlHJR7mT7XZ/t3/kdRo7rdwXHcQIpJ5JAdwAAAA==
X-Change-ID: 20261227-arm64-hibernate-poc-720b63633591
To: Catalin Marinas <catalin.marinas@arm.com>, 
 Will Deacon <will@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Len Brown <lenb@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, linux-mm@kvack.org, 
 linux-pm@vger.kernel.org, James Morse <james.morse@arm.com>, 
 Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798383394; l=4981;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=xqfWxk5mndqKYhNlQL8yQFkgRtFENJ7nzL5CE6DcdQ4=;
 b=gp9HHrucZhyOJp1yJhKsqa7xPgJJz66xahdUEDs5PEBEAyDpCxUXz6igDZb61hA70AMuOpwP0
 m+OzDkq7Cb3DFKt3hco3QVLEffjubE1TdrhgVWYoqzes/XM20dLZV/h
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On arm64, pages allocated by drivers and mapped as Normal Non-Cacheable
(MT_NORMAL_NC / pgprot_writecombine) or accessed by non-coherent DMA
remain mapped as Normal Cacheable (MT_NORMAL) in the kernel linear map.

This causes two cache-aliasing hazards across hibernation:

1. During snapshot creation, safe_copy_page() reads pages through the
   MT_NORMAL linear map, which can hit stale speculative cache lines
   instead of recent non-cacheable or device writes in DRAM.
2. During image restore, swsusp_arch_suspend_exit() copies pages through
   the linear map and only cleans them to the Point of Unification (dc
   cvau), leaving restored data above the Point of Coherence (PoC) and
   leaving valid cacheable lines allocated in D-cache over MT_NORMAL_NC
   buffers.

Add a flush_dcache_hibernate_page() hook implemented on arm64 via
dcache_clean_inval_poc() before safe_copy_page() reads each page, and
use dc civac + dsb sy in swsusp_arch_suspend_exit() so every restored
page is cleaned and invalidated to PoC.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 arch/arm64/include/asm/cacheflush.h |  8 ++++++++
 arch/arm64/kernel/hibernate-asm.S   | 17 +++++++++++------
 include/linux/cacheflush.h          |  6 ++++++
 kernel/power/snapshot.c             |  1 +
 4 files changed, 26 insertions(+), 6 deletions(-)

diff --git a/arch/arm64/include/asm/cacheflush.h b/arch/arm64/include/asm/cacheflush.h
index 382b4ac373..6132309a3a 100644
--- a/arch/arm64/include/asm/cacheflush.h
+++ b/arch/arm64/include/asm/cacheflush.h
@@ -141,6 +141,14 @@ static __always_inline void icache_inval_all_pou(void)
 	dsb(ish);
 }
 
+static inline void flush_dcache_hibernate_page(void *addr)
+{
+	dcache_clean_inval_poc((unsigned long)addr,
+			       (unsigned long)addr + PAGE_SIZE);
+}
+
+#define flush_dcache_hibernate_page flush_dcache_hibernate_page
+
 #include <asm-generic/cacheflush.h>
 
 #endif /* __ASM_CACHEFLUSH_H */
diff --git a/arch/arm64/kernel/hibernate-asm.S b/arch/arm64/kernel/hibernate-asm.S
index ef8c0b926d..00e13bf18e 100644
--- a/arch/arm64/kernel/hibernate-asm.S
+++ b/arch/arm64/kernel/hibernate-asm.S
@@ -37,8 +37,9 @@
  * All of memory gets written to, including code. We need to clean the kernel
  * text to the Point of Coherence (PoC) before secondary cores can be booted.
  * Because the kernel modules and executable pages mapped to user space are
- * also written as data, we clean all pages we touch to the Point of
- * Unification (PoU).
+ * also written as data, and non-cacheable DMA/driver allocations remain mapped
+ * as Normal Cacheable in the linear map, we clean and invalidate all pages we
+ * touch to the Point of Coherence (PoC).
  *
  * x0: physical address of temporary page tables
  * x1: physical address of swapper page tables
@@ -70,19 +71,23 @@ SYM_TYPED_FUNC_START(swsusp_arch_suspend_exit)
 	copy_page	x0, x1, x2, x3, x4, x5, x6, x7, x8, x9
 
 	add	x1, x10, #PAGE_SIZE
-	/* Clean the copied page to PoU - based on caches_clean_inval_pou() */
+	/*
+	 * Clean and invalidate the copied page to PoC so non-cacheable DMA and
+	 * driver mappings (MT_NORMAL_NC) see restored data in DRAM without
+	 * stale or dirty linear-map cache aliases.
+	 */
 	raw_dcache_line_size x2, x3
 	sub	x3, x2, #1
 	bic	x4, x10, x3
-2:	/* clean D line / unified line */
-alternative_insn "dc cvau, x4",  "dc civac, x4",  ARM64_WORKAROUND_CLEAN_CACHE
+2:	/* clean & invalidate D line / unified line to PoC */
+	dc	civac, x4
 	add	x4, x4, x2
 	cmp	x4, x1
 	b.lo	2b
 
 	ldr	x19, [x19, #HIBERN_PBE_NEXT]
 	cbnz	x19, 1b
-	dsb	ish		/* wait for PoU cleaning to finish */
+	dsb	sy		/* wait for PoC cleaning to finish */
 
 	/* switch to the restored kernels page tables */
 	break_before_make_ttbr_switch	x25, x21, x6, x8
diff --git a/include/linux/cacheflush.h b/include/linux/cacheflush.h
index 55f297b2c2..2c5c511631 100644
--- a/include/linux/cacheflush.h
+++ b/include/linux/cacheflush.h
@@ -26,4 +26,10 @@ static inline void flush_icache_pages(struct vm_area_struct *vma,
 
 #define flush_icache_page(vma, page)	flush_icache_pages(vma, page, 1)
 
+#ifndef flush_dcache_hibernate_page
+static inline void flush_dcache_hibernate_page(void *addr)
+{
+}
+#endif
+
 #endif /* _LINUX_CACHEFLUSH_H */
diff --git a/kernel/power/snapshot.c b/kernel/power/snapshot.c
index 69e526319f..66bd534e6d 100644
--- a/kernel/power/snapshot.c
+++ b/kernel/power/snapshot.c
@@ -1445,6 +1445,7 @@ static int safe_copy_page(void *dst, struct page *s_page, bool *zeros_only)
 	err = hibernate_map_page(s_page);
 	if (err)
 		return err;
+	flush_dcache_hibernate_page(page_address(s_page));
 	*zeros_only = do_copy_page(dst, page_address(s_page));
 	return hibernate_unmap_page(s_page);
 }

---
base-commit: 47c288728a64eb14e1a8f739bcb6309dcb0173e7
change-id: 20261227-arm64-hibernate-poc-720b63633591

Best regards,
--  
Peter Favrholdt <linux@how.dk>

