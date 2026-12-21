From: Pavee Zheng <pavee.zheng@gmail.com>
Subject: [PATCH 0/5] mm/gup, x86, riscv: Fix PROT_NONE and userfaultfd-wp
 handling on huge PUDs
Date: Mon, 21 Dec 2026 18:43:35 +0800
Message-Id: <20261221-patch-fix-mm2-pud-hugetlb-gup-v1-0-ad2d165c88a4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrDtgRiimVyldxGSajKgN+SkF8
 e5N6/KDx9shcxLOcOt2SPyWLK+tQV06sMFsnlFcM1BPV0WkMJpiAz7lg+tKGKvDUD2XZUJfIxq
 iftDO6kGP0B4xcUv///vjdK7TzLb8pnAcX72/3tWBAAAA
X-Change-ID: 20261221-patch-fix-mm2-pud-hugetlb-gup-a22039dc9398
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849817; l=5192;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=42bMOKZF+cP9JqDVuaepcx5bnbWNykB6Ps3UafjLfKU=;
 b=GNocubuJvcbv2kou/Z2jMhlj831xbTs+0a+915yXz6bZfxeO9m1GyBFypOYEupRHMQ28+QP9H
 48xYyIoqEmaBAW0tmgRg+5flfMt1BANZXn4VIF9q8p68HTHvDSYLN9N
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 5-patch series fixes missing PROT_NONE and userfaultfd-wp checks on
huge PUD lookup paths in GUP/HMM, fixes x86 and riscv pud_present() to
treat PROT_NONE PUD leaves as present per the generic pgtable contract,
and adds a boot-time debug_vm_pgtable check for huge PUD protnone
helpers.

Patch ordering is bisectable and intentional:

1. Patch 1 defines pud_protnone() across all CONFIG_ARCH_HAS_PTE_PROTNONE
   architectures (plus the generic fallback) and wires it into
   gup_fast_pud_leaf(), follow_pud_mask(), follow_huge_pud(), and
   pud_to_hmm_pfn_flags(). This closes the existing s390 2 GiB HugeTLB
   GUP-fast PROT_NONE read bypass, enforces VM_UFFD_RWP on huge PUDs,
   and serves as a prerequisite before x86/riscv treat PROT_NONE PUDs
   as present.
2. Patch 2 defines pud_uffd() and userfaultfd_huge_pud_wp() and enforces
   userfaultfd-wp in can_follow_write_pud() so FOLL_FORCE|FOLL_WRITE
   cannot silently overwrite uffd-wp protected 1 GiB HugeTLB pages.
3. Patch 3 includes _PAGE_PROTNONE in x86's pud_present(), fixing the
   infinite FOLL_FORCE GUP livelock on mprotect(PROT_NONE) 1 GiB
   HugeTLB mappings and !pud_present() warnings on PROT_NONE huge PUDs.
4. Patch 4 includes _PAGE_PROT_NONE in riscv64's pud_present(), fixing
   both the 1 GiB HugeTLB FOLL_FORCE GUP livelock and PROT_NONE 1 GiB
   DAX PUD walkers descending into change_pmd_range() / pud_bad().
5. Patch 5 adds pud_protnone_tests() to mm/debug_vm_pgtable.c.

Note for stable backports prior to commit c6f11553c067 ("mm: decouple
protnone helpers from CONFIG_NUMA_BALANCING"): architectures inheriting
the generic pud_access_permitted() fallback (specifically s390 and
riscv, where riscv defconfig disables CONFIG_NUMA_BALANCING) must define
pud_protnone() unconditionally rather than gating it on
CONFIG_NUMA_BALANCING, so gup_fast_pud_leaf() cannot bypass PROT_NONE
when CONFIG_NUMA_BALANCING is disabled.

Based on mm/core.git for-next (e9b6349f5e89).

An AI coding assistant helped audit the GUP and arch pgtable paths,
prepare the patches and commit messages, and run the container build
and QEMU verification.

Verification (Debian 12 arm64 container, gcc 12.2.0,
x86_64-linux-gnu-gcc 12.2.0, qemu-system-x86_64, qemu-system-aarch64):
- W=1 build matrix (0 warnings in touched files):
  - x86_64 full (THP=y, HUGETLB_PAGE=y, USERFAULTFD=y, HMM_MIRROR=y,
    DEBUG_VM_PGTABLE=y)
  - x86_64 THP=n + HUGETLB_PAGE=y + USERFAULTFD=y
  - x86_64 USERFAULTFD=n + NUMA_BALANCING=n
  - arm64 full (4K pages, 1 GiB PUD HugeTLB)
  - arm64 THP=n + HUGETLB_PAGE=y + USERFAULTFD=y
- x86_64 QEMU (-cpu max,+pdpe1gb, hugepagesz=1G, DEBUG_VM_PGTABLE=y,
  proc_mem.force_override=always) and arm64 QEMU (-machine virt, 4K
  pages, hugepagesz=1G, DEBUG_VM_PGTABLE=y,
  proc_mem.force_override=always):
  - Boot-time debug_vm_pgtable passed with 0 warnings on both
    architectures (including pud_protnone_tests() on x86_64; arm64 does
    not select CONFIG_HAVE_ARCH_TRANSPARENT_HUGEPAGE_PUD).
  - 5/5 1 GiB HugeTLB runtime tests passed on both architectures:
    1) PROT_NONE + FOLL_FORCE read via /proc/self/mem succeeds without
       livelock;
    2) PROT_NONE + non-FOLL_FORCE read (process_vm_readv and pipe write)
       fails with -EFAULT;
    3) UFFD-WP async + FOLL_FORCE|FOLL_WRITE takes a WP fault and clears
       PM_UFFD_WP in /proc/self/pagemap;
    4) UFFD-RWP sync + process_vm_readv delivers UFFD_PAGEFAULT_FLAG_RWP;
    5) UFFD-RWP async + FOLL_FORCE read takes an RWP fault and clears
       PM_UFFD_WP.
  - /proc/sys/kernel/tainted == 0, 0 kernel warnings/bugs.
- Scope limitation: riscv64, powerpc, s390, and loongarch changes were
  verified by static source inspection only (no cross-toolchains for
  those architectures in the test container).

---
Pavee Zheng (5):
      mm/gup, hmm: honor pud_protnone() on huge PUDs
      mm/gup: honor userfaultfd-wp on huge PUDs
      x86/mm: treat PROT_NONE PUD entries as present in pud_present()
      riscv: mm: treat PROT_NONE PUD entries as present in pud_present()
      mm/debug_vm_pgtable: add pud_protnone_tests()

 arch/arm64/include/asm/pgtable.h             |  8 ++++++++
 arch/loongarch/include/asm/pgtable.h         |  5 +++++
 arch/powerpc/include/asm/book3s/64/pgtable.h |  5 +++++
 arch/riscv/include/asm/pgtable-64.h          |  2 +-
 arch/riscv/include/asm/pgtable.h             | 10 ++++++++++
 arch/s390/include/asm/pgtable.h              |  6 ++++++
 arch/x86/include/asm/pgtable.h               | 15 ++++++++++++++-
 include/asm-generic/pgtable_uffd.h           |  5 +++++
 include/linux/pgtable.h                      |  5 +++++
 include/linux/userfaultfd_k.h                | 12 ++++++++++++
 mm/debug_vm_pgtable.c                        | 23 +++++++++++++++++++++++
 mm/gup.c                                     | 15 ++++++++++++++-
 mm/hmm.c                                     |  2 +-
 13 files changed, 109 insertions(+), 4 deletions(-)
---
base-commit: e9b6349f5e895c119e05fcb98edcb32bfeef2c53
change-id: 20261221-patch-fix-mm2-pud-hugetlb-gup-a22039dc9398

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

