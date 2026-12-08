From: Bin Luo <luob87709@gmail.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>, linux-media@vger.kernel.org
Cc: Hans Verkuil <hverkuil@kernel.org>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH] media: v4l2-mem2mem: fix job_work and m2m_ctx teardown
 use-after-free
Date: Tue, 08 Dec 2026 18:29:12 +0800
Message-ID: <20261208102912.368-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796725752; l=10453;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=iyHjE4duZsrUglK/QDHd9ApNzH7tParsigPI7++dZmU=;
 b=texkx1Eo95UYP5WoKtW42kT3zecBBYwnqVEUzJ8Qvd4AkJy8M373SAd1xpYDgEA+byXo5zpvu
 EEHyHscXuF7Bnn9kBM8N+bRJO0qsWvygp1VO3Kh/cQgYzdrXmJVjKWb
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

v4l2_m2m_release() directly frees m2m_dev without cancelling or waiting
for m2m_dev->job_work, which is scheduled asynchronously from
v4l2_m2m_job_finish() and v4l2_m2m_buf_done_and_job_finish().

When a device is unbound while a context is streaming and the last file
descriptor is closed right after a job finishes, v4l2_m2m_ctx_release()
returns immediately and video_device release calls v4l2_m2m_release()
while job_work is still pending or running on system_wq. This triggers
an active work_struct free warning under CONFIG_DEBUG_OBJECTS_WORK and a
use-after-free in v4l2_m2m_device_run_work() -> v4l2_m2m_try_run():

  [    3.071344] ODEBUG: free active (active state 0) object: 0000000017ad6ea0 object type: work_struct hint: v4l2_m2m_device_run_work+0x0/0x20
  [    3.263030]  debug_check_no_obj_freed+0x4b7/0x600
  [    3.298675]  kfree+0x2e0/0x530
  [    3.309676]  vim2m_device_release+0x47/0x70
  [    3.315001]  device_release+0xcd/0x240
  [    3.318657]  kobject_put+0x14d/0x280
  [    3.323925]  v4l2_release+0x2e6/0x3c0

In addition, v4l2_m2m_job_finish() and v4l2_m2m_buf_done_and_job_finish()
currently clear TRANS_RUNNING, wake up m2m_ctx->finished, and release
m2m_dev->job_spinlock before calling v4l2_m2m_schedule_next_job(). A
concurrent v4l2_m2m_cancel_job() -> v4l2_m2m_ctx_release() can wake up
and free m2m_ctx (and subsequently m2m_dev) while
v4l2_m2m_schedule_next_job() is still dereferencing m2m_ctx and
scheduling m2m_dev->job_work. Likewise, wait_event() in
v4l2_m2m_cancel_job() checks TRANS_RUNNING without holding job_spinlock
and can return before wake_up(&m2m_ctx->finished) completes.

Fix these teardown races by:
- Calling __v4l2_m2m_try_queue_locked() and scheduling job_work (only
  when job_queue is non-empty) inside _v4l2_m2m_job_finish() under
  m2m_dev->job_spinlock before clearing TRANS_RUNNING and waking waiters.
- Acquiring and releasing m2m_dev->job_spinlock after wait_event() in
  v4l2_m2m_cancel_job() so _v4l2_m2m_job_finish() has finished touching
  m2m_ctx before v4l2_m2m_cancel_job() returns.
- Calling disable_work_sync(&m2m_dev->job_work) before kfree(m2m_dev) in
  v4l2_m2m_release(), while preserving NULL-safety.

Fixes: cbd9463da1b1 ("media: v4l2-mem2mem: Avoid calling .device_run in v4l2_m2m_job_finish")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/media/v4l2-core/v4l2-mem2mem.c | 113 ++++++++++++-------------
 1 file changed, 55 insertions(+), 58 deletions(-)

diff --git a/drivers/media/v4l2-core/v4l2-mem2mem.c b/drivers/media/v4l2-core/v4l2-mem2mem.c
index a65cbb124cfe..14a8050a67b3 100644
--- a/drivers/media/v4l2-core/v4l2-mem2mem.c
+++ b/drivers/media/v4l2-core/v4l2-mem2mem.c
@@ -282,20 +282,22 @@ static void v4l2_m2m_try_run(struct v4l2_m2m_dev *m2m_dev)
 }
 
 /*
- * __v4l2_m2m_try_queue() - queue a job
+ * __v4l2_m2m_try_queue_locked() - queue a job
  * @m2m_dev: m2m device
  * @m2m_ctx: m2m context
  *
  * Check if this context is ready to queue a job.
  *
- * This function can run in interrupt context.
+ * Assumes m2m_dev->job_spinlock is held. This function can run in interrupt
+ * context.
  */
-static void __v4l2_m2m_try_queue(struct v4l2_m2m_dev *m2m_dev,
-				 struct v4l2_m2m_ctx *m2m_ctx)
+static void __v4l2_m2m_try_queue_locked(struct v4l2_m2m_dev *m2m_dev,
+					struct v4l2_m2m_ctx *m2m_ctx)
 {
-	unsigned long flags_job;
 	struct vb2_v4l2_buffer *dst, *src;
 
+	lockdep_assert_held(&m2m_dev->job_spinlock);
+
 	dprintk("Trying to schedule a job for m2m_ctx: %p\n", m2m_ctx);
 
 	if (!m2m_ctx->out_q_ctx.q.streaming ||
@@ -307,28 +309,26 @@ static void __v4l2_m2m_try_queue(struct v4l2_m2m_dev *m2m_dev,
 		return;
 	}
 
-	spin_lock_irqsave(&m2m_dev->job_spinlock, flags_job);
-
 	/* If the context is aborted then don't schedule it */
 	if (m2m_ctx->job_flags & TRANS_ABORT) {
 		dprintk("Aborted context\n");
-		goto job_unlock;
+		return;
 	}
 
 	if (m2m_ctx->job_flags & TRANS_QUEUED) {
 		dprintk("On job queue already\n");
-		goto job_unlock;
+		return;
 	}
 
 	src = v4l2_m2m_next_src_buf(m2m_ctx);
 	dst = v4l2_m2m_next_dst_buf(m2m_ctx);
 	if (!src && !m2m_ctx->out_q_ctx.buffered) {
 		dprintk("No input buffers available\n");
-		goto job_unlock;
+		return;
 	}
 	if (!dst && !m2m_ctx->cap_q_ctx.buffered) {
 		dprintk("No output buffers available\n");
-		goto job_unlock;
+		return;
 	}
 
 	m2m_ctx->new_frame = true;
@@ -344,7 +344,7 @@ static void __v4l2_m2m_try_queue(struct v4l2_m2m_dev *m2m_dev,
 
 		if (!dst && !m2m_ctx->cap_q_ctx.buffered) {
 			dprintk("No output buffers available after returning held buffer\n");
-			goto job_unlock;
+			return;
 		}
 	}
 
@@ -355,20 +355,17 @@ static void __v4l2_m2m_try_queue(struct v4l2_m2m_dev *m2m_dev,
 
 	if (m2m_ctx->has_stopped) {
 		dprintk("Device has stopped\n");
-		goto job_unlock;
+		return;
 	}
 
-	if (m2m_dev->m2m_ops->job_ready
-		&& (!m2m_dev->m2m_ops->job_ready(m2m_ctx->priv))) {
+	if (m2m_dev->m2m_ops->job_ready &&
+	    !m2m_dev->m2m_ops->job_ready(m2m_ctx->priv)) {
 		dprintk("Driver not ready\n");
-		goto job_unlock;
+		return;
 	}
 
 	list_add_tail(&m2m_ctx->queue, &m2m_dev->job_queue);
 	m2m_ctx->job_flags |= TRANS_QUEUED;
-
-job_unlock:
-	spin_unlock_irqrestore(&m2m_dev->job_spinlock, flags_job);
 }
 
 /**
@@ -386,8 +383,12 @@ job_unlock:
 void v4l2_m2m_try_schedule(struct v4l2_m2m_ctx *m2m_ctx)
 {
 	struct v4l2_m2m_dev *m2m_dev = m2m_ctx->m2m_dev;
+	unsigned long flags;
+
+	spin_lock_irqsave(&m2m_dev->job_spinlock, flags);
+	__v4l2_m2m_try_queue_locked(m2m_dev, m2m_ctx);
+	spin_unlock_irqrestore(&m2m_dev->job_spinlock, flags);
 
-	__v4l2_m2m_try_queue(m2m_dev, m2m_ctx);
 	v4l2_m2m_try_run(m2m_dev);
 }
 EXPORT_SYMBOL_GPL(v4l2_m2m_try_schedule);
@@ -428,7 +429,14 @@ static void v4l2_m2m_cancel_job(struct v4l2_m2m_ctx *m2m_ctx)
 			m2m_dev->m2m_ops->job_abort(m2m_ctx->priv);
 		dprintk("m2m_ctx %p running, will wait to complete\n", m2m_ctx);
 		wait_event(m2m_ctx->finished,
-				!(m2m_ctx->job_flags & TRANS_RUNNING));
+			   !(m2m_ctx->job_flags & TRANS_RUNNING));
+		/*
+		 * Wait until _v4l2_m2m_job_finish() has completed wake_up()
+		 * on m2m_ctx->finished and released job_spinlock before
+		 * returning to callers that may free m2m_ctx.
+		 */
+		spin_lock_irqsave(&m2m_dev->job_spinlock, flags);
+		spin_unlock_irqrestore(&m2m_dev->job_spinlock, flags);
 	} else if (m2m_ctx->job_flags & TRANS_QUEUED) {
 		list_del(&m2m_ctx->queue);
 		m2m_ctx->job_flags &= ~(TRANS_QUEUED | TRANS_RUNNING);
@@ -441,51 +449,43 @@ static void v4l2_m2m_cancel_job(struct v4l2_m2m_ctx *m2m_ctx)
 	}
 }
 
-/*
- * Schedule the next job, called from v4l2_m2m_job_finish() or
- * v4l2_m2m_buf_done_and_job_finish().
- */
-static void v4l2_m2m_schedule_next_job(struct v4l2_m2m_dev *m2m_dev,
-				       struct v4l2_m2m_ctx *m2m_ctx)
-{
-	/*
-	 * This instance might have more buffers ready, but since we do not
-	 * allow more than one job on the job_queue per instance, each has
-	 * to be scheduled separately after the previous one finishes.
-	 */
-	__v4l2_m2m_try_queue(m2m_dev, m2m_ctx);
-
-	/*
-	 * We might be running in atomic context,
-	 * but the job must be run in non-atomic context.
-	 */
-	schedule_work(&m2m_dev->job_work);
-}
-
 /*
  * Assumes job_spinlock is held, called from v4l2_m2m_job_finish() or
  * v4l2_m2m_buf_done_and_job_finish().
  */
-static bool _v4l2_m2m_job_finish(struct v4l2_m2m_dev *m2m_dev,
+static void _v4l2_m2m_job_finish(struct v4l2_m2m_dev *m2m_dev,
 				 struct v4l2_m2m_ctx *m2m_ctx)
 {
+	lockdep_assert_held(&m2m_dev->job_spinlock);
+
 	if (!m2m_dev->curr_ctx || m2m_dev->curr_ctx != m2m_ctx) {
 		dprintk("Called by an instance not currently running\n");
-		return false;
+		return;
 	}
 
-	list_del(&m2m_dev->curr_ctx->queue);
-	m2m_dev->curr_ctx->job_flags &= ~(TRANS_QUEUED | TRANS_RUNNING);
-	wake_up(&m2m_dev->curr_ctx->finished);
+	list_del(&m2m_ctx->queue);
+	m2m_ctx->job_flags &= ~TRANS_QUEUED;
 	m2m_dev->curr_ctx = NULL;
-	return true;
+
+	/*
+	 * Try to queue the next job for this instance and schedule job_work
+	 * while still holding job_spinlock and before clearing TRANS_RUNNING
+	 * and waking waiters. Otherwise a concurrent v4l2_m2m_ctx_release()
+	 * could free m2m_ctx (and subsequently m2m_dev) before the next job
+	 * is scheduled.
+	 */
+	__v4l2_m2m_try_queue_locked(m2m_dev, m2m_ctx);
+	if (!list_empty(&m2m_dev->job_queue))
+		schedule_work(&m2m_dev->job_work);
+
+	m2m_ctx->job_flags &= ~TRANS_RUNNING;
+	wake_up(&m2m_ctx->finished);
 }
 
 void v4l2_m2m_job_finish(struct v4l2_m2m_dev *m2m_dev,
 			 struct v4l2_m2m_ctx *m2m_ctx)
 {
 	unsigned long flags;
-	bool schedule_next;
 
 	/*
 	 * This function should not be used for drivers that support
@@ -495,11 +495,8 @@ void v4l2_m2m_job_finish(struct v4l2_m2m_dev *m2m_dev,
 	WARN_ON(m2m_ctx->out_q_ctx.q.subsystem_flags &
 		VB2_V4L2_FL_SUPPORTS_M2M_HOLD_CAPTURE_BUF);
 	spin_lock_irqsave(&m2m_dev->job_spinlock, flags);
-	schedule_next = _v4l2_m2m_job_finish(m2m_dev, m2m_ctx);
+	_v4l2_m2m_job_finish(m2m_dev, m2m_ctx);
 	spin_unlock_irqrestore(&m2m_dev->job_spinlock, flags);
-
-	if (schedule_next)
-		v4l2_m2m_schedule_next_job(m2m_dev, m2m_ctx);
 }
 EXPORT_SYMBOL(v4l2_m2m_job_finish);
 
@@ -508,7 +505,6 @@ void v4l2_m2m_buf_done_and_job_finish(struct v4l2_m2m_dev *m2m_dev,
 				      enum vb2_buffer_state state)
 {
 	struct vb2_v4l2_buffer *src_buf, *dst_buf;
-	bool schedule_next = false;
 	unsigned long flags;
 
 	spin_lock_irqsave(&m2m_dev->job_spinlock, flags);
@@ -532,12 +528,9 @@ void v4l2_m2m_buf_done_and_job_finish(struct v4l2_m2m_dev *m2m_dev,
 	 * before the CAPTURE buffer is done.
 	 */
 	v4l2_m2m_buf_done(src_buf, state);
-	schedule_next = _v4l2_m2m_job_finish(m2m_dev, m2m_ctx);
+	_v4l2_m2m_job_finish(m2m_dev, m2m_ctx);
 unlock:
 	spin_unlock_irqrestore(&m2m_dev->job_spinlock, flags);
-
-	if (schedule_next)
-		v4l2_m2m_schedule_next_job(m2m_dev, m2m_ctx);
 }
 EXPORT_SYMBOL(v4l2_m2m_buf_done_and_job_finish);
 
@@ -1207,6 +1200,10 @@ EXPORT_SYMBOL_GPL(v4l2_m2m_init);
 
 void v4l2_m2m_release(struct v4l2_m2m_dev *m2m_dev)
 {
+	if (!m2m_dev)
+		return;
+
+	disable_work_sync(&m2m_dev->job_work);
 	kfree(m2m_dev);
 }
 EXPORT_SYMBOL_GPL(v4l2_m2m_release);
-- 
2.43.0


