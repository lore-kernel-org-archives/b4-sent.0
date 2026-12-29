From: David Zhuang <i@dz.ax>
Date: Mon, 28 Dec 2026 22:41:21 -0700
Subject: [PATCH 1/2] mm/mremap: mark the VMA soft-dirty when moving whole
 page tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mremap-softdirty-v1-1-3c73d5dfbedc@dz.ax>
References: <20261228-mremap-softdirty-v1-0-3c73d5dfbedc@dz.ax>
In-Reply-To: <20261228-mremap-softdirty-v1-0-3c73d5dfbedc@dz.ax>
To: David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>, Lorenzo Stoakes <ljs@kernel.org>, 
 Suren Baghdasaryan <surenb@google.com>, Pedro Falcato <pfalcato@suse.de>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 David Zhuang <i@dz.ax>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798522884; l=4108; i=i@dz.ax;
 s=20261229; h=from:subject:message-id;
 bh=rYQh+C8WA+AT20XWHAcnlTNMxEZ03ScESkjrc+C8xJM=;
 b=AhwfP3t6RcooAKKllLWvGQ78SK5kN/lAE/BGeQ8aAYZUbqCwlg30qpo/D+Os45ncRnqPgXyHR
 HjdS768si4aDhJZa/Uo1doJLbKoAThy4bAyTVhmZtOemZ9RYGGFFV56
X-Developer-Key: i=i@dz.ax; a=ed25519;
 pk=TtanTREq5cWOG+6e8sZXtulzH2BkVckrxTxQ7i9Wna4=
X-Endpoint-Received: by B4 Relay for i@dz.ax/20261229 with auth_id=2033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An incremental CRIU dump can restore stale data after mremap() moved a
mapping, because the moved pages may not be reported as soft-dirty.

mremap() is meant to report them: move_ptes() and move_huge_pmd() mark
every entry they move, "so we can notice in userspace the ptes were
moved". But when source and destination are both PMD- or PUD-aligned,
move_normal_pmd() and move_normal_pud() relink a whole page table and
never look at its entries. The entries keep their old soft-dirty state,
and pagemap does not look for soft-dirty in non-leaf entries, so the
destination reads as clean although its contents changed.
MREMAP_DONTUNMAP takes the same paths.

Walking the entries to mark them would defeat the purpose of moving the
page table. Instead, remember in struct pagetable_move_control that a
page table was moved, and let copy_vma_and_data() set VMA_SOFTDIRTY_BIT on
the new VMA with vma_set_flags(), as is already done for the new memory
of mmap() and brk(). Do this only once the move has succeeded, so that a
failed and reverted move marks nothing.

The flag covers the whole VMA. If copy_vma() merged the destination into
an adjacent VMA, or if the destination is larger than the moved range,
the rest of that VMA is reported as soft-dirty as well until soft-dirty is
cleared the next time. That can make an incremental dump larger, but it
does not lose data. Moves that do not relink a page table are still
tracked per entry and do not affect their neighbours.

UFFDIO_MOVE was recently fixed to report all moved pages, with mremap() as
the reference, in commit 0d6153c3e4af ("userfaultfd: mark zero pages moved
by UFFDIO_MOVE soft-dirty") and commit c1bbd603c642 ("userfaultfd: mark
THPs moved by UFFDIO_MOVE soft-dirty").

The problem was found, and this patch written and tested, with the help of
AI coding assistants (Claude Code among them). See the cover letter.

Fixes: 2c91bd4a4e2e ("mm: speed up mremap by 20x on large regions")
Fixes: c49dd3401802 ("mm: speedup mremap on 1GB or larger regions")
Cc: stable@vger.kernel.org
Signed-off-by: David Zhuang <i@dz.ax>
---
 mm/internal.h |  1 +
 mm/mremap.c   | 11 +++++++++++
 2 files changed, 12 insertions(+)

diff --git a/mm/internal.h b/mm/internal.h
index cb8bcac72..31688ffd4 100644
--- a/mm/internal.h
+++ b/mm/internal.h
@@ -121,6 +121,7 @@ struct pagetable_move_control {
 
 	bool need_rmap_locks; /* Do rmap locks need to be taken? */
 	bool for_stack; /* Is this an early temp stack being moved? */
+	bool moved_pgtable; /* Was a whole PMD/PUD page table moved? */
 };
 
 #define PAGETABLE_MOVE(name, old_, new_, old_addr_, new_addr_, len_)	\
diff --git a/mm/mremap.c b/mm/mremap.c
index a06cbf63c..5ab2e48bf 100644
--- a/mm/mremap.c
+++ b/mm/mremap.c
@@ -367,6 +367,7 @@ static bool move_normal_pmd(struct pagetable_move_control *pmc,
 	VM_BUG_ON(!pmd_none(*new_pmd));
 
 	pmd_populate(mm, new_pmd, pmd_pgtable(pmd));
+	pmc->moved_pgtable = true;
 	flush_tlb_range(vma, pmc->old_addr, pmc->old_addr + PMD_SIZE);
 out_unlock:
 	double_pt_unlock(old_ptl, new_ptl);
@@ -414,6 +415,7 @@ static bool move_normal_pud(struct pagetable_move_control *pmc,
 	VM_BUG_ON(!pud_none(*new_pud));
 
 	pud_populate(mm, new_pud, pud_pgtable(pud));
+	pmc->moved_pgtable = true;
 	flush_tlb_range(vma, pmc->old_addr, pmc->old_addr + PUD_SIZE);
 out_unlock:
 	double_pt_unlock(old_ptl, new_ptl);
@@ -1305,6 +1307,15 @@ static int copy_vma_and_data(struct vma_remap_struct *vrm,
 		vrm->old_len = vrm->new_len;
 		vrm->addr = vrm->new_addr;
 	} else {
+		/*
+		 * Moving a whole page table leaves its leaf entries untouched.
+		 * Mark the destination VMA soft-dirty only after success so
+		 * rollback leaves any merged neighbour clean.  The flag covers
+		 * the entire VMA and survives subsequent merges.  See
+		 * commit 6707915e030a ("mm: propagate VM_SOFTDIRTY on merge").
+		 */
+		if (pmc.moved_pgtable && pgtable_supports_soft_dirty())
+			vma_set_flags(new_vma, VMA_SOFTDIRTY_BIT);
 		mremap_userfaultfd_prep(new_vma, vrm->uf);
 	}
 

-- 
2.47.3

