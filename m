From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Mon, 21 Dec 2026 18:43:39 +0800
Subject: [PATCH 4/5] riscv: mm: treat PROT_NONE PUD entries as present in
 pud_present()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-patch-fix-mm2-pud-hugetlb-gup-v1-4-ad2d165c88a4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849817; l=2827;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=4GPS7YvbwPCqJOYUNZoaBBzjzHLuAfRHtmGqlfQIG9I=;
 b=I4abaCcDId7wSxHyuSEc+kitKf3OLh7P92Gaw+n+sTdd8ZhQu5Ime+rNbbviRmhVkDi84tD+5
 Oyckg/M6dXtDaS6sUm3P1EunNgDvu+iuXgeupDB0usMVXsZL2mWO0yx
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unlike pte_present() and pmd_present(), riscv64's pud_present() only
tests _PAGE_PRESENT and omits _PAGE_PROT_NONE. Because pud_leaf() and
pud_trans_huge() depend on pud_present(), they all return false for
PROT_NONE 1 GiB HugeTLB and huge PUD leaves, violating the pgtable
contract documented in include/linux/pgtable.h.

Since commit 9cb28da54643 ("mm/gup: handle hugetlb in the generic
follow_page_mask code"), 1 GiB HugeTLB slow GUP uses follow_pud_mask()
and pud_present() instead of pte_present(). On a PROT_NONE 1 GiB
HugeTLB mapping, FOLL_FORCE GUP sees !pud_present(), calls
hugetlb_fault() which sees pte_present() is true and returns 0 without
modifying the entry, and livelocks in __get_user_pages() until SIGKILL.
For a PROT_NONE 1 GiB DAX PUD installed by change_huge_pud(),
!pud_leaf() and !pud_trans_huge() also cause change_pud_range() to
descend into change_pmd_range() using the 1 GiB DAX PFN as a PMD table,
and zap_pud_range()/copy_pud_range() to clear the entry as pud_bad().

Include _PAGE_PROT_NONE in pud_present() to match pte_present(). Do not
include _PAGE_LEAF, since swap entries with _PAGE_SWP_SOFT_DIRTY reuse
_PAGE_EXEC. With _PAGE_PROT_NONE included, PAGE_NONE PUD leaves (which
carry _PAGE_PROT_NONE | _PAGE_READ) satisfy pud_present(), pud_leaf(),
pud_protnone(), and pud_bad(), while swap entries remain non-present.
All riscv and core mm pud_present() callers handle pud_leaf() safely,
and gup_fast_pud_leaf() now rejects pud_protnone() before calling the
generic pud_access_permitted() fallback.

Backports require the preceding commit ("mm/gup, hmm: honor
pud_protnone() on huge PUDs"). Because riscv inherits the generic
pud_access_permitted() fallback and disables CONFIG_NUMA_BALANCING in
defconfig, backports prior to commit c6f11553c067 ("mm: decouple
protnone helpers from CONFIG_NUMA_BALANCING") must define
pud_protnone() unconditionally on riscv rather than gating it on
CONFIG_NUMA_BALANCING, or gup_fast_pud_leaf() would permit
non-FOLL_FORCE reads of PROT_NONE 1 GiB HugeTLB pages.

Fixes: 9cb28da54643 ("mm/gup: handle hugetlb in the generic follow_page_mask code")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 arch/riscv/include/asm/pgtable-64.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/riscv/include/asm/pgtable-64.h b/arch/riscv/include/asm/pgtable-64.h
index eb7708e35cf9..7b8ea0b6a79f 100644
--- a/arch/riscv/include/asm/pgtable-64.h
+++ b/arch/riscv/include/asm/pgtable-64.h
@@ -210,7 +210,7 @@ static inline u64 riscv_page_io(void)
 
 static inline int pud_present(pud_t pud)
 {
-	return (pud_val(pud) & _PAGE_PRESENT);
+	return (pud_val(pud) & (_PAGE_PRESENT | _PAGE_PROT_NONE));
 }
 
 static inline int pud_none(pud_t pud)

-- 
Git-157)

