From: Enzo Venturi <rx@enzoventuri.com>
Date: Sun, 13 Dec 2026 17:59:48 -0500
Subject: [PATCH 1/4] kasan: support shared vmalloc shadow pages
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kasan-sparse-shadow-v1-1-9d0de5194925@enzoventuri.com>
References: <20261213-kasan-sparse-shadow-v1-0-9d0de5194925@enzoventuri.com>
In-Reply-To: <20261213-kasan-sparse-shadow-v1-0-9d0de5194925@enzoventuri.com>
To: Andrey Ryabinin <ryabinin.a.a@gmail.com>, 
 Alexander Potapenko <glider@google.com>, 
 Andrey Konovalov <andreyknvl@gmail.com>, Dmitry Vyukov <dvyukov@google.com>, 
 Vincenzo Frascino <vincenzo.frascino@arm.com>, 
 Andrew Morton <akpm@linux-foundation.org>, Jonathan Corbet <corbet@lwn.net>, 
 Randy Dunlap <rdunlap@infradead.org>, Uladzislau Rezki <urezki@gmail.com>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Andrii Nakryiko <andrii@kernel.org>, Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, Shuah Khan <shuah@kernel.org>
Cc: kasan-dev@googlegroups.com, linux-mm@kvack.org, 
 linux-doc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 bpf@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Enzo Venturi <rx@enzoventuri.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=13182; i=rx@enzoventuri.com;
 h=from:subject:message-id; bh=zwaBxE3z+Ymr/7c09JJj+5VEtGdcpiimM+Klaprcy5Y=;
 b=owGbwMvMwCUWa2A3rdeuehnjabUkhmx55SlNd52Mam7uvZr/5GZNdcv/35P9UyS+L2g5orD61
 LTt9s6BHRNZGMS4GCzFFFk+f1/kNvtP/qTelkdKMHNYmUCGSIs0MAABCwNfbmJeqZGOkZ6ptqGe
 IZChY8TAxSkAU626leGfQnL2L/1drnvYZ85zduDs6H/5yzPsiaTeN5UD904mPUkVZ2S4otQ88ff
 d38vE6sPeCAVNZhMOPPb70a8u26VBG+TaFwfzAwA=
X-Developer-Key: i=rx@enzoventuri.com; a=openpgp;
 fpr=6610CDB0C745DECA18C5BECAD65DC95183336518
X-Endpoint-Received: by B4 Relay for rx@enzoventuri.com/default with auth_id=1866
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Under Generic KASAN with CONFIG_KASAN_VMALLOC, kasan_populate_vmalloc()
allocates one physical shadow page for every 8 data pages across the
entire reserved virtual range. When a sparse reservation's interior
shadow contents remain uniform across its lifecycle (poisoned on
allocation, unpoisoned on activation, poisoned on removal, and cleared
on lazy purge), those shadow pages hold identical bytes.

Add Generic KASAN helpers to back the shadow-page-aligned interior
[ALIGN(addr, KASAN_MEMORY_PER_SHADOW_PAGE),
ALIGN_DOWN(addr + requested_size, KASAN_MEMORY_PER_SHADOW_PAGE)) with a
single reservation-private, reference-counted order-0 page mapped
read-only across all interior shadow PTEs. Unaligned boundaries,
partial-granule tail redzones, and guard pages keep ordinary writable
shadow and neighbor sharing.

Each installed interior PTE acquires a mapping reference via
try_get_page(), while the reservation retains one owner reference.
Before installing read-only aliases, any stale writable shadow pages
left by earlier unpurged boundaries inside the exclusively owned
interior are cleared and TLB-flushed before being freed. Activation and
removal resolve the backing page via __vmalloc_to_page() and update it
in place through the direct map without replacing shadow PTEs;
__kasan_poison_vmalloc_shared() returns the page so vmalloc can release
the owner reference after the batched shadow TLB flush completes.

Reservations with empty interiors, aliasing data caches
(cpu_dcache_is_aliasing()), or interior alias counts approaching
FOLIO_REF_COUNT_LIMIT fall back to ordinary writable shadow.

Signed-off-by: Enzo Venturi <rx@enzoventuri.com>
---
 include/linux/kasan.h |  66 +++++++++++++
 mm/kasan/shadow.c     | 262 +++++++++++++++++++++++++++++++++++++++++++++++++-
 2 files changed, 325 insertions(+), 3 deletions(-)

diff --git a/include/linux/kasan.h b/include/linux/kasan.h
index c1ac79716..25aa8986a 100644
--- a/include/linux/kasan.h
+++ b/include/linux/kasan.h
@@ -693,6 +693,72 @@ static inline void kasan_vrealloc(const void *start, unsigned long old_size,
 
 #endif /* CONFIG_KASAN_VMALLOC */
 
+#if defined(CONFIG_KASAN_VMALLOC) && defined(CONFIG_KASAN_GENERIC) && \
+	!defined(CONFIG_UML)
+
+int __kasan_populate_vmalloc_shared(unsigned long addr, unsigned long size,
+				    unsigned long requested_size,
+				    gfp_t gfp_mask, bool *shared);
+void __kasan_unpoison_vmalloc_shared(const void *start,
+				     unsigned long requested_size);
+struct page *__kasan_poison_vmalloc_shared(const void *start,
+					   unsigned long size,
+					   unsigned long requested_size);
+
+static inline int kasan_populate_vmalloc_shared(unsigned long addr,
+						unsigned long size,
+						unsigned long requested_size,
+						gfp_t gfp_mask, bool *shared)
+{
+	*shared = false;
+	if (kasan_enabled())
+		return __kasan_populate_vmalloc_shared(addr, size,
+						       requested_size,
+						       gfp_mask, shared);
+	return 0;
+}
+
+static inline void kasan_unpoison_vmalloc_shared(const void *start,
+						 unsigned long requested_size)
+{
+	if (kasan_enabled())
+		__kasan_unpoison_vmalloc_shared(start, requested_size);
+}
+
+static inline struct page *
+kasan_poison_vmalloc_shared(const void *start, unsigned long size,
+			    unsigned long requested_size)
+{
+	if (kasan_enabled())
+		return __kasan_poison_vmalloc_shared(start, size,
+						     requested_size);
+	return NULL;
+}
+
+#else /* CONFIG_KASAN_VMALLOC && CONFIG_KASAN_GENERIC && !CONFIG_UML */
+
+static inline int kasan_populate_vmalloc_shared(unsigned long addr,
+						unsigned long size,
+						unsigned long requested_size,
+						gfp_t gfp_mask, bool *shared)
+{
+	*shared = false;
+	return kasan_populate_vmalloc(addr, size, gfp_mask);
+}
+
+static inline void kasan_unpoison_vmalloc_shared(const void *start,
+						 unsigned long requested_size)
+{ }
+
+static inline struct page *
+kasan_poison_vmalloc_shared(const void *start, unsigned long size,
+			    unsigned long requested_size)
+{
+	return NULL;
+}
+
+#endif /* CONFIG_KASAN_VMALLOC && CONFIG_KASAN_GENERIC && !CONFIG_UML */
+
 #if (defined(CONFIG_KASAN_GENERIC) || defined(CONFIG_KASAN_SW_TAGS)) && \
 		!defined(CONFIG_KASAN_VMALLOC)
 
diff --git a/mm/kasan/shadow.c b/mm/kasan/shadow.c
index d286e0a04..d2781e540 100644
--- a/mm/kasan/shadow.c
+++ b/mm/kasan/shadow.c
@@ -10,6 +10,7 @@
  *        Andrey Konovalov <andreyknvl@gmail.com>
  */
 
+#include <linux/cacheinfo.h>
 #include <linux/init.h>
 #include <linux/kasan.h>
 #include <linux/kernel.h>
@@ -25,6 +26,7 @@
 #include <asm/tlbflush.h>
 
 #include "kasan.h"
+#include "../vmalloc.h"
 
 bool __kasan_check_read(const volatile void *p, unsigned int size)
 {
@@ -465,8 +467,13 @@ int __kasan_populate_vmalloc(unsigned long addr, unsigned long size, gfp_t gfp_m
 	return 0;
 }
 
+struct vmalloc_reap_data {
+	struct list_head pages;
+	bool cleared;
+};
+
 static int kasan_depopulate_vmalloc_pte(pte_t *ptep, unsigned long addr,
-					void *unused)
+					void *data)
 {
 	pte_t pte;
 	int none;
@@ -480,14 +487,198 @@ static int kasan_depopulate_vmalloc_pte(pte_t *ptep, unsigned long addr,
 		pte_clear(&init_mm, addr, ptep);
 	spin_unlock(&init_mm.page_table_lock);
 
-	if (likely(!none))
-		__free_page(pfn_to_page(pte_pfn(pte)));
+	if (likely(!none)) {
+		struct page *page = pfn_to_page(pte_pfn(pte));
+
+		if (IS_ENABLED(CONFIG_KASAN_GENERIC) &&
+		    !IS_ENABLED(CONFIG_UML) && data) {
+			struct vmalloc_reap_data *reap = data;
+
+			reap->cleared = true;
+			list_add(&page->lru, &reap->pages);
+		} else {
+			__free_page(page);
+		}
+	}
 
 	lazy_mmu_mode_resume();
 
 	return 0;
 }
 
+#if defined(CONFIG_KASAN_GENERIC) && !defined(CONFIG_UML)
+struct vmalloc_shared_data {
+	struct page *page;
+	pte_t pte;
+	unsigned long mapped_end;
+};
+
+static bool kasan_vmalloc_shared_interior(unsigned long addr,
+					  unsigned long size,
+					  unsigned long requested_size,
+					  unsigned long *shared_start,
+					  unsigned long *shared_end)
+{
+	unsigned long end, req_end, start;
+
+	if (!requested_size || requested_size > size)
+		return false;
+
+	if (check_add_overflow(addr, size, &end))
+		return false;
+
+	req_end = addr + requested_size;
+	start = ALIGN(addr, KASAN_MEMORY_PER_SHADOW_PAGE);
+	if (start < addr)
+		return false;
+
+	*shared_start = start;
+	*shared_end = ALIGN_DOWN(req_end, KASAN_MEMORY_PER_SHADOW_PAGE);
+
+	return *shared_start < *shared_end;
+}
+
+static void kasan_reap_stale_vmalloc_shadow(unsigned long shadow_start,
+					    unsigned long shadow_end)
+{
+	struct vmalloc_reap_data reap = {
+		.pages = LIST_HEAD_INIT(reap.pages),
+	};
+	struct page *page, *next;
+
+	apply_to_existing_page_range(&init_mm, shadow_start,
+				     shadow_end - shadow_start,
+				     kasan_depopulate_vmalloc_pte, &reap);
+	if (!reap.cleared)
+		return;
+
+	flush_tlb_kernel_range(shadow_start, shadow_end);
+	list_for_each_entry_safe(page, next, &reap.pages, lru) {
+		list_del(&page->lru);
+		__free_page(page);
+	}
+}
+
+static int kasan_populate_vmalloc_shared_pte(pte_t *ptep, unsigned long addr,
+					     void *_data)
+{
+	struct vmalloc_shared_data *data = _data;
+	bool installed = false;
+	int ret = 0;
+
+	lazy_mmu_mode_pause();
+
+	if (WARN_ON_ONCE(!try_get_page(data->page))) {
+		lazy_mmu_mode_resume();
+		return -EOVERFLOW;
+	}
+
+	spin_lock(&init_mm.page_table_lock);
+	if (likely(pte_none(ptep_get(ptep)))) {
+		set_pte_at(&init_mm, addr, ptep, data->pte);
+		data->mapped_end = addr + PAGE_SIZE;
+		installed = true;
+	}
+	spin_unlock(&init_mm.page_table_lock);
+
+	if (unlikely(!installed)) {
+		WARN_ON_ONCE(1);
+		__free_page(data->page);
+		ret = -EBUSY;
+	}
+
+	lazy_mmu_mode_resume();
+
+	return ret;
+}
+
+int __kasan_populate_vmalloc_shared(unsigned long addr, unsigned long size,
+				    unsigned long requested_size,
+				    gfp_t gfp_mask, bool *shared)
+{
+	unsigned long shared_start, shared_end;
+	unsigned long shadow_start, shadow_end;
+	unsigned long sh_shared_start, sh_shared_end;
+	struct vmalloc_shared_data data;
+	struct page *page;
+	unsigned int flags;
+	int ret;
+
+	*shared = false;
+
+	if (!is_vmalloc_or_module_addr((void *)addr))
+		return 0;
+
+	if (cpu_dcache_is_aliasing() ||
+	    !kasan_vmalloc_shared_interior(addr, size, requested_size,
+					   &shared_start, &shared_end))
+		return __kasan_populate_vmalloc(addr, size, gfp_mask);
+
+	sh_shared_start = (unsigned long)kasan_mem_to_shadow((void *)shared_start);
+	sh_shared_end = (unsigned long)kasan_mem_to_shadow((void *)shared_end);
+	if (PFN_DOWN(sh_shared_end - sh_shared_start) >= FOLIO_REF_COUNT_LIMIT - 1)
+		return __kasan_populate_vmalloc(addr, size, gfp_mask);
+
+	shadow_start = PAGE_ALIGN_DOWN((unsigned long)kasan_mem_to_shadow((void *)addr));
+	shadow_end = PAGE_ALIGN((unsigned long)kasan_mem_to_shadow((void *)addr + size));
+
+	if (sh_shared_start > shadow_start) {
+		ret = __kasan_populate_vmalloc_do(shadow_start, sh_shared_start,
+						  gfp_mask);
+		if (ret)
+			return ret;
+	}
+
+	if (shadow_end > sh_shared_end) {
+		ret = __kasan_populate_vmalloc_do(sh_shared_end, shadow_end,
+						  gfp_mask);
+		if (ret)
+			return ret;
+	}
+
+	page = alloc_page(gfp_mask);
+	if (!page)
+		return -ENOMEM;
+
+	__memset(page_to_virt(page), KASAN_VMALLOC_INVALID, PAGE_SIZE);
+
+	/*
+	 * [sh_shared_start, sh_shared_end) covers whole shadow pages strictly
+	 * inside [addr, addr + requested_size). Clear any residual writable
+	 * shadow left behind by an earlier unpurged boundary before installing
+	 * read-only aliases of the reservation-private page.
+	 */
+	kasan_reap_stale_vmalloc_shadow(sh_shared_start, sh_shared_end);
+
+	data.page = page;
+	data.pte = pte_wrprotect(pfn_pte(page_to_pfn(page), PAGE_KERNEL));
+	data.mapped_end = sh_shared_start;
+
+	flags = memalloc_apply_gfp_scope(gfp_mask);
+	ret = apply_to_page_range(&init_mm, sh_shared_start,
+				  sh_shared_end - sh_shared_start,
+				  kasan_populate_vmalloc_shared_pte, &data);
+	memalloc_restore_scope(flags);
+	if (ret) {
+		if (data.mapped_end > sh_shared_start) {
+			apply_to_existing_page_range(&init_mm, sh_shared_start,
+						     data.mapped_end - sh_shared_start,
+						     kasan_depopulate_vmalloc_pte,
+						     NULL);
+			flush_tlb_kernel_range(sh_shared_start,
+					       data.mapped_end);
+		}
+		__free_page(page);
+		return ret;
+	}
+
+	flush_cache_vmap(shadow_start, shadow_end);
+	*shared = true;
+
+	return 0;
+}
+#endif /* CONFIG_KASAN_GENERIC && !CONFIG_UML */
+
 /*
  * Release the backing for the vmalloc region [start, end), which
  * lies within the free region [free_region_start, free_region_end).
@@ -651,6 +842,71 @@ void __kasan_poison_vmalloc(const void *start, unsigned long size)
 	kasan_poison(start, size, KASAN_VMALLOC_INVALID, false);
 }
 
+#if defined(CONFIG_KASAN_GENERIC) && !defined(CONFIG_UML)
+void __kasan_unpoison_vmalloc_shared(const void *start,
+				     unsigned long requested_size)
+{
+	unsigned long addr = (unsigned long)start;
+	unsigned long shared_start, shared_end;
+	unsigned long req_end;
+	struct page *shared_page;
+
+	if (!is_vmalloc_or_module_addr(start))
+		return;
+
+	if (!kasan_vmalloc_shared_interior(addr, requested_size, requested_size,
+					   &shared_start, &shared_end)) {
+		kasan_unpoison(start, requested_size, false);
+		return;
+	}
+
+	if (shared_start > addr)
+		kasan_unpoison(start, shared_start - addr, false);
+
+	shared_page = __vmalloc_to_page(kasan_mem_to_shadow((void *)shared_start));
+	if (!WARN_ON_ONCE(!shared_page))
+		__memset(page_to_virt(shared_page), 0, PAGE_SIZE);
+
+	req_end = addr + requested_size;
+	if (req_end > shared_end)
+		kasan_unpoison((void *)shared_end, req_end - shared_end,
+			       false);
+}
+
+struct page *__kasan_poison_vmalloc_shared(const void *start,
+					   unsigned long size,
+					   unsigned long requested_size)
+{
+	unsigned long addr = (unsigned long)start;
+	unsigned long shared_start, shared_end;
+	unsigned long end;
+	struct page *shared_page;
+
+	if (!is_vmalloc_or_module_addr(start))
+		return NULL;
+
+	if (!kasan_vmalloc_shared_interior(addr, size, requested_size,
+					   &shared_start, &shared_end)) {
+		__kasan_poison_vmalloc(start, size);
+		return NULL;
+	}
+
+	if (shared_start > addr)
+		__kasan_poison_vmalloc(start, shared_start - addr);
+
+	shared_page = __vmalloc_to_page(kasan_mem_to_shadow((void *)shared_start));
+	if (!WARN_ON_ONCE(!shared_page))
+		__memset(page_to_virt(shared_page), KASAN_VMALLOC_INVALID,
+			 PAGE_SIZE);
+
+	end = addr + size;
+	if (end > shared_end)
+		__kasan_poison_vmalloc((void *)shared_end, end - shared_end);
+
+	return shared_page;
+}
+#endif /* CONFIG_KASAN_GENERIC && !CONFIG_UML */
+
 #else /* CONFIG_KASAN_VMALLOC */
 
 int kasan_alloc_module_shadow(void *addr, size_t size, gfp_t gfp_mask)

-- 
2.56.1

