From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Mon, 21 Dec 2026 18:43:38 +0800
Subject: [PATCH 3/5] x86/mm: treat PROT_NONE PUD entries as present in
 pud_present()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-patch-fix-mm2-pud-hugetlb-gup-v1-3-ad2d165c88a4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849817; l=2387;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=z2qJKY3oiAzVnUD29W/KARciQIzpSdIgYt9kWzG5isE=;
 b=ZhE0+35o3uGyBcG8WSgSxPD13L7kjsYtUG77FhuYLsqRpyQCaydwmQHL6KhvN5WcSdr+12Cin
 MbkSGsBm/bFBTPmvuHaLRevradODs4WlN5gKwrCG3deL7yR7QNxCRS2
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unlike pte_present() and pmd_present(), x86's pud_present() only tests
_PAGE_PRESENT and omits _PAGE_PROTNONE. This violates the generic
pgtable contract documented in include/linux/pgtable.h, which requires
PROT_NONE leaf entries to be treated as present.

Since commit 9cb28da54643 ("mm/gup: handle hugetlb in the generic
follow_page_mask code"), 1 GiB HugeTLB slow GUP walks through
follow_pud_mask() using pud_present() instead of
hugetlb_follow_page_mask() which used pte_present(). When a 1 GiB
HugeTLB mapping is protected with mprotect(PROT_NONE) and accessed via
FOLL_FORCE (for example ptrace PTRACE_PEEKDATA), follow_pud_mask()
returns NULL because pud_present() is false, __get_user_pages() calls
hugetlb_fault(), hugetlb_fault() sees pte_present() is true and returns
0 without changing the entry, and __get_user_pages() retries forever
until SIGKILL. Similarly, pudp_invalidate() and zap_huge_pud() warn on
!pud_present() when operating on PROT_NONE huge PUDs.

Include _PAGE_PROTNONE in pud_present() to match pte_present(). Unlike
pmd_present(), omit _PAGE_PSE because there is no anonymous THP PUD
split racing with lockless walkers, so pud_mkinvalid() entries remain
non-present to GUP-fast (while CPA and swap entries already keep
_PAGE_PRESENT and _PAGE_PROTNONE clear). All pud_present() callers
across x86, KVM, KASAN, and core mm either operate on kernel page
tables or guard sub-table descent with pud_leaf(), and generic GUP and
HMM paths now check pud_protnone() before accepting present PUD leaves.

Backports require the preceding commit ("mm/gup, hmm: honor
pud_protnone() on huge PUDs").

Fixes: 9cb28da54643 ("mm/gup: handle hugetlb in the generic follow_page_mask code")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 arch/x86/include/asm/pgtable.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/x86/include/asm/pgtable.h b/arch/x86/include/asm/pgtable.h
index c321dc41aedd..526d32b69788 100644
--- a/arch/x86/include/asm/pgtable.h
+++ b/arch/x86/include/asm/pgtable.h
@@ -1054,7 +1054,7 @@ static inline int pud_none(pud_t pud)
 
 static inline int pud_present(pud_t pud)
 {
-	return pud_flags(pud) & _PAGE_PRESENT;
+	return pud_flags(pud) & (_PAGE_PRESENT | _PAGE_PROTNONE);
 }
 
 static inline pmd_t *pud_pgtable(pud_t pud)

-- 
Git-157)

