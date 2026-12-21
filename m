From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Mon, 21 Dec 2026 18:43:37 +0800
Subject: [PATCH 2/5] mm/gup: honor userfaultfd-wp on huge PUDs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-patch-fix-mm2-pud-hugetlb-gup-v1-2-ad2d165c88a4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849817; l=5073;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=G7oTM7myMn17DznFuB7Q052PNUwctG0XCJ9jjOfw4Kg=;
 b=rkkXSLQbXDaP6QCbQuvZk6tf8wBuNtLpBhks3wv5SPTVdAgyDn5jTD8SWmx0j8CnhMPXiYHpi
 DFyQwmww9AyCUtP2IM3eO+kmuV9EHOCdmkTkvFaoP7AY1ynRCkwlyOL
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unlike can_follow_write_pte() and can_follow_write_pmd(),
can_follow_write_pud() permits FOLL_FORCE|FOLL_WRITE on an exclusive
anonymous read-only mapping without checking userfaultfd-wp. As a
result, debugger or /proc/pid/mem writes can silently overwrite a
userfaultfd-wp protected 1 GiB HugeTLB page without triggering a
write-protect fault to clear the uffd-wp bit or notify userfaultfd.

Define pud_uffd() for all architectures implementing
CONFIG_HAVE_ARCH_USERFAULTFD_WP (arm64, riscv, and x86) along with a
generic fallback in include/asm-generic/pgtable_uffd.h and
userfaultfd_huge_pud_wp() in include/linux/userfaultfd_k.h without
depending on CONFIG_TRANSPARENT_HUGEPAGE (so CONFIG_HUGETLB_PAGE=y with
CONFIG_TRANSPARENT_HUGEPAGE=n builds cleanly). Check
!userfaultfd_huge_pud_wp(vma, pud) in can_follow_write_pud().

Backports prior to commit c0ffe79eedc1 ("mm: rename uffd-wp PTE
accessors to uffd") need the _PAGE_UFFD_WP (x86), pte_uffd_wp(), and
pud_uffd_wp() names.

Fixes: 052ccfbcc6cd ("mm/hugetlb: support FOLL_FORCE|FOLL_WRITE")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 arch/arm64/include/asm/pgtable.h   |  3 +++
 arch/riscv/include/asm/pgtable.h   |  5 +++++
 arch/x86/include/asm/pgtable.h     |  7 +++++++
 include/asm-generic/pgtable_uffd.h |  5 +++++
 include/linux/userfaultfd_k.h      | 12 ++++++++++++
 mm/gup.c                           |  5 ++++-
 6 files changed, 36 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/include/asm/pgtable.h b/arch/arm64/include/asm/pgtable.h
index 635199b5180a..1831e77f3aec 100644
--- a/arch/arm64/include/asm/pgtable.h
+++ b/arch/arm64/include/asm/pgtable.h
@@ -599,6 +599,9 @@ static inline pmd_t pmd_mkspecial(pmd_t pmd)
 #define pud_mkwrite_novma(pud)	pte_pud(pte_mkwrite_novma(pud_pte(pud)))
 #define pud_mkvalid_k(pud)	pte_pud(pte_mkvalid_k(pud_pte(pud)))
 #define pud_write(pud)		pte_write(pud_pte(pud))
+#ifdef CONFIG_HAVE_ARCH_USERFAULTFD_WP
+#define pud_uffd(pud)		pte_uffd(pud_pte(pud))
+#endif /* CONFIG_HAVE_ARCH_USERFAULTFD_WP */
 
 static inline pud_t pud_mkhuge(pud_t pud)
 {
diff --git a/arch/riscv/include/asm/pgtable.h b/arch/riscv/include/asm/pgtable.h
index 8c5baf3e695c..055267c6043d 100644
--- a/arch/riscv/include/asm/pgtable.h
+++ b/arch/riscv/include/asm/pgtable.h
@@ -913,6 +913,11 @@ static inline bool pmd_uffd(pmd_t pmd)
 	return pte_uffd(pmd_pte(pmd));
 }
 
+static inline bool pud_uffd(pud_t pud)
+{
+	return pte_uffd(pud_pte(pud));
+}
+
 static inline pmd_t pmd_mkuffd(pmd_t pmd)
 {
 	return pte_pmd(pte_mkuffd(pmd_pte(pmd)));
diff --git a/arch/x86/include/asm/pgtable.h b/arch/x86/include/asm/pgtable.h
index e239ef3e5b79..c321dc41aedd 100644
--- a/arch/x86/include/asm/pgtable.h
+++ b/arch/x86/include/asm/pgtable.h
@@ -652,6 +652,13 @@ static inline pud_t pud_mkwrite(pud_t pud)
 	return pud_clear_saveddirty(pud);
 }
 
+#ifdef CONFIG_HAVE_ARCH_USERFAULTFD_WP
+static inline int pud_uffd(pud_t pud)
+{
+	return pud_flags(pud) & _PAGE_UFFD;
+}
+#endif /* CONFIG_HAVE_ARCH_USERFAULTFD_WP */
+
 #ifdef CONFIG_HAVE_ARCH_SOFT_DIRTY
 static inline int pte_soft_dirty(pte_t pte)
 {
diff --git a/include/asm-generic/pgtable_uffd.h b/include/asm-generic/pgtable_uffd.h
index 30e88fc1de2f..8f6fc7a880dd 100644
--- a/include/asm-generic/pgtable_uffd.h
+++ b/include/asm-generic/pgtable_uffd.h
@@ -29,6 +29,11 @@ static __always_inline int pmd_uffd(pmd_t pmd)
 	return 0;
 }
 
+static __always_inline int pud_uffd(pud_t pud)
+{
+	return 0;
+}
+
 static __always_inline pte_t pte_mkuffd(pte_t pte)
 {
 	return pte;
diff --git a/include/linux/userfaultfd_k.h b/include/linux/userfaultfd_k.h
index 54850cdabf5e..447e33ce2875 100644
--- a/include/linux/userfaultfd_k.h
+++ b/include/linux/userfaultfd_k.h
@@ -234,6 +234,12 @@ static inline bool userfaultfd_huge_pmd_wp(struct vm_area_struct *vma,
 	return userfaultfd_wp(vma) && pmd_uffd(pmd);
 }
 
+static inline bool userfaultfd_huge_pud_wp(struct vm_area_struct *vma,
+					   pud_t pud)
+{
+	return userfaultfd_wp(vma) && pud_uffd(pud);
+}
+
 static inline bool userfaultfd_pte_rwp(struct vm_area_struct *vma,
 				       pte_t pte)
 {
@@ -390,6 +396,12 @@ static inline bool userfaultfd_huge_pmd_wp(struct vm_area_struct *vma,
 	return false;
 }
 
+static inline bool userfaultfd_huge_pud_wp(struct vm_area_struct *vma,
+					   pud_t pud)
+{
+	return false;
+}
+
 static inline bool userfaultfd_pte_rwp(struct vm_area_struct *vma,
 				       pte_t pte)
 {
diff --git a/mm/gup.c b/mm/gup.c
index 8d081a47f102..b3ae12ca0d1e 100644
--- a/mm/gup.c
+++ b/mm/gup.c
@@ -730,7 +730,10 @@ static inline bool can_follow_write_pud(pud_t pud, struct page *page,
 	if (pud_write(pud))
 		return true;
 
-	return can_follow_write_common(page, vma, flags);
+	if (!can_follow_write_common(page, vma, flags))
+		return false;
+
+	return !userfaultfd_huge_pud_wp(vma, pud);
 }
 
 static struct page *follow_huge_pud(struct vm_area_struct *vma,

-- 
Git-157)

