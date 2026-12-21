From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Mon, 21 Dec 2026 18:43:36 +0800
Subject: [PATCH 1/5] mm/gup, hmm: honor pud_protnone() on huge PUDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-patch-fix-mm2-pud-hugetlb-gup-v1-1-ad2d165c88a4@gmail.com>
References: <20261221-patch-fix-mm2-pud-hugetlb-gup-v1-0-ad2d165c88a4@gmail.com>
In-Reply-To: <20261221-patch-fix-mm2-pud-hugetlb-gup-v1-0-ad2d165c88a4@gmail.com>
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, 
 Dave Hansen <dave.hansen@linux.intel.com>, 
 Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Borislav Petkov <bp@alien8.de>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: Lorenzo Stoakes <ljs@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 John Hubbard <jhubbard@nvidia.com>, Peter Xu <peterx@redhat.com>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>, 
 "Kiryl Shutsemau (Meta)" <kas@kernel.org>, 
 Guillaume Morin <guillaume@morinfr.org>, 
 Anshuman Khandual <anshuman.khandual@arm.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Catalin Marinas <catalin.marinas@arm.com>, 
 Will Deacon <will@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Huacai Chen <chenhuacai@kernel.org>, WANG Xuerui <kernel@xen0n.name>, 
 Madhavan Srinivasan <maddy@linux.ibm.com>, 
 Michael Ellerman <mpe@ellerman.id.au>, Nicholas Piggin <npiggin@gmail.com>, 
 "Christophe Leroy (CS GROUP)" <chleroy@kernel.org>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Shrikanth Hegde <sshegde@linux.ibm.com>, 
 Alexander Gordeev <agordeev@linux.ibm.com>, 
 Gerald Schaefer <gerald.schaefer@linux.ibm.com>, 
 Heiko Carstens <hca@linux.ibm.com>, Vasily Gorbik <gor@linux.ibm.com>, 
 Christian Borntraeger <borntraeger@linux.ibm.com>, 
 Sven Schnelle <svens@linux.ibm.com>, 
 Martin Schwidefsky <schwidefsky@de.ibm.com>, Arnd Bergmann <arnd@arndb.de>, 
 linux-mm@kvack.org, linux-kernel@vger.kernel.org, 
 linux-riscv@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 loongarch@lists.linux.dev, linuxppc-dev@lists.ozlabs.org, 
 linux-s390@vger.kernel.org, linux-arch@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849817; l=8443;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=eId6aOrzazt9kBjSkRvkQ1EwMBy920JMa7lJ5tgykro=;
 b=CGUAUD9Sqp0ylHgD+ajHT+raE3X6eZFGvuUivUgevbotFT8bE+KjopbxJTlCstph5s4CdxW/2
 6I4L+AjPQ6QDFbi4auIgyMWR6Sh+X6NfN+l9b8DZVrGx9K46FkT+/LU
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Huge PUD lookup paths in GUP and HMM lack the PROT_NONE checks that PTE
and PMD paths perform:

- gup_fast_pud_leaf() does not reject PROT_NONE PUDs before calling
  pud_access_permitted(). Architectures that inherit the generic
  pud_access_permitted() fallback (pud_present(pud) && (!write ||
  pud_write(pud))) therefore allow non-FOLL_FORCE read GUP-fast to
  return PROT_NONE huge PUD pages. On s390, 2 GiB (PUD_SIZE) HugeTLB
  PROT_NONE entries set _REGION3_ENTRY_PRESENT | _REGION3_ENTRY_LARGE
  with _REGION3_ENTRY_READ clear, so read GUP-fast already bypasses
  PROT_NONE; riscv is likewise exposed once its pud_present() treats
  PROT_NONE PUDs as present.
- follow_pud_mask() and follow_huge_pud() do not check pud_protnone()
  against gup_can_follow_protnone(), allowing slow GUP to bypass
  userfaultfd RWP protection on present PROT_NONE PUD leaves (such as
  1 GiB HugeTLB pages on arm64, and on x86/riscv once pud_present()
  treats PROT_NONE PUDs as present).
- pud_to_hmm_pfn_flags() does not exclude PROT_NONE entries; exclude
  them for defensive consistency with pte_to_hmm_pfn_flags() and
  pmd_to_hmm_pfn_flags() (HugeTLB VMAs walk via
  hmm_vma_walk_hugetlb_entry() and change_huge_pud() does not currently
  install PROT_NONE entries on accessible VMAs).

Define pud_protnone() for all architectures implementing
CONFIG_ARCH_HAS_PTE_PROTNONE (arm64, loongarch, powerpc, riscv, s390,
and x86) together with a generic fallback in include/linux/pgtable.h
that does not depend on CONFIG_TRANSPARENT_HUGEPAGE. Wire pud_protnone()
into follow_pud_mask(), follow_huge_pud() (before
can_follow_write_pud(), matching follow_page_pte()),
gup_fast_pud_leaf(), and pud_to_hmm_pfn_flags(). In follow_pud_mask(),
return NULL rather than no_page_table() so FOLL_DUMP does not skip
populated private 1 GiB HugeTLB pages under VM_UFFD_RWP, matching
follow_page_pte().

Backports prior to commit c6f11553c067 ("mm: decouple protnone helpers
from CONFIG_NUMA_BALANCING") must define pud_protnone() unconditionally
(not gated on CONFIG_NUMA_BALANCING) on architectures that inherit the
generic pud_access_permitted() fallback (in particular s390 and riscv,
where riscv defconfig disables CONFIG_NUMA_BALANCING), so that
gup_fast_pud_leaf() cannot bypass PROT_NONE when CONFIG_NUMA_BALANCING
is disabled.

Fixes: 1a42010cdc26 ("s390/mm: convert to the generic get_user_pages_fast code")
Fixes: 7974c238531b ("mm: handle VM_UFFD_RWP in khugepaged, rmap, and GUP")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 arch/arm64/include/asm/pgtable.h             |  5 +++++
 arch/loongarch/include/asm/pgtable.h         |  5 +++++
 arch/powerpc/include/asm/book3s/64/pgtable.h |  5 +++++
 arch/riscv/include/asm/pgtable.h             |  5 +++++
 arch/s390/include/asm/pgtable.h              |  6 ++++++
 arch/x86/include/asm/pgtable.h               |  6 ++++++
 include/linux/pgtable.h                      |  5 +++++
 mm/gup.c                                     | 10 ++++++++++
 mm/hmm.c                                     |  2 +-
 9 files changed, 48 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/include/asm/pgtable.h b/arch/arm64/include/asm/pgtable.h
index 4ed6c2cd91b3..635199b5180a 100644
--- a/arch/arm64/include/asm/pgtable.h
+++ b/arch/arm64/include/asm/pgtable.h
@@ -534,6 +534,11 @@ static inline int pmd_protnone(pmd_t pmd)
 {
 	return pte_protnone(pmd_pte(pmd));
 }
+
+static inline int pud_protnone(pud_t pud)
+{
+	return pte_protnone(pud_pte(pud));
+}
 #endif /* CONFIG_ARCH_HAS_PTE_PROTNONE */
 
 #define pmd_present(pmd)	pte_present(pmd_pte(pmd))
diff --git a/arch/loongarch/include/asm/pgtable.h b/arch/loongarch/include/asm/pgtable.h
index 9a62b87c246d..5edf8683a94e 100644
--- a/arch/loongarch/include/asm/pgtable.h
+++ b/arch/loongarch/include/asm/pgtable.h
@@ -628,6 +628,11 @@ static inline long pmd_protnone(pmd_t pmd)
 {
 	return (pmd_val(pmd) & _PAGE_PROTNONE);
 }
+
+static inline long pud_protnone(pud_t pud)
+{
+	return (pud_val(pud) & _PAGE_PROTNONE);
+}
 #endif /* CONFIG_ARCH_HAS_PTE_PROTNONE */
 
 #define pmd_leaf(pmd)		((pmd_val(pmd) & _PAGE_HUGE) != 0)
diff --git a/arch/powerpc/include/asm/book3s/64/pgtable.h b/arch/powerpc/include/asm/book3s/64/pgtable.h
index dff8790a047d..2a427d8d0b47 100644
--- a/arch/powerpc/include/asm/book3s/64/pgtable.h
+++ b/arch/powerpc/include/asm/book3s/64/pgtable.h
@@ -1065,6 +1065,11 @@ static inline int pmd_protnone(pmd_t pmd)
 {
 	return pte_protnone(pmd_pte(pmd));
 }
+
+static inline int pud_protnone(pud_t pud)
+{
+	return pte_protnone(pud_pte(pud));
+}
 #endif /* CONFIG_ARCH_HAS_PTE_PROTNONE */
 
 #define pmd_write(pmd)		pte_write(pmd_pte(pmd))
diff --git a/arch/riscv/include/asm/pgtable.h b/arch/riscv/include/asm/pgtable.h
index 07ccacd51ab5..8c5baf3e695c 100644
--- a/arch/riscv/include/asm/pgtable.h
+++ b/arch/riscv/include/asm/pgtable.h
@@ -545,6 +545,11 @@ static inline int pmd_protnone(pmd_t pmd)
 {
 	return pte_protnone(pmd_pte(pmd));
 }
+
+static inline int pud_protnone(pud_t pud)
+{
+	return pte_protnone(pud_pte(pud));
+}
 #endif /* CONFIG_ARCH_HAS_PTE_PROTNONE */
 
 /* Modify page protection bits */
diff --git a/arch/s390/include/asm/pgtable.h b/arch/s390/include/asm/pgtable.h
index 2d5c2ab06de9..175549b37f57 100644
--- a/arch/s390/include/asm/pgtable.h
+++ b/arch/s390/include/asm/pgtable.h
@@ -842,6 +842,12 @@ static inline int pmd_protnone(pmd_t pmd)
 	/* pmd_leaf(pmd) implies pmd_present(pmd) */
 	return pmd_leaf(pmd) && !(pmd_val(pmd) & _SEGMENT_ENTRY_READ);
 }
+
+static inline int pud_protnone(pud_t pud)
+{
+	/* pud_leaf(pud) implies pud_present(pud) */
+	return pud_leaf(pud) && !(pud_val(pud) & _REGION3_ENTRY_READ);
+}
 #endif /* CONFIG_ARCH_HAS_PTE_PROTNONE */
 
 static inline bool pte_swp_exclusive(pte_t pte)
diff --git a/arch/x86/include/asm/pgtable.h b/arch/x86/include/asm/pgtable.h
index a27708212187..e239ef3e5b79 100644
--- a/arch/x86/include/asm/pgtable.h
+++ b/arch/x86/include/asm/pgtable.h
@@ -1001,6 +1001,12 @@ static inline int pmd_protnone(pmd_t pmd)
 	return (pmd_flags(pmd) & (_PAGE_PROTNONE | _PAGE_PRESENT))
 		== _PAGE_PROTNONE;
 }
+
+static inline int pud_protnone(pud_t pud)
+{
+	return (pud_flags(pud) & (_PAGE_PROTNONE | _PAGE_PRESENT))
+		== _PAGE_PROTNONE;
+}
 #endif /* CONFIG_ARCH_HAS_PTE_PROTNONE */
 
 static inline int pmd_none(pmd_t pmd)
diff --git a/include/linux/pgtable.h b/include/linux/pgtable.h
index b920984c4c4b..c4aa33f55326 100644
--- a/include/linux/pgtable.h
+++ b/include/linux/pgtable.h
@@ -2181,6 +2181,11 @@ static inline int pmd_protnone(pmd_t pmd)
 	return 0;
 }
 
+static inline int pud_protnone(pud_t pud)
+{
+	return 0;
+}
+
 #ifndef PAGE_NONE
 #define PAGE_NONE ({ BUILD_BUG(); (pgprot_t){0}; })
 #endif
diff --git a/mm/gup.c b/mm/gup.c
index 00e61a5aebcf..8d081a47f102 100644
--- a/mm/gup.c
+++ b/mm/gup.c
@@ -746,6 +746,9 @@ static struct page *follow_huge_pud(struct vm_area_struct *vma,
 
 	assert_spin_locked(pud_lockptr(mm, pudp));
 
+	if (pud_protnone(pud) && !gup_can_follow_protnone(vma, flags))
+		return NULL;
+
 	if ((flags & FOLL_WRITE) &&
 	    !can_follow_write_pud(pud, pfn_to_page(pfn), vma, flags))
 		return NULL;
@@ -1047,6 +1050,9 @@ static struct page *follow_pud_mask(struct vm_area_struct *vma,
 	if (!pud_leaf(pud))
 		return follow_pmd_mask(vma, address, pudp, pud, flags, page_mask);
 
+	if (pud_protnone(pud) && !gup_can_follow_protnone(vma, flags))
+		return NULL;
+
 	ptl = pud_lock(mm, pudp);
 	pud = *pudp;
 	if (unlikely(!pud_present(pud))) {
@@ -3128,6 +3134,10 @@ static unsigned long gup_fast_pud_leaf(pud_t orig, pud_t *pudp,
 	struct folio *folio;
 	unsigned long nr_pages, i;
 
+	/* See gup_fast_pte_range() */
+	if (pud_protnone(orig))
+		return 0;
+
 	if (!pud_access_permitted(orig, flags & FOLL_WRITE))
 		return 0;
 
diff --git a/mm/hmm.c b/mm/hmm.c
index 9871d3c3cd07..2f09a54151cc 100644
--- a/mm/hmm.c
+++ b/mm/hmm.c
@@ -481,7 +481,7 @@ static int hmm_vma_walk_pmd(pmd_t *pmdp,
 static inline unsigned long pud_to_hmm_pfn_flags(struct hmm_range *range,
 						 pud_t pud)
 {
-	if (!pud_present(pud))
+	if (!pud_present(pud) || pud_protnone(pud))
 		return 0;
 	return (pud_write(pud) ? (HMM_PFN_VALID | HMM_PFN_WRITE) :
 				 HMM_PFN_VALID) |

-- 
Git-157)

