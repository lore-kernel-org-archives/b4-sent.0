From: David Zhuang <i@dz.ax>
Subject: [PATCH 0/2] mm/mremap: keep soft-dirty when moving whole page
 tables
Date: Mon, 28 Dec 2026 22:41:20 -0700
Message-Id: <20261228-mremap-softdirty-v1-0-3c73d5dfbedc@dz.ax>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAABIM2sC/yXMSQ6DMAxA0asgr4kEbhnEVRCLFJzWSAyyQwVCu
 XtTWL7F/ycoCZNCk5wg9GXlZY7I0wT6j53fZHiIBsywzBFrMwlNdjW6OD+w+MNU+HBPyoqyQAs
 xW4Uc79ey7W7r9hqp9/8PhPAD4JF3OXQAAAA=
X-Change-ID: 20261228-mremap-softdirty-723f4e05652a
To: David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>, Lorenzo Stoakes <ljs@kernel.org>, 
 Suren Baghdasaryan <surenb@google.com>, Pedro Falcato <pfalcato@suse.de>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 David Zhuang <i@dz.ax>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798522884; l=3668; i=i@dz.ax;
 s=20261229; h=from:subject:message-id;
 bh=ajXZXFHC+U41Y+Pzq1qkGuTIQzqyPowzFrYB8QR0Cv4=;
 b=P64lyqWnlfa1V5VBVq91MeOH3EvE5Lq2vfc87RpgNxsRRCIHQZy4AdmeiVy5h6JPCwSfKzzoI
 FCoB/18+VUKDUaXxMBFoYJCBtTzge8Z0VtKCiXcOgdSHpLKN4CmPhnV
X-Developer-Key: i=i@dz.ax; a=ed25519;
 pk=TtanTREq5cWOG+6e8sZXtulzH2BkVckrxTxQ7i9Wna4=
X-Endpoint-Received: by B4 Relay for i@dz.ax/20261229 with auth_id=2033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An incremental CRIU dump can restore stale data after a process moves
memory with mremap(). If source and destination are both PMD- or
PUD-aligned, mremap() relinks whole page tables and, unlike when it moves
individual entries, does not mark the moved pages as soft-dirty. The
destination then reads as clean although its contents changed.

Patch 1 marks the destination VMA soft-dirty when a page table was moved.
The page table is still moved as a whole. Patch 2 adds a selftest.

A small reproducer populates the source, clears soft-dirty, calls mremap()
and counts the moved pages that pagemap does not report as soft-dirty:

                                              pages   missed   missed
                                                      before   after
  8 MiB, PMD-aligned                           2048     2048        0
  8 MiB, PMD-aligned, MREMAP_DONTUNMAP         2048     2048        0
  8 MiB, not PMD-aligned (control)             2048        0        0
  3 MiB, PMD-aligned                            768      512        0
  1 GiB, PUD-aligned, one page per 2 MiB        512      512        0

The trade-off: VM_SOFTDIRTY covers a whole VMA. If the destination was
merged with an adjacent VMA, the clean pages of that neighbour are reported
as soft-dirty too, until soft-dirty is cleared the next time. The next
incremental dump can therefore be larger than necessary, but it is not
missing any data. Marking the moved entries one by one would be precise,
but it would bring back the walk that moving the page table avoids. Moves
that do not relink a page table are not affected.

UFFDIO_MOVE had similar gaps, which were recently fixed in commit
0d6153c3e4af ("userfaultfd: mark zero pages moved by UFFDIO_MOVE
soft-dirty") and commit c1bbd603c642 ("userfaultfd: mark THPs moved by
UFFDIO_MOVE soft-dirty"), with mremap() as the reference behaviour.

Testing, on x86-64 in a KVM guest, on the base commit with and without
patch 1, with PROVE_LOCKING, DEBUG_VM and PAGE_TABLE_CHECK enabled:

 - soft-dirty: the two new PMD-aligned cases fail without patch 1 and pass
   with it, in 3 out of 3 runs each. All other cases pass on both kernels.
 - mremap_test: no failures on either kernel.
 - With allocation failures injected into mremap() after it had moved a
   page table, the move was reverted and the adjacent, merged VMA stayed
   clean.
 - No lockdep, DEBUG_VM or page table check reports.
 - mm/mremap.c also builds with CONFIG_MEM_SOFT_DIRTY=n.

Not tested: other architectures, and soft-dirty after moving file-backed or
shared mappings. Performance was not measured.

Use of tools: AI coding assistants (Pi among them) were used to
find the problem, to write the reproducer, both patches, the changelogs and
this cover letter, and to build and test the kernels as described above.

Note for stable trees: trees without commit 6707915e030a ("mm: propagate
VM_SOFTDIRTY on merge") need that commit as well, because a later VMA merge
can otherwise drop the flag again.

Signed-off-by: David Zhuang <i@dz.ax>
---
David Zhuang (2):
      mm/mremap: mark the VMA soft-dirty when moving whole page tables
      selftests/mm: test soft-dirty after moving a page table with mremap()

 mm/internal.h                           |  1 +
 mm/mremap.c                             | 11 +++++++
 tools/testing/selftests/mm/soft-dirty.c | 54 ++++++++++++++++++++++++++++++++-
 3 files changed, 65 insertions(+), 1 deletion(-)
---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261228-mremap-softdirty-723f4e05652a

Best regards,
--  
David Zhuang <i@dz.ax>

