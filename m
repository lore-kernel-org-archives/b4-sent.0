From: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
Date: Thu, 31 Dec 2026 17:43:21 +0530
Subject: [PATCH v2] drm/xe/pagefault: Wake a worker which is asleep for a
 new page fault
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-gift-1-1231-174212-v2-1-6f6e53567c0b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqEMAyF4atI1hMwadEyV5FZWI0aF460KoJ4d
 6vu3rd4/wFRgkqEb3ZAkE2j/qcE/mTQDPXUC2qbDJxzQWwIe+0WJHw2lZaJ0Vkj7E1unSshHec
 gne5PtPq9jqsfpVnuEpznBeXHRDt2AAAA
X-Change-ID: 20261231-gift-1-1231-174212-843e2b304887
To: Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: intel-xe@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Rahul Kumar Rai <learn.rahul.rai@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798719202; l=4854;
 i=learn.rahul.rai@gmail.com; s=20260822; h=from:subject:message-id;
 bh=H8oD9Pc22eDAukPsZtys2+OtWlac3rxJ0QvURMbBTrc=;
 b=mxsbPwZmBbAVRnNEUinWRnQ/AoefIVTkMPIRHK0cMejODDBgbkB+OLLsD775jGCRSLT3+NgE+
 ZU2eB7/HzHQBTp5xv+oVnez0V9yYw5TrVf8GVoVkN+rjbekSZiC38Ga
X-Developer-Key: i=learn.rahul.rai@gmail.com; a=ed25519;
 pk=FKMDyIZj21KmruJbeSaCjxqun1AusvFUl0dM21tRMF4=
X-Endpoint-Received: by B4 Relay for learn.rahul.rai@gmail.com/20260822 with auth_id=970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

All page fault workers share one queue, but xe_pagefault_handler() wakes
them by turn. If it is the turn of a worker which is busy, queue_work()
only marks it pending. The new fault then waits for the unrelated one,
even if another worker is asleep:

  IRQ                    worker 0           worker 1
  fault A, wake 0        service A
  fault B, wake 1        .                  service B, return
  fault C, wake 0        .                  (asleep)
                         A done
                         service C

Skip workers whose cache is valid, they are servicing a fault. If all of
them are busy no wakeup is needed, each one looks at the queue again when
it is done.

Chained faults which don't match the serviced range are put back into the
queue without a wakeup, so one worker ends up servicing all of them. Wake
another worker when faults are left in the queue. With 16 such faults,
8 workers and 20 ms per fault this takes 62 ms instead of 323 ms.

Tested by running xe_pagefault.c on User Mode Linux with a sleep instead
of the real servicing, not on hardware. AI assistants (Claude Code) helped
with the analysis, the test, the patch and this message.

Fixes: 6c1004142270 ("drm/xe: Use a single page-fault queue with multiple workers")
Signed-off-by: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
---
Changes in v2:
- Drop pf_work->awake. Keep xe->usm.current_pf_work and move on to the
  next worker if the cache of the chosen one is valid (Matthew Brost)
- Link to v1: https://lore.kernel.org/r/20261223-pagefault-wake-v1-1-c4412fc147e5@gmail.com
---
 drivers/gpu/drm/xe/xe_pagefault.c | 48 +++++++++++++++++++++++++--------------
 1 file changed, 31 insertions(+), 17 deletions(-)

diff --git a/drivers/gpu/drm/xe/xe_pagefault.c b/drivers/gpu/drm/xe/xe_pagefault.c
index 77436d7faaa7..31d5b26ce709 100644
--- a/drivers/gpu/drm/xe/xe_pagefault.c
+++ b/drivers/gpu/drm/xe/xe_pagefault.c
@@ -506,6 +506,31 @@ static bool xe_pagefault_queue_empty(struct xe_pagefault_queue *pf_queue)
 	return pf_queue->head == pf_queue->tail;
 }
 
+/*
+ * Workers share the queue, but a wakeup is addressed to a single worker, and
+ * queueing the work of a worker which is servicing a fault does not run it
+ * until that fault is done. So skip workers whose cache is valid, they are
+ * servicing a fault. If that is true for all of them, no wakeup is needed,
+ * since each worker looks at the queue again after its fault.
+ */
+static void xe_pagefault_wake_worker(struct xe_device *xe)
+{
+	int i;
+
+	lockdep_assert_held(&xe->usm.pf_queue.lock);
+
+	for (i = 0; i < xe->info.num_pf_work; ++i) {
+		struct xe_pagefault_work *pf_work = xe->usm.pf_workers +
+			xe->usm.current_pf_work++ % xe->info.num_pf_work;
+
+		if (pf_work->cache.start != XE_PAGEFAULT_CACHE_START_INVALID)
+			continue;
+
+		queue_work(xe->usm.pagefault_wq, &pf_work->work);
+		break;
+	}
+}
+
 static bool xe_pagefault_queue_pop(struct xe_pagefault_queue *pf_queue,
 				   struct xe_pagefault **pf, int id)
 {
@@ -579,8 +604,11 @@ static bool xe_pagefault_queue_pop(struct xe_pagefault_queue *pf_queue,
 			continue;
 		}
 
-		if (!xe_pagefault_try_chain(pf_queue, lpf))
+		if (!xe_pagefault_try_chain(pf_queue, lpf)) {
+			/* More to do than this worker can service at once */
+			xe_pagefault_wake_worker(xe);
 			break;
+		}
 
 		xe_pagefault_queue_advance(pf_queue);
 	}
@@ -927,23 +955,12 @@ void xe_pagefault_reset(struct xe_device *xe, struct xe_gt *gt)
 	xe_pagefault_queue_reset(xe, gt, &xe->usm.pf_queue);
 }
 
-/*
- * This function can race with multiple page fault producers, but worst case we
- * stick a page fault on the same queue for consumption.
- */
-static int xe_pagefault_work_index(struct xe_device *xe)
-{
-	lockdep_assert_held(&xe->usm.pf_queue.lock);
-
-	return xe->usm.current_pf_work++ % xe->info.num_pf_work;
-}
-
 /**
  * xe_pagefault_handler() - Page fault handler
  * @xe: xe device instance
  * @pf: Page fault
  *
- * Sink the page fault to a queue (i.e., a memory buffer) and queue a worker to
+ * Sink the page fault to a queue (i.e., a memory buffer) and wake a worker to
  * service it. Safe to be called from IRQ or process context. Reclaim safe.
  *
  * Return: 0 on success, errno on failure
@@ -970,10 +987,7 @@ int xe_pagefault_handler(struct xe_device *xe, struct xe_pagefault *pf)
 			xe_pagefault_queue_advance(pf_queue);
 		}
 	} else {
-		int work_index = xe_pagefault_work_index(xe);
-
-		queue_work(xe->usm.pagefault_wq,
-			   &xe->usm.pf_workers[work_index].work);
+		xe_pagefault_wake_worker(xe);
 	}
 
 	return 0;

---
base-commit: 956b03b2ecdd6305e204079df5d78236c049da40
change-id: 20261231-gift-1-1231-174212-843e2b304887

Best regards,
--  
Rahul Kumar Rai <learn.rahul.rai@gmail.com>

