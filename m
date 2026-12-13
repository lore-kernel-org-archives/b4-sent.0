From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Sun, 13 Dec 2026 16:51:27 +0700
Subject: [PATCH 6.12.y] mm/mmap: fix VMA iterator range after a failed
 retry merge in __mmap_region()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-m1-mmap-retry-v1-1-9ed164569106@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqDMBBG4avIrJ3gREhNryJdiP62s4iVSZGKe
 HeDy2/x3kEZpsj0rA4ybJr1uxRIXdH4GZY3WKdi8o0P4qXlJJzSsLLhZztjarrYxTjiASrNapj
 1f/96Ck682+l1nhdqWwlDZwAAAA==
X-Change-ID: 20261213-m1-mmap-retry-ed089899ce7e
To: stable@vger.kernel.org
Cc: Lorenzo Stoakes <ljs@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Pedro Falcato <pfalcato@suse.de>, Jann Horn <jannh@google.com>, 
 Andrew Morton <akpm@linux-foundation.org>, Sasha Levin <sashal@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, linux-mm@kvack.org, 
 Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797155500; l=3449;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=Uhk5gbG7V8dC2ROCQAgu5qPBGGZ76c63dbsE+u+W/sY=;
 b=29JSJJtQSr57H7czqlARZDSRSDS5Dct7eleWS8jLQK2MnPldLTSJkyWABVSom8iCcm1DY5AhQ
 kuJqNeGeiwDCMZEdS4ZfwOXcg7g79LiDVw5rAzFdLcuUNoja5f0sVGk
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When ->mmap() changes the VMA flags, __mmap_region() retries the merge.
If that merge fails with -ENOMEM, it falls back to a __GFP_NOFAIL
mas_preallocate() so that the following vma_iter_store() cannot fail.
That preallocation relies on the iterator still describing [addr, end),
since commit 3cb721578ad9 ("mm/mmap: fix __mmap_region() error handling
in rare merge failure case") dropped the explicit vma_iter_config()
there.

Since commit 97f295d2d436 ("mm/vma: update VMA iterator state on error
in new VMA merge") in 6.12.119, a failed merge that moved back to the
previous VMA restores the iterator with vma_iter_next_range(). This
leaves the iterator on the range after the previous VMA. That is the
gap, which can extend past end, or, for a MAP_FIXED mapping over
existing VMAs, the first old VMA, which is still in the tree at this
point. Before that commit, the iterator was left on the previous VMA,
which is not [addr, end) either.

The NOFAIL preallocation is then done for the wrong range, and
vma_iter_store() writes the new VMA with a store type computed for that
range. In the MAP_FIXED case, old VMAs that should have been overwritten
stay in the tree after vms_complete_munmap_vmas() frees them. This leads
to a use-after-free of a vm_area_struct (for example in acct_collect()
at exit) and to bad page map reports.

Set the iterator back to the new VMA's range before the NOFAIL
preallocation. This also covers a failed merge that did not move back,
where commit_merge() left the iterator on the merged range.

This needs an allocation failure in the retry merge, so it is hard to
hit outside fault injection, which is how syzkaller found it. On
6.12.121 with KASAN, the reproducer crashes the unpatched kernel and
runs clean with this patch while the injected failure still hits the
retry merge. The mm selftests map_fixed_noreplace, mremap_test,
mremap_dontunmap, mlock2-tests and madv_populate give the same results
before and after.

This is a stable-only fix. The retry merge in __mmap_region() was
reworked upstream after v6.12 and mainline no longer has it there;
__mmap_new_vma() sets the iterator range right before preallocating. So
there is no upstream commit to backport.

Fixes: 3cb721578ad9 ("mm/mmap: fix __mmap_region() error handling in rare merge failure case")
Fixes: 97f295d2d436 ("mm/vma: update VMA iterator state on error in new VMA merge")
Cc: stable@vger.kernel.org # 6.12.y
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
Stable-only fix for a 6.12.y regression; mainline does not have this
code path.
---
 mm/mmap.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/mm/mmap.c b/mm/mmap.c
index e2c51c6ed8..a62c130ffd 100644
--- a/mm/mmap.c
+++ b/mm/mmap.c
@@ -1515,6 +1515,12 @@ static unsigned long __mmap_region(struct file *file, unsigned long addr,
 			 * ensure the allocation for the store succeeds.
 			 */
 			if (vmg_nomem(&vmg)) {
+				/*
+				 * The failed merge can leave the iterator on
+				 * another range, so point it back at the new
+				 * VMA's range before preallocating.
+				 */
+				vma_iter_config(&vmi, addr, end);
 				mas_preallocate(&vmi.mas, vma,
 						GFP_KERNEL|__GFP_NOFAIL);
 			}

---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261213-m1-mmap-retry-ed089899ce7e

Best regards,
-- 
Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>

