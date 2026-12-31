From: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
Date: Thu, 31 Dec 2026 17:35:51 +0530
Subject: [PATCH v2] drm/xe/userptr: Wait for the deferred TLB invalidation
 before unmapping
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-gift-2-1231-173201-v2-1-e0a8d6f434e0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAyF4atEnrGEHRREr1IxtMQBM9AqSatKK
 HdvgO19w/t3SBJVEtzMDlG+mvS1VXBjYFoe2yyovhq4ZUdsCWcNGRnPTb3lltBz74PzJK4boB7
 fUYL+zuh9vJw+z1WmfJSglD/tSrchdgAAAA==
X-Change-ID: 20261231-gift-2-1231-173201-d27df6d1e649
To: Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: intel-xe@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Rahul Kumar Rai <learn.rahul.rai@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798718753; l=3403;
 i=learn.rahul.rai@gmail.com; s=20260822; h=from:subject:message-id;
 bh=2FszXzLGbOcIyjWk6xI3CNd+vMvbiKymk/7duYEh3Qk=;
 b=RFV9WSEk7VLvD6KPObaQPisdC8eand7owia0jgYX7GfxN8XSN1cUt7zuCh75CuGWXZ4++pRDQ
 EzdD2i3FZhpA6nYGmgCQb3vSE6lwM87GNKUtWDQuHZPoa6sirttffUW
X-Developer-Key: i=learn.rahul.rai@gmail.com; a=ed25519;
 pk=FKMDyIZj21KmruJbeSaCjxqun1AusvFUl0dM21tRMF4=
X-Endpoint-Received: by B4 Relay for learn.rahul.rai@gmail.com/20260822 with auth_id=970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If userptr->finish is already in use, xe_vma_userptr_do_inval() falls
back to xe_vm_invalidate_vma(). When the owner of the finish has deferred
its TLB wait, tile_invalidated is already set, so xe_vm_invalidate_vma()
finds nothing to zap and returns without waiting. The pages are then
unmapped while the owner's TLB invalidation is still in flight:

  invalidation A                    invalidation B, same userptr
  zap PTEs, submit TLB inval,
  return &finish
                                    finish in use
                                    xe_vm_invalidate_vma(): no wait
                                    unmap pages, return NULL
                                    caller frees the pages
  (TLB inval still in flight)
  invalidate_finish: wait

Two threads unmapping different pages of the same userptr can hit this.

Wait for userptr->inval_batch if tlb_inval_submitted is set. If it is not
set, pass1 took the finish because of an unsignaled bind fence and nothing
has been zapped yet, so keep the xe_vm_invalidate_vma() call there.

Found by reading the code and checked with a TLA+ model. Compile tested
only, I don't have hardware for fault mode. AI assistants (Claude Code)
helped with the analysis, the patch and this message.

Fixes: f7093ebf612f ("drm/xe/userptr: Defer Waiting for TLB invalidation to the second pass if possible")
Signed-off-by: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
---
Changes in v2:
- Wait for the deferred batch instead of also calling
  xe_vm_invalidate_vma(), which has nothing to zap there and whose
  CONFIG_PROVE_LOCKING dma-resv check could fire spuriously after the
  wait (Matthew Brost, Sashiko)
- Keep the call for a finish that pass1 took because of a pending bind
  fence. Nothing has been zapped on that path yet. Say so in the code
  and in the commit message.
- Link to v1: https://lore.kernel.org/r/20261223-userptr-tlb-wait-v1-1-57cd101144d6@gmail.com
---
 drivers/gpu/drm/xe/xe_userptr.c | 21 +++++++++++++++++++--
 1 file changed, 19 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/xe/xe_userptr.c b/drivers/gpu/drm/xe/xe_userptr.c
index 39806ca9f54a..c2aed309eeb6 100644
--- a/drivers/gpu/drm/xe/xe_userptr.c
+++ b/drivers/gpu/drm/xe/xe_userptr.c
@@ -166,8 +166,25 @@ xe_vma_userptr_do_inval(struct xe_vm *vm, struct xe_userptr_vma *uvma, bool is_d
 			XE_WARN_ON(err);
 			return &userptr->finish;
 		}
-		err = xe_vm_invalidate_vma(vma);
-		XE_WARN_ON(err);
+		if (userptr->tlb_inval_submitted) {
+			/*
+			 * The owner of userptr->finish has zapped the PTEs
+			 * and submitted the TLB invalidation, but has not
+			 * waited for it. xe_vm_invalidate_vma() would find
+			 * nothing to zap and return at once. Wait for the
+			 * owner's TLB invalidation instead, or the pages
+			 * would be unmapped while the GPU may still reach
+			 * them through stale TLB entries.
+			 */
+			xe_tlb_inval_batch_wait(&userptr->inval_batch);
+		} else {
+			/*
+			 * The finish was taken in pass1 because a bind fence
+			 * was still pending. Nothing has been zapped yet.
+			 */
+			err = xe_vm_invalidate_vma(vma);
+			XE_WARN_ON(err);
+		}
 	}
 
 	if (is_deferred)

---
base-commit: 956b03b2ecdd6305e204079df5d78236c049da40
change-id: 20261231-gift-2-1231-173201-d27df6d1e649

Best regards,
--  
Rahul Kumar Rai <learn.rahul.rai@gmail.com>

