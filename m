From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:35 +0900
Subject: [PATCH v36 14/16] ALSA: virtio: serialize PCM recovery and account
 for returned audio
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-14-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=136980;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=IoMGsJUN2/eR9hN89deJk9r3xgxwn+OWQZ9qir9dWYA=;
 b=NJjJXPFDs4dkGi/ERxMStIU/XNhLwTDeWU/Cct3UY73qY3tqZf4Fuq8xH+n/sZF19dhGvb2RS
 L+Q6HBl136MCj884GxAy8xmC6HM0/LQ7j4h4etYtiNssRBB9yRtJZsK
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shared RX queue can run out of descriptors while one stream is
waiting for its first buffer. Track waiting streams and retry them when
descriptors return. Use request-owned pages, commit samples in
submission order and copy outside the queue and stream locks. Teardown
waits for the copy to finish.

Serialize prepare and trigger admission. Bind control replies to the
stream generation. Open reports pending recovery immediately. Prepare
and hw_params share a bounded wait for late replies. Teardown can wait
for outstanding I/O. Reset and removal quiesce RX work and detach
remaining buffers. A permanently missing reply still requires a rebind.

Keep the NOMMU playback ring alive until the last request is released.
Validate TX completions, preserve pending bytes across PAUSE and retry
notifications blocked by RESET. Playback RESET returns -EBUSY while the
transport owns periods. Use IOCTL1_RESET to finish the ALSA and
indirect pointer updates together.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 sound/virtio/virtio_card.c    |  104 ++-
 sound/virtio/virtio_card.h    |    4 +
 sound/virtio/virtio_ctl_msg.c |  182 ++++-
 sound/virtio/virtio_ctl_msg.h |   13 +
 sound/virtio/virtio_pcm.c     |  125 +++-
 sound/virtio/virtio_pcm.h     |  176 ++++-
 sound/virtio/virtio_pcm_msg.c |  836 +++++++++++++++++++--
 sound/virtio/virtio_pcm_ops.c | 1615 +++++++++++++++++++++++++++++++++++------
 8 files changed, 2723 insertions(+), 332 deletions(-)

diff --git a/sound/virtio/virtio_card.c b/sound/virtio/virtio_card.c
index 899edd20057c8d40799019292e33c8099be1f21d..49bd8f6c3fa6caede544373134256754ddeebfeb 100644
--- a/sound/virtio/virtio_card.c
+++ b/sound/virtio/virtio_card.c
@@ -139,6 +139,7 @@ static int virtsnd_find_vqs(struct virtio_snd *snd)
 		return rc;
 	}
 
+	/* Preserve the initial status and packed trailer across DMA mapping. */
 	virtqueue_set_inbuf_bidirectional(vqs[VIRTIO_SND_VQ_RX]);
 	virtqueue_set_inbuf_bidirectional(vqs[VIRTIO_SND_VQ_TX]);
 	for (i = 0; i < VIRTIO_SND_VQ_MAX; ++i)
@@ -334,6 +335,8 @@ static int virtsnd_probe(struct virtio_device *vdev)
 
 	snd->vdev = vdev;
 	INIT_LIST_HEAD(&snd->ctl_msgs);
+	INIT_WORK(&snd->rx_work, virtsnd_pcm_rx_work);
+	INIT_LIST_HEAD(&snd->capture_refills);
 	INIT_LIST_HEAD(&snd->pcm_list);
 
 	vdev->priv = snd;
@@ -371,30 +374,85 @@ static void virtsnd_reset_vqs(struct virtio_snd *snd)
 	struct virtio_device *vdev = snd->vdev;
 	unsigned int i;
 
+	for (i = 0; snd->substreams && i < snd->nsubstreams; ++i) {
+		struct virtio_pcm_substream *vss = &snd->substreams[i];
+		struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+
+		guard(spinlock_irqsave)(&queue->lock);
+		guard(spinlock)(&vss->lock);
+		vss->reset_epoch++;
+		vss->resetting = true;
+		vss->prepared = false;
+		vss->preparing = false;
+		vss->device_running = false;
+		vss->release_required = false;
+		vss->control_uncertain = false;
+		vss->control_late = 0;
+		vss->control_deadline = 0;
+		vss->playback_period_pending = false;
+		vss->playback_pending_bytes = 0;
+		vss->capture_reset_observing = false;
+		vss->xfer_enabled = false;
+		vss->suspended = true;
+		/* Waiters observe resetting and return instead of timing out. */
+		wake_up_all(&vss->control_wait);
+	}
+	disable_work_sync(&snd->rx_work);
 	virtio_reset_device(vdev);
 
 	/* Deleting a virtqueue does not unmap its outstanding descriptors. */
 	for (i = 0; i < VIRTIO_SND_VQ_MAX; ++i) {
 		struct virtio_snd_queue *queue = &snd->queues[i];
-		unsigned long flags;
+		struct virtqueue *vqueue;
 		void *msg;
 
-		spin_lock_irqsave(&queue->lock, flags);
-		if (queue->vqueue)
-			while ((msg = virtqueue_detach_unused_buf(queue->vqueue)))
-				if (i == VIRTIO_SND_VQ_TX || i == VIRTIO_SND_VQ_RX)
-					virtsnd_pcm_msg_cancel(msg);
-		if (i == VIRTIO_SND_VQ_EVENT)
-			snd->event_vq_enabled = false;
-		/* IRQ callbacks must never see a detached ring as live. */
-		queue->vqueue = NULL;
-		spin_unlock_irqrestore(&queue->lock, flags);
+		/* Wait for the last callback and prevent new queue users. */
+		scoped_guard(spinlock_irqsave, &queue->lock) {
+			vqueue = queue->vqueue;
+			queue->vqueue = NULL;
+			if (i == VIRTIO_SND_VQ_EVENT)
+				snd->event_vq_enabled = false;
+			if (i == VIRTIO_SND_VQ_RX) {
+				while (!list_empty(&snd->capture_refills))
+					list_del_init(snd->capture_refills.next);
+			}
+		}
+		if (!vqueue)
+			continue;
+		while ((msg = virtqueue_detach_unused_buf(vqueue))) {
+			if (i == VIRTIO_SND_VQ_TX || i == VIRTIO_SND_VQ_RX)
+				virtsnd_pcm_msg_cancel(msg);
+			cond_resched();
+		}
 	}
-
 	if (snd->vqs_initialized) {
 		vdev->config->del_vqs(vdev);
 		snd->vqs_initialized = false;
 	}
+	enable_work(&snd->rx_work);
+}
+
+/**
+ * virtsnd_cancel_period_work() - Drain PCM work after control cleanup.
+ * @snd: VirtIO sound device.
+ *
+ * Must follow control message cleanup, which wakes work blocked on a PCM
+ * control request.
+ *
+ * Context: Any context that permits to sleep.
+ */
+static void virtsnd_cancel_period_work(struct virtio_snd *snd)
+{
+	unsigned int i;
+
+	for (i = 0; snd->substreams && i < snd->nsubstreams; ++i) {
+		struct virtio_pcm_substream *vss = &snd->substreams[i];
+
+		cancel_delayed_work_sync(&vss->elapsed_period);
+		guard(spinlock_irqsave)(&vss->lock);
+		vss->stopped = false;
+		vss->xfer_xrun = false;
+	}
 }
 
 /**
@@ -410,18 +468,19 @@ static void virtsnd_remove(struct virtio_device *vdev)
 
 	virtsnd_disable_event_vq(snd);
 
-	if (snd->card)
-		snd_card_free(snd->card);
-
 	virtsnd_ctl_msg_cancel_all(snd);
 
 	virtsnd_reset_vqs(snd);
+	/* Wake PCM workers blocked on control replies before draining them. */
 	virtsnd_ctl_msg_cleanup(snd);
+	virtsnd_cancel_period_work(snd);
+
+	if (snd->card)
+		snd_card_free(snd->card);
 
 	for (i = 0; snd->substreams && i < snd->nsubstreams; ++i) {
 		struct virtio_pcm_substream *vss = &snd->substreams[i];
 
-		cancel_work_sync(&vss->elapsed_period);
 		virtsnd_pcm_msg_free(vss);
 	}
 
@@ -439,16 +498,14 @@ static void virtsnd_remove(struct virtio_device *vdev)
 static int virtsnd_freeze(struct virtio_device *vdev)
 {
 	struct virtio_snd *snd = vdev->priv;
-	unsigned int i;
 
 	virtsnd_disable_event_vq(snd);
 	virtsnd_ctl_msg_cancel_all(snd);
 
 	virtsnd_reset_vqs(snd);
+	/* Wake PCM workers blocked on control replies before draining them. */
 	virtsnd_ctl_msg_cleanup(snd);
-
-	for (i = 0; i < snd->nsubstreams; ++i)
-		cancel_work_sync(&snd->substreams[i].elapsed_period);
+	virtsnd_cancel_period_work(snd);
 
 	kfree(snd->event_msgs);
 	snd->event_msgs = NULL;
@@ -467,6 +524,7 @@ static int virtsnd_restore(struct virtio_device *vdev)
 {
 	struct virtio_snd *snd = vdev->priv;
 	int rc;
+	unsigned int i;
 
 	rc = virtsnd_find_vqs(snd);
 	if (rc) {
@@ -477,6 +535,12 @@ static int virtsnd_restore(struct virtio_device *vdev)
 	virtio_device_ready(vdev);
 	virtsnd_ctl_msg_enable(snd);
 
+	for (i = 0; i < snd->nsubstreams; ++i) {
+		struct virtio_pcm_substream *vss = &snd->substreams[i];
+
+		guard(spinlock_irqsave)(&vss->lock);
+		vss->resetting = false;
+	}
 	virtsnd_enable_event_vq(snd);
 
 	return 0;
diff --git a/sound/virtio/virtio_card.h b/sound/virtio/virtio_card.h
index b88f17e33cd3ae7ae3769c437c326d14c0241140..4be600629ac2c66e6745b2d1dd8a187f627c1d0d 100644
--- a/sound/virtio/virtio_card.h
+++ b/sound/virtio/virtio_card.h
@@ -48,6 +48,8 @@ struct virtio_kctl {
  * @vqs_initialized: Virtqueues allocated by virtio_find_vqs().
  * @card: ALSA sound card.
  * @ctl_msgs: Pending control request list.
+ * @rx_work: Drain completed capture requests outside hard IRQ context.
+ * @capture_refills: Streams awaiting RX refill, protected by the RX queue lock.
  * @ctl_msgs_blocked: Control requests are blocked during teardown or suspend.
  * @event_vq_enabled: Event callbacks may dispatch, protected by the event queue lock.
  * @event_msgs: Device events.
@@ -68,6 +70,8 @@ struct virtio_snd {
 	bool vqs_initialized;
 	struct snd_card *card;
 	struct list_head ctl_msgs;
+	struct work_struct rx_work;
+	struct list_head capture_refills;
 	bool ctl_msgs_blocked;
 	bool event_vq_enabled;
 	struct virtio_snd_event *event_msgs;
diff --git a/sound/virtio/virtio_ctl_msg.c b/sound/virtio/virtio_ctl_msg.c
index 6a1d036ee556cd6d7e7a6bd91b0a70ef3e676cb8..0cb9b12011afe76a3a910b07e3b64fb782ecb233 100644
--- a/sound/virtio/virtio_ctl_msg.c
+++ b/sound/virtio/virtio_ctl_msg.c
@@ -4,6 +4,8 @@
  * Copyright (C) 2021 OpenSynergy GmbH
  */
 #include <linux/dma-mapping.h>
+#include <linux/freezer.h>
+#include <linux/jiffies.h>
 #include <linux/limits.h>
 #include <linux/moduleparam.h>
 #include <linux/overflow.h>
@@ -23,7 +25,12 @@
  * @list: Pending message list entry.
  * @notify: Request completed notification.
  * @ref_count: Reference count used to manage a message lifetime.
+ * @pcm: Optional PCM generation owner, valid until control queue teardown.
+ * @pcm_epoch: Operation generation captured before request allocation.
+ * @submitted: Request was handed to the device.
  * @cancelled: Request canceled during device teardown.
+ * @late: The sender stopped waiting while the device still owned the request;
+ *        completion settles the PCM state. Protected by the control queue lock.
  */
 struct virtio_snd_msg {
 	struct scatterlist sg_request;
@@ -37,8 +44,51 @@ struct virtio_snd_msg {
 	struct completion notify;
 	refcount_t ref_count;
 	bool cancelled;
+	bool submitted;
+	bool late;
+	struct virtio_pcm_substream *pcm;
+	u64 pcm_epoch;
 };
 
+/* Bind an operation's original generation before publishing the request. */
+void virtsnd_ctl_msg_bind_pcm(struct virtio_snd_msg *msg,
+			     struct virtio_pcm_substream *vss, u64 epoch)
+{
+	msg->pcm = vss;
+	msg->pcm_epoch = epoch;
+}
+
+u64 virtsnd_ctl_msg_pcm_epoch(struct virtio_snd_msg *msg)
+{
+	return msg->pcm_epoch;
+}
+
+static int virtsnd_ctl_msg_enqueue(struct virtio_snd *snd,
+				   struct virtio_snd_msg *msg,
+				   struct scatterlist **sgs,
+				   unsigned int nouts, unsigned int nins)
+{
+	struct virtqueue *vq = virtsnd_control_queue(snd)->vqueue;
+
+	if (!msg->pcm)
+		return virtqueue_add_sgs(vq, sgs, nouts, nins, msg, GFP_ATOMIC);
+
+	/* Control queue -> PCM lock serializes enqueue against device reset. */
+	guard(spinlock)(&msg->pcm->lock);
+	if (msg->pcm->resetting || msg->pcm->reset_epoch != msg->pcm_epoch)
+		return -ECANCELED;
+	return virtqueue_add_sgs(vq, sgs, nouts, nins, msg, GFP_ATOMIC);
+}
+
+/* Caller retains a reference across the synchronous send. */
+bool virtsnd_ctl_msg_uncertain(struct virtio_snd_msg *msg, int rc)
+{
+	return msg->submitted &&
+	       (rc == -ETIMEDOUT || rc == -ERESTARTSYS ||
+		READ_ONCE(msg->cancelled));
+}
+
+
 /**
  * virtsnd_ctl_msg_ref() - Increment reference counter for the message.
  * @msg: Control message.
@@ -249,6 +299,59 @@ struct virtio_snd_msg *virtsnd_ctl_msg_alloc(size_t request_size,
 	return msg;
 }
 
+/**
+ * virtsnd_ctl_msg_status() - Convert a completed response to an errno value.
+ * @msg: Completed control message.
+ *
+ * Context: Any context.
+ * Return: 0 on success, -errno on failure.
+ */
+static int virtsnd_ctl_msg_status(struct virtio_snd_msg *msg)
+{
+	struct virtio_snd_hdr *response = virtsnd_ctl_msg_response(msg);
+
+	if (READ_ONCE(msg->cancelled))
+		return -ENODEV;
+
+	switch (le32_to_cpu(response->code)) {
+	case VIRTIO_SND_S_OK:
+		return 0;
+	case VIRTIO_SND_S_NOT_SUPP:
+		return -EOPNOTSUPP;
+	case VIRTIO_SND_S_IO_ERR:
+		return -EIO;
+	default:
+		return -EINVAL;
+	}
+}
+
+/* Keep PCM commands serialized while allowing a syscall to reach the freezer. */
+static long virtsnd_ctl_msg_wait_pcm(struct completion *done,
+				     unsigned long timeout)
+{
+	u64 deadline = get_jiffies_64() + timeout;
+	unsigned long remaining = timeout;
+	long rc;
+	u64 now;
+
+	if (!IS_ENABLED(CONFIG_FREEZER))
+		return wait_for_completion_killable_timeout(done, timeout);
+
+	do {
+		rc = wait_for_completion_killable_timeout(done,
+					 min_t(unsigned long, remaining, HZ));
+		if (rc)
+			return rc;
+		if (freezing(current))
+			return -ERESTARTSYS;
+		now = get_jiffies_64();
+		remaining = time_before64(now, deadline) ?
+				(unsigned long)(deadline - now) : 0;
+	} while (remaining);
+
+	return 0;
+}
+
 /**
  * virtsnd_ctl_msg_send() - Send a control message.
  * @snd: VirtIO sound device.
@@ -293,9 +396,9 @@ int virtsnd_ctl_msg_send(struct virtio_snd *snd, struct virtio_snd_msg *msg,
 	if (snd->ctl_msgs_blocked)
 		rc = -ENODEV;
 	else
-		rc = virtqueue_add_sgs(queue->vqueue, psgs, nouts, nins, msg,
-				       GFP_ATOMIC);
+		rc = virtsnd_ctl_msg_enqueue(snd, msg, psgs, nouts, nins);
 	if (!rc) {
+		msg->submitted = true;
 		notify = virtqueue_kick_prepare(queue->vqueue);
 
 		list_add_tail(&msg->list, &snd->ctl_msgs);
@@ -314,31 +417,29 @@ int virtsnd_ctl_msg_send(struct virtio_snd *snd, struct virtio_snd_msg *msg,
 		 */
 		virtsnd_ctl_msg_unref(msg);
 	} else if (!nowait) {
-		rc = wait_for_completion_interruptible_timeout(&msg->notify, js);
+		/*
+		 * PCM commands wait through ordinary signals. A freezer request
+		 * unwinds the syscall so device suspend can cancel the message.
+		 */
+		switch (le32_to_cpu(request->code)) {
+		case VIRTIO_SND_R_PCM_SET_PARAMS:
+		case VIRTIO_SND_R_PCM_PREPARE:
+		case VIRTIO_SND_R_PCM_START:
+		case VIRTIO_SND_R_PCM_STOP:
+		case VIRTIO_SND_R_PCM_RELEASE:
+			rc = virtsnd_ctl_msg_wait_pcm(&msg->notify, js);
+			break;
+		default:
+			rc = wait_for_completion_interruptible_timeout(&msg->notify, js);
+			break;
+		}
 		if (!rc) {
 			dev_err(&vdev->dev,
 				"control message (0x%08x) timeout\n",
 				le32_to_cpu(request->code));
 			rc = -ETIMEDOUT;
 		} else if (rc > 0) {
-			if (READ_ONCE(msg->cancelled)) {
-				rc = -ENODEV;
-			} else {
-				switch (le32_to_cpu(response->code)) {
-				case VIRTIO_SND_S_OK:
-					rc = 0;
-					break;
-				case VIRTIO_SND_S_NOT_SUPP:
-					rc = -EOPNOTSUPP;
-					break;
-				case VIRTIO_SND_S_IO_ERR:
-					rc = -EIO;
-					break;
-				default:
-					rc = -EINVAL;
-					break;
-				}
-			}
+			rc = virtsnd_ctl_msg_status(msg);
 		}
 	}
 
@@ -358,11 +459,50 @@ int virtsnd_ctl_msg_send(struct virtio_snd *snd, struct virtio_snd_msg *msg,
 void virtsnd_ctl_msg_complete(struct virtio_snd_msg *msg)
 {
 	list_del(&msg->list);
+	if (msg->late) {
+		struct virtio_snd_hdr *request = virtsnd_ctl_msg_request(msg);
+
+		msg->late = false;
+		virtsnd_pcm_ctl_settle_locked(msg->pcm, msg->pcm_epoch,
+					      le32_to_cpu(request->code),
+					      virtsnd_ctl_msg_status(msg));
+	}
 	complete(&msg->notify);
 
 	virtsnd_ctl_msg_unref(msg);
 }
 
+/**
+ * virtsnd_ctl_msg_defer() - Track a PCM request after its wait ends early.
+ * @snd: VirtIO sound device.
+ * @msg: PCM control message whose wait timed out or met a freezer request.
+ *
+ * The device still owns a request after its sender stops waiting. The control
+ * queue lock orders this decision against completion: either the reply has
+ * already arrived and its status is returned, or the eventual completion
+ * settles the PCM state. Until then, the substream does not send another
+ * PCM control request.
+ *
+ * Context: Any context. The caller holds a message reference.
+ * Return: The reply status if it already completed, -ENODEV if the request
+ *         was canceled, -ECANCELED if the PCM generation was reset, or
+ *         -ETIMEDOUT if the reply is still pending.
+ */
+int virtsnd_ctl_msg_defer(struct virtio_snd *snd, struct virtio_snd_msg *msg)
+{
+	struct virtio_snd_queue *queue = virtsnd_control_queue(snd);
+
+	guard(spinlock_irqsave)(&queue->lock);
+	if (completion_done(&msg->notify) || READ_ONCE(msg->cancelled))
+		return virtsnd_ctl_msg_status(msg);
+	if (!msg->pcm)
+		return -ETIMEDOUT;
+	if (!virtsnd_pcm_ctl_defer_locked(msg->pcm, msg->pcm_epoch))
+		return -ECANCELED;
+	msg->late = true;
+	return -ETIMEDOUT;
+}
+
 /**
  * virtsnd_ctl_msg_cancel_all() - Cancel all pending control messages.
  * @snd: VirtIO sound device.
diff --git a/sound/virtio/virtio_ctl_msg.h b/sound/virtio/virtio_ctl_msg.h
index f867b9b9233d45d7cd4dfa318fb2227e3678eae1..712fce0c4b4781e9fd0feda6c685982b6d78575c 100644
--- a/sound/virtio/virtio_ctl_msg.h
+++ b/sound/virtio/virtio_ctl_msg.h
@@ -11,6 +11,13 @@
 
 struct virtio_snd;
 struct virtio_snd_msg;
+struct virtio_pcm_substream;
+
+void virtsnd_ctl_msg_bind_pcm(struct virtio_snd_msg *msg,
+			     struct virtio_pcm_substream *vss, u64 epoch);
+u64 virtsnd_ctl_msg_pcm_epoch(struct virtio_snd_msg *msg);
+
+bool virtsnd_ctl_msg_uncertain(struct virtio_snd_msg *msg, int rc);
 
 void virtsnd_ctl_msg_ref(struct virtio_snd_msg *msg);
 
@@ -47,6 +54,10 @@ int virtsnd_ctl_msg_send(struct virtio_snd *snd, struct virtio_snd_msg *msg,
  * The msg_timeout_ms module parameter defines the message completion timeout.
  * If the message is not completed within this time, the function will return an
  * error.
+ * PCM state-changing requests wait through ordinary signals within this
+ * timeout. A freezer request can end the wait early; late-reply tracking
+ * keeps the request serialized. Other requests remain interruptible. Device
+ * reset cancels and wakes either kind of waiter.
  *
  * Context: Any context that permits to sleep.
  * Return: 0 on success, -errno on failure.
@@ -74,6 +85,8 @@ static inline int virtsnd_ctl_msg_send_async(struct virtio_snd *snd,
 	return virtsnd_ctl_msg_send(snd, msg, true);
 }
 
+int virtsnd_ctl_msg_defer(struct virtio_snd *snd, struct virtio_snd_msg *msg);
+
 void virtsnd_ctl_msg_cancel_all(struct virtio_snd *snd);
 
 void virtsnd_ctl_msg_cleanup(struct virtio_snd *snd);
diff --git a/sound/virtio/virtio_pcm.c b/sound/virtio/virtio_pcm.c
index ec2a0a883b2b7d1ed913d3ef9c486f33e5a6b098..54dc73727e675d12d5a60e8ed9cafae2c6942d9c 100644
--- a/sound/virtio/virtio_pcm.c
+++ b/sound/virtio/virtio_pcm.c
@@ -309,9 +309,116 @@ int virtsnd_pcm_validate(struct virtio_device *vdev)
 static void virtsnd_pcm_period_elapsed(struct work_struct *work)
 {
 	struct virtio_pcm_substream *vss =
-		container_of(work, struct virtio_pcm_substream, elapsed_period);
+		container_of(to_delayed_work(work), struct virtio_pcm_substream,
+			     elapsed_period);
+	struct snd_pcm_substream *substream = vss->substream;
+	struct snd_pcm_runtime *runtime;
+	size_t period_bytes;
+	u64 period_floor;
+	u64 snapshot;
+	bool paused_xrun = false;
+	bool notify = false;
+	bool free_running = false;
+	bool partial = false;
+	bool requeue = false;
+
+	/* Serialize the pointer snapshot with ALSA's pointer and ACK callbacks. */
+	guard(pcm_stream_lock_irqsave)(substream);
+	runtime = substream->runtime;
+	if (!runtime)
+		return;
+	if (snd_pcm_buffer_access_blocked(runtime)) {
+		/* RESET can finish without another completion to wake us. */
+		schedule_delayed_work(&vss->elapsed_period, 1);
+		return;
+	}
+	if (!snd_pcm_running(substream) &&
+	    runtime->state != SNDRV_PCM_STATE_DRAINING) {
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			paused_xrun = runtime &&
+				      runtime->state == SNDRV_PCM_STATE_PAUSED &&
+				      vss->xfer_xrun;
+			if (paused_xrun)
+				virtsnd_pcm_defer_paused_xrun(vss);
+		}
+		return;
+	}
+
+	if (vss->direction != SNDRV_PCM_STREAM_CAPTURE) {
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (!vss->xfer_xrun && !vss->playback_period_pending &&
+			    !vss->playback_pending_bytes)
+				return;
+			vss->playback_period_pending = false;
+			vss->playback_notifying = true;
+		}
+		snd_pcm_period_elapsed_under_stream_lock(substream);
+		scoped_guard(spinlock_irqsave, &vss->lock)
+			vss->playback_notifying = false;
+		return;
+	}
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		runtime = substream->runtime;
+		if (!runtime || !vss->runtime_active ||
+		    (!vss->xfer_enabled && !vss->xfer_xrun &&
+		     runtime->state != SNDRV_PCM_STATE_DRAINING))
+			return;
+
+		free_running = vss->capture_free_running;
+		period_bytes = snd_pcm_lib_period_bytes(substream);
+		if (vss->xfer_xrun) {
+			notify = true;
+		} else if (!period_bytes || period_bytes >= vss->buffer_bytes ||
+			   !virtsnd_pcm_capture_counters_valid(vss) ||
+			   vss->capture_notified_periods >
+				div64_ul(vss->capture_copied_total, period_bytes)) {
+			vss->xfer_xrun = true;
+			notify = true;
+		} else {
+			period_floor = div64_ul(vss->capture_copied_total, period_bytes);
+			if (period_floor > vss->capture_notified_periods) {
+				/* Reserve crossed boundaries before the callback. */
+				vss->capture_notified_periods = period_floor;
+				notify = true;
+			} else if (vss->capture_copied_total >
+				   vss->capture_pointer_seen_total) {
+				notify = true;
+				partial = true;
+			}
+		}
 
-	snd_pcm_period_elapsed(vss->substream);
+		if (notify) {
+			snapshot = vss->capture_copied_total;
+			vss->capture_callback_snapshot = snapshot;
+			vss->capture_callback_snapshot_active = true;
+		}
+	}
+
+	if (notify) {
+		/* Capture DRAINING needs pointer updates even at a period boundary. */
+		if (partial || runtime->state == SNDRV_PCM_STATE_DRAINING)
+			snd_pcm_progress_under_stream_lock(substream);
+		else
+			snd_pcm_period_elapsed_under_stream_lock(substream);
+
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			vss->capture_callback_snapshot_active = false;
+			vss->capture_callback_snapshot = 0;
+			if (vss->runtime_active && !vss->xfer_xrun &&
+			    (vss->xfer_enabled || runtime->state == SNDRV_PCM_STATE_DRAINING)) {
+				period_bytes = snd_pcm_lib_period_bytes(substream);
+				if (period_bytes &&
+				    vss->capture_copied_total > vss->capture_pointer_seen_total)
+					requeue = true;
+			}
+		}
+
+		if (requeue)
+			virtsnd_pcm_schedule_period_elapsed(vss);
+	}
+	if (free_running && snd_pcm_running(substream))
+		virtsnd_pcm_capture_refill(vss);
 }
 
 /**
@@ -350,9 +457,13 @@ int virtsnd_pcm_parse_cfg(struct virtio_snd *snd)
 
 		vss->snd = snd;
 		vss->sid = i;
-		INIT_WORK(&vss->elapsed_period, virtsnd_pcm_period_elapsed);
+		INIT_DELAYED_WORK(&vss->elapsed_period, virtsnd_pcm_period_elapsed);
+		disable_delayed_work(&vss->elapsed_period);
 		init_waitqueue_head(&vss->msg_empty);
+		init_waitqueue_head(&vss->control_wait);
 		spin_lock_init(&vss->lock);
+		INIT_LIST_HEAD(&vss->capture_refill_entry);
+		mutex_init(&vss->lifecycle_lock);
 	}
 
 	info = kzalloc_objs(*info, snd->nsubstreams);
@@ -486,7 +597,7 @@ int virtsnd_pcm_build_devs(struct virtio_snd *snd)
 			snd_pcm_set_ops(vpcm->pcm, i, &virtsnd_pcm_ops[i]);
 		}
 
-		snd_pcm_set_managed_buffer_all(vpcm->pcm,
+		snd_pcm_lib_preallocate_pages_for_all(vpcm->pcm,
 					       SNDRV_DMA_TYPE_VMALLOC, NULL,
 					       0, 0);
 	}
@@ -517,8 +628,12 @@ void virtsnd_pcm_event(struct virtio_snd *snd, struct virtio_snd_event *event)
 		break;
 	case VIRTIO_SND_EVT_PCM_XRUN:
 		scoped_guard(spinlock, &vss->lock) {
-			if (vss->xfer_enabled)
+			if (vss->xfer_enabled ||
+			    (vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
+			     vss->prepared && !vss->stopped)) {
 				vss->xfer_xrun = true;
+				virtsnd_pcm_schedule_period_elapsed(vss);
+			}
 		}
 		break;
 	}
diff --git a/sound/virtio/virtio_pcm.h b/sound/virtio/virtio_pcm.h
index efb3c8da7454eb085e1da3d4bc3d399e8679cb09..3fb49c23b8e61bc8aacbbe307b057b072ae1ec90 100644
--- a/sound/virtio/virtio_pcm.h
+++ b/sound/virtio/virtio_pcm.h
@@ -7,13 +7,17 @@
 #define VIRTIO_SND_PCM_H
 
 #include <linux/atomic.h>
+#include <linux/mutex.h>
+#include <linux/math64.h>
 #include <linux/virtio_config.h>
+#include <linux/workqueue.h>
 #include <sound/pcm.h>
 #include <sound/pcm-indirect.h>
 
 struct virtio_pcm;
 struct virtio_pcm_msg;
 struct page;
+struct task_struct;
 
 /**
  * struct virtio_pcm_substream - VirtIO PCM substream.
@@ -26,24 +30,68 @@ struct page;
  * @pcm_indirect: Kernel indirect pcm structure.
  * @hw: Kernel ALSA substream hardware descriptor.
  * @elapsed_period: Kernel work to handle the elapsed period state.
+ * @lifecycle_lock: Serializes prepare with synchronous release, outside trigger.
+ * @period_work_quiesced: Teardown owns a work disable, protected by @lifecycle_lock.
+ * @resetting: Device queues are unavailable until restore completes.
+ * @reset_epoch: Invalidates control replies from before device reset.
  * @lock: Spinlock that protects fields shared by interrupt handlers and
  *        substream operators, including @stopped.
  * @buffer_bytes: Current buffer size in bytes.
- * @hw_ptr: Substream hardware pointer value in bytes [0 ... buffer_bytes).
+ * @hw_ptr: Capture hardware pointer in bytes [0 ... buffer_bytes).
+ * @playback_notifying: The period worker is sampling the TX pointer.
+ * @playback_period_pending: A TX completion still needs a period notification.
+ * @playback_pending_bytes: Completed playback bytes not yet reported to ALSA.
+ * @playback_latency_bytes: Device delay cached independently of the ALSA runtime.
+ * @capture_ready: Managed-mode bytes copied but not yet acknowledged by ALSA;
+ *                 always zero in free-running mode.
+ * @capture_boundary: ALSA boundary captured for this prepared epoch.
+ * @capture_copied_total: Monotonic bytes copied into the capture ring.
+ * @capture_acked_total: Monotonic bytes acknowledged by the capture client.
+ * @capture_pointer_seen_total: Last capture position sampled by ALSA.
+ * @capture_submit_sequence: Next sequence assigned to a capture RX request.
+ * @capture_commit_sequence: Next capture request sequence allowed to append.
+ * @capture_refill_entry: Pending refill entry on the shared RX queue.
+ * @capture_quiet_sequence: Requests below this sequence were queued before a
+ *                          STOP or PAUSE and may complete without audio.
+ * @capture_notified_periods: Highest full-period boundary reserved for notify.
+ * @capture_callback_snapshot: Capture position fixed for the period callback.
+ * @capture_callback_snapshot_active: The callback must use its fixed position.
+ * @runtime_active: ALSA capture runtime buffer may be accessed by completions.
+ * @capture_stopping: A STOP or PAUSE is draining requests already in flight.
+ * @capture_started: Non-empty data arrived from the current START generation.
+ * @capture_empty: Consecutive empty startup completions.
+ * @capture_free_running: Cached staged-capture policy, protected by @lock.
  * @xfer_enabled: Data transfer state (0 - off, 1 - on).
  * @xfer_xrun: Data underflow/overflow state (0 - no xrun, 1 - xrun).
  * @stopped: True if the substream is stopped and must be released on the device
  *           side; protected by @lock.
  * @prepared: Device PREPARE succeeded; protected by @lock.
  * @preparing: ACK gate during driver prepare and teardown; protected by @lock.
+ * @device_running: Native START succeeded without a subsequent successful STOP.
+ * @release_required: Successful PREPARE still needs a successful RELEASE.
+ * @control_uncertain: A native control result is not yet known; no further
+ *                     PCM control request is sent until it is.
+ * @control_late: Timed-out control requests still owned by the device.
+ *                Their replies settle the device state.
+ * @control_deadline: End of the shared late-reply wait window; protected by
+ *                    @lock.
+ * @capture_copying: RX worker is writing the unpublished part of the ALSA ring.
+ * @capture_reset_observing: Reclaim staged samples during RESET pointer capture.
+ * @indirect_reset_owner: Task observing the playback pointer during RESET.
+ *                        Protected by the PCM stream lock; RESET may briefly
+ *                        release that lock during linked XRUN handling.
+ * @playback_pointer_active: Internal playback ACK context; protected by the
+ *                           PCM stream lock.
  * @suspended: True if the substream is suspended and must be reconfigured on
  *             the device side at resume.
  * @msgs: Allocated I/O messages.
  * @nmsgs: Number of allocated I/O messages.
  * @msg_count: Number of pending I/O messages in the virtqueue.
  * @dma_pages: Pages backing DMA messages, retained until messages are freed.
+ * @retired_buffer: Detached NOMMU playback ring awaiting final TX completion.
  * @ndma_pages: Number of retained pages.
  * @msg_empty: Notify when msg_count is zero.
+ * @control_wait: Notify when native control state becomes known.
  */
 struct virtio_pcm_substream {
 	struct virtio_snd *snd;
@@ -54,26 +102,129 @@ struct virtio_pcm_substream {
 	struct snd_pcm_substream *substream;
 	struct snd_pcm_indirect pcm_indirect;
 	struct snd_pcm_hardware hw;
-	struct work_struct elapsed_period;
+	struct delayed_work elapsed_period;
 	spinlock_t lock;
+	struct mutex lifecycle_lock;
+	bool period_work_quiesced;
+	u64 reset_epoch;
+	bool resetting;
 	size_t buffer_bytes;
 	size_t hw_ptr;
+	size_t playback_pending_bytes;
+	bool playback_period_pending;
+	bool playback_notifying;
+	u32 playback_latency_bytes;
+	size_t capture_ready;
+	snd_pcm_uframes_t capture_boundary;
+	u64 capture_copied_total;
+	u64 capture_acked_total;
+	u64 capture_pointer_seen_total;
+	u64 capture_submit_sequence;
+	u64 capture_commit_sequence;
+	struct list_head capture_refill_entry;
+	u64 capture_quiet_sequence;
+	u64 capture_notified_periods;
+	u64 capture_callback_snapshot;
+	bool capture_callback_snapshot_active;
+	bool runtime_active;
+	bool capture_stopping;
+	bool capture_started;
+	bool capture_free_running;
+	unsigned int capture_empty;
 	bool xfer_enabled;
 	bool xfer_xrun;
 	bool stopped;
 	bool prepared;
 	bool preparing;
-	/* Successful PREPARE still needs RELEASE; protected by lock. */
+	/* Native control state, protected by lock. */
+	bool device_running;
 	bool release_required;
+	bool control_uncertain;
+	unsigned int control_late;
+	u64 control_deadline;
+	bool capture_copying;
+	bool capture_reset_observing;
+	struct task_struct *indirect_reset_owner;
+	bool playback_pointer_active;
 	bool suspended;
 	struct virtio_pcm_msg **msgs;
 	unsigned int nmsgs;
 	unsigned int msg_count;
 	struct page **dma_pages;
 	unsigned int ndma_pages;
+#ifndef CONFIG_MMU
+	struct snd_dma_buffer *retired_buffer;
+#endif
 	wait_queue_head_t msg_empty;
+	wait_queue_head_t control_wait;
 };
 
+/* Caller holds the PCM stream lock and vss->lock. */
+static inline void
+virtsnd_pcm_defer_paused_xrun(struct virtio_pcm_substream *vss)
+{
+	struct snd_pcm_runtime *runtime = vss->substream->runtime;
+
+	lockdep_assert_held(&vss->lock);
+	if (!runtime || runtime->state != SNDRV_PCM_STATE_PAUSED)
+		return;
+
+	/* Publish the XRUN after resume, when ALSA can stop the whole group. */
+	vss->xfer_enabled = false;
+	snd_pcm_request_sync_stop(vss->substream);
+}
+
+/* Coalesce normal notifications and retries on the same work item. */
+static inline bool
+virtsnd_pcm_schedule_period_elapsed(struct virtio_pcm_substream *vss)
+{
+	return schedule_delayed_work(&vss->elapsed_period, 0);
+}
+
+/* Caller holds the PCM stream lock so RESET cannot rebase these cursors. */
+static inline bool
+virtsnd_pcm_playback_progress_pending(struct virtio_pcm_substream *vss)
+{
+	guard(spinlock_irqsave)(&vss->lock);
+	return vss->xfer_xrun || vss->playback_period_pending ||
+	       vss->playback_pending_bytes;
+}
+
+/*
+ * ALSA may observe a subperiod tail before its period callback. Keep actual
+ * unread occupancy separate from pointer observations and notification state;
+ * free-running streams account occupancy from monotonic totals instead.
+ */
+static inline size_t virtsnd_pcm_ring_offset(u64 total, size_t size)
+{
+	u64 remainder;
+
+	div64_u64_rem(total, size, &remainder);
+	return remainder;
+}
+
+static inline bool
+virtsnd_pcm_capture_counters_valid(const struct virtio_pcm_substream *vss)
+{
+	u64 outstanding;
+
+	if (!vss->buffer_bytes ||
+	    vss->capture_copied_total < vss->capture_acked_total ||
+	    vss->capture_pointer_seen_total > vss->capture_copied_total ||
+	    vss->hw_ptr != virtsnd_pcm_ring_offset(vss->capture_copied_total, vss->buffer_bytes) ||
+	    (vss->capture_callback_snapshot_active &&
+	     (vss->capture_callback_snapshot < vss->capture_pointer_seen_total ||
+	      vss->capture_callback_snapshot > vss->capture_copied_total)))
+		return false;
+
+	if (vss->capture_free_running)
+		return !vss->capture_ready;
+
+	outstanding = vss->capture_copied_total - vss->capture_acked_total;
+	return outstanding == (u64)vss->capture_ready &&
+	       vss->capture_ready <= vss->buffer_bytes;
+}
+
 /**
  * struct virtio_pcm_stream - VirtIO PCM stream.
  * @substreams: VirtIO substreams belonging to the stream.
@@ -104,6 +255,8 @@ struct virtio_pcm {
 
 extern const struct snd_pcm_ops virtsnd_pcm_ops[];
 
+extern bool virtsnd_capture_packed_status;
+
 int virtsnd_pcm_validate(struct virtio_device *vdev);
 
 int virtsnd_pcm_parse_cfg(struct virtio_snd *snd);
@@ -114,6 +267,8 @@ void virtsnd_pcm_event(struct virtio_snd *snd, struct virtio_snd_event *event);
 
 void virtsnd_pcm_tx_notify_cb(struct virtqueue *vqueue);
 
+void virtsnd_pcm_rx_work(struct work_struct *work);
+
 void virtsnd_pcm_rx_notify_cb(struct virtqueue *vqueue);
 
 struct virtio_pcm *virtsnd_pcm_find(struct virtio_snd *snd, u32 nid);
@@ -122,11 +277,24 @@ struct virtio_pcm *virtsnd_pcm_find_or_create(struct virtio_snd *snd, u32 nid);
 
 struct virtio_snd_msg *
 virtsnd_pcm_ctl_msg_alloc(struct virtio_pcm_substream *vss,
-			  unsigned int command, gfp_t gfp);
+			  unsigned int command, gfp_t gfp, u64 epoch);
+
+bool virtsnd_pcm_ctl_defer_locked(struct virtio_pcm_substream *vss, u64 epoch);
+
+void virtsnd_pcm_ctl_settle_locked(struct virtio_pcm_substream *vss, u64 epoch,
+				   u32 command, int status);
 
 int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
 			  unsigned int periods, unsigned int period_bytes);
 
+int virtsnd_pcm_capture_send(struct virtio_pcm_substream *vss);
+void virtsnd_pcm_capture_refill(struct virtio_pcm_substream *vss);
+
+void virtsnd_pcm_capture_discard_completed(struct virtio_pcm_substream *vss);
+
+int virtsnd_pcm_capture_refresh_mode_locked(struct virtio_pcm_substream *vss,
+					    bool *free_running);
+
 void virtsnd_pcm_msg_free(struct virtio_pcm_substream *vss);
 
 void virtsnd_pcm_msg_reset(struct virtio_pcm_substream *vss);
diff --git a/sound/virtio/virtio_pcm_msg.c b/sound/virtio/virtio_pcm_msg.c
index a3d9ee9e0230acb450c2faa6e5a57e340e0091ed..08df9707af9ea430574006144f10f6d7069f19ff 100644
--- a/sound/virtio/virtio_pcm_msg.c
+++ b/sound/virtio/virtio_pcm_msg.c
@@ -3,6 +3,8 @@
  * virtio-snd: Virtio sound device
  * Copyright (C) 2021 OpenSynergy GmbH
  */
+#include <linux/compiler.h>
+#include <linux/gcd.h>
 #include <linux/limits.h>
 #include <linux/mm.h>
 #include <linux/overflow.h>
@@ -17,13 +19,29 @@
  * @xfer: Request header payload.
  * @status: Response header payload.
  * @length: Data length in bytes.
+ * @capture_pages: Direct-map-backed pages owned by a capture request.
+ * @capture_npages: Number of allocated capture pages.
+ * @capture_sequence: Submission order for capture stream data.
+ * @capture_audio_bytes: Validated audio bytes returned by the device.
+ * @capture_latency_bytes: Latency returned with the capture completion.
+ * @capture_complete: Completion waits for preceding request sequences.
+ * @capture_valid: Response length and status passed protocol validation.
+ * @capture_discard: RESET observed this completed payload before its commit.
  * @sgs: Payload scatter-gather table.
  */
 struct virtio_pcm_msg {
 	struct virtio_pcm_substream *substream;
-	struct virtio_snd_pcm_xfer xfer;
-	struct virtio_snd_pcm_status status;
+	struct virtio_snd_pcm_xfer *xfer;
+	struct virtio_snd_pcm_status *status;
 	size_t length;
+	struct page **capture_pages;
+	unsigned int capture_npages;
+	u64 capture_sequence;
+	size_t capture_audio_bytes;
+	u32 capture_latency_bytes;
+	bool capture_complete;
+	bool capture_valid;
+	bool capture_discard;
 	struct scatterlist sgs[];
 };
 
@@ -193,6 +211,39 @@ static void virtsnd_pcm_sg_from(struct scatterlist *sgs, int nsgs, u8 *data,
 	sg_mark_end(&sgs[idx]);
 }
 
+/* Capture DMA pages have no vmalloc alias, including on noncoherent hosts. */
+static void virtsnd_pcm_capture_copy(const struct virtio_pcm_msg *msg,
+				     void *dst, size_t offset, size_t bytes)
+{
+	u8 *output = dst;
+
+	while (bytes) {
+		size_t index = offset / PAGE_SIZE;
+		size_t in_page = offset_in_page(offset);
+		size_t chunk = min(bytes, PAGE_SIZE - in_page);
+
+		memcpy(output, (u8 *)page_address(msg->capture_pages[index]) +
+		       in_page,
+		       chunk);
+		output += chunk;
+		offset += chunk;
+		bytes -= chunk;
+	}
+}
+
+static void virtsnd_pcm_capture_clear(const struct virtio_pcm_msg *msg,
+				      size_t bytes)
+{
+	unsigned int i;
+
+	for (i = 0; i < msg->capture_npages; i++) {
+		size_t chunk = min_t(size_t, bytes, PAGE_SIZE);
+
+		memset(page_address(msg->capture_pages[i]), 0, chunk);
+		bytes -= chunk;
+	}
+}
+
 /**
  * virtsnd_pcm_msg_alloc() - Allocate I/O messages.
  * @vss: VirtIO PCM substream.
@@ -211,16 +262,20 @@ int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
 	struct snd_pcm_runtime *runtime;
 	size_t buffer_bytes;
 	unsigned int i;
+	bool request_owned;
 	int rc;
 
 	if (vss->msgs || vss->nmsgs || vss->dma_pages || vss->ndma_pages)
 		return -EBUSY;
 	if (!periods || !period_bytes)
 		return -EINVAL;
+	request_owned = vss->direction == SNDRV_PCM_STREAM_CAPTURE;
 
 	if (check_mul_overflow((size_t)periods, (size_t)period_bytes,
 			       &buffer_bytes))
 		return -EOVERFLOW;
+	if (request_owned && periods < 2)
+		return -EINVAL;
 
 	if (!vss->substream || !vss->substream->runtime)
 		return -EINVAL;
@@ -229,9 +284,12 @@ int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
 		return -EINVAL;
 
 #ifdef CONFIG_MMU
-	rc = virtsnd_pcm_dma_pages_get(vss, runtime->dma_area, buffer_bytes);
-	if (rc)
-		return rc;
+	if (!request_owned) {
+		rc = virtsnd_pcm_dma_pages_get(vss, runtime->dma_area,
+					       buffer_bytes);
+		if (rc)
+			return rc;
+	}
 #endif
 
 	vss->msgs = kzalloc_objs(*vss->msgs, periods);
@@ -243,15 +301,23 @@ int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
 	vss->nmsgs = periods;
 
 	for (i = 0; i < periods; ++i) {
-		int sg_num;
 		struct virtio_pcm_msg *msg;
-		u8 *data;
+		u8 *data = NULL;
+		unsigned int page_count = 0;
+		unsigned int j;
+		int sg_num;
 
-		data = runtime->dma_area + (size_t)period_bytes * i;
-		sg_num = virtsnd_pcm_sg_num(data, period_bytes);
-		if (sg_num < 0) {
-			rc = sg_num;
-			goto err_free_msgs;
+		if (request_owned) {
+			page_count = period_bytes / PAGE_SIZE +
+				     !!(period_bytes % PAGE_SIZE);
+			sg_num = page_count;
+		} else {
+			data = runtime->dma_area + (size_t)period_bytes * i;
+			sg_num = virtsnd_pcm_sg_num(data, period_bytes);
+			if (sg_num < 0) {
+				rc = sg_num;
+				goto err_free_msgs;
+			}
 		}
 
 		msg = kzalloc_flex(*msg, sgs, sg_num + 2);
@@ -263,12 +329,43 @@ int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
 		sg_init_table(msg->sgs, sg_num + 2);
 		msg->substream = vss;
 		vss->msgs[i] = msg;
-		sg_init_one(&msg->sgs[PCM_MSG_SG_XFER], &msg->xfer,
-			    sizeof(msg->xfer));
-		sg_init_one(&msg->sgs[PCM_MSG_SG_STATUS], &msg->status,
-			    sizeof(msg->status));
-		virtsnd_pcm_sg_from(&msg->sgs[PCM_MSG_SG_DATA], sg_num, data,
-				    period_bytes);
+		if (request_owned) {
+			msg->capture_pages = kvcalloc(page_count,
+						       sizeof(*msg->capture_pages),
+						       GFP_KERNEL);
+			if (!msg->capture_pages) {
+				rc = -ENOMEM;
+				goto err_free_msgs;
+			}
+			for (j = 0; j < page_count; j++) {
+				unsigned int bytes = min_t(unsigned int, PAGE_SIZE,
+							  period_bytes - j * PAGE_SIZE);
+
+				msg->capture_pages[j] = alloc_page(GFP_KERNEL | __GFP_ZERO);
+				if (!msg->capture_pages[j]) {
+					rc = -ENOMEM;
+					goto err_free_msgs;
+				}
+				msg->capture_npages++;
+				sg_set_page(&msg->sgs[PCM_MSG_SG_DATA + j],
+					    msg->capture_pages[j], bytes, 0);
+			}
+			sg_mark_end(&msg->sgs[PCM_MSG_SG_DATA + page_count - 1]);
+		} else {
+			virtsnd_pcm_sg_from(&msg->sgs[PCM_MSG_SG_DATA], sg_num,
+					    data, period_bytes);
+		}
+		/* DMA payloads must not share cachelines with CPU-owned fields. */
+		msg->xfer = kzalloc_obj(*msg->xfer);
+		msg->status = kzalloc_obj(*msg->status);
+		if (!msg->xfer || !msg->status) {
+			rc = -ENOMEM;
+			goto err_free_msgs;
+		}
+		sg_init_one(&msg->sgs[PCM_MSG_SG_XFER], msg->xfer,
+			    sizeof(*msg->xfer));
+		sg_init_one(&msg->sgs[PCM_MSG_SG_STATUS], msg->status,
+			    sizeof(*msg->status));
 	}
 
 	return 0;
@@ -289,20 +386,32 @@ err_free_pages:
  * virtsnd_pcm_msg_free() - Free all allocated I/O messages.
  * @vss: VirtIO PCM substream.
  *
- * Context: Process context. May sleep while releasing backing storage.
+ * Context: Process context. May sleep while releasing the backing storage.
  */
 void virtsnd_pcm_msg_free(struct virtio_pcm_substream *vss)
 {
 	unsigned int i;
 
 	for (i = 0; vss->msgs && i < vss->nmsgs; ++i) {
-		if (!vss->msgs[i])
-			continue;
-		kfree(vss->msgs[i]);
+		if (vss->msgs[i]) {
+			while (vss->msgs[i]->capture_npages)
+				__free_page(vss->msgs[i]->capture_pages[
+					--vss->msgs[i]->capture_npages]);
+			kvfree(vss->msgs[i]->capture_pages);
+			kfree(vss->msgs[i]->xfer);
+			kfree(vss->msgs[i]->status);
+			kfree(vss->msgs[i]);
+		}
 	}
 	kfree(vss->msgs);
 #ifdef CONFIG_MMU
 	virtsnd_pcm_dma_pages_put(vss);
+#else
+	if (vss->retired_buffer) {
+		snd_dma_free_pages(vss->retired_buffer);
+		kfree(vss->retired_buffer);
+		vss->retired_buffer = NULL;
+	}
 #endif
 
 	vss->msgs = NULL;
@@ -317,15 +426,38 @@ void virtsnd_pcm_msg_free(struct virtio_pcm_substream *vss)
  * substream was stopped are never sent to the device, so their length must be
  * cleared before the substream is started again.
  *
- * Context: Any context. Takes and releases the VirtIO substream spinlock.
+ * Context: Caller holds the VirtIO substream spinlock.
  */
 void virtsnd_pcm_msg_reset(struct virtio_pcm_substream *vss)
 {
 	unsigned int i;
 
-	guard(spinlock_irqsave)(&vss->lock);
+	lockdep_assert_held(&vss->lock);
 	for (i = 0; vss->msgs && i < vss->nmsgs; ++i)
 		vss->msgs[i]->length = 0;
+	for (i = 0; vss->msgs && i < vss->nmsgs; ++i) {
+		vss->msgs[i]->capture_sequence = 0;
+		vss->msgs[i]->capture_audio_bytes = 0;
+		vss->msgs[i]->capture_latency_bytes = 0;
+		vss->msgs[i]->capture_complete = false;
+		vss->msgs[i]->capture_valid = false;
+		vss->msgs[i]->capture_discard = false;
+	}
+	vss->capture_ready = 0;
+	vss->capture_copied_total = 0;
+	vss->capture_acked_total = 0;
+	vss->capture_pointer_seen_total = 0;
+	vss->capture_submit_sequence = 0;
+	vss->capture_commit_sequence = 0;
+	vss->capture_quiet_sequence = 0;
+	vss->capture_notified_periods = 0;
+	vss->capture_callback_snapshot = 0;
+	vss->capture_callback_snapshot_active = false;
+	vss->capture_boundary = 0;
+	vss->capture_free_running = false;
+	vss->capture_empty = 0;
+	vss->capture_started = false;
+	vss->capture_stopping = false;
 }
 
 /**
@@ -355,6 +487,8 @@ int virtsnd_pcm_msg_send(struct virtio_pcm_substream *vss, unsigned long offset,
 	bool notify = false;
 	int rc;
 
+	if (!vqueue || !vss->prepared || vss->suspended)
+		return -EBADFD;
 	if (!bytes)
 		return 0;
 	if (!period_bytes || !vss->msgs || offset >= vss->buffer_bytes ||
@@ -380,8 +514,8 @@ int virtsnd_pcm_msg_send(struct virtio_pcm_substream *vss, unsigned long offset,
 
 		msg->length += n;
 		if (msg->length == period_bytes) {
-			msg->xfer.stream_id = cpu_to_le32(vss->sid);
-			memset(&msg->status, 0, sizeof(msg->status));
+			msg->xfer->stream_id = cpu_to_le32(vss->sid);
+			memset(msg->status, 0, sizeof(*msg->status));
 
 
 			if (vss->direction == SNDRV_PCM_STREAM_PLAYBACK)
@@ -429,6 +563,504 @@ int virtsnd_pcm_msg_send(struct virtio_pcm_substream *vss, unsigned long offset,
 	return 0;
 }
 
+/* Caller holds vss->lock. */
+int virtsnd_pcm_capture_refresh_mode_locked(struct virtio_pcm_substream *vss,
+					    bool *free_running)
+{
+	struct snd_pcm_runtime *runtime;
+	snd_pcm_uframes_t stop_threshold;
+	u64 outstanding;
+	bool new_free_running;
+
+	if (!vss->runtime_active || !vss->substream)
+		return -EBADFD;
+
+	runtime = vss->substream->runtime;
+	if (!runtime || !vss->buffer_bytes || !vss->capture_boundary)
+		return -EBADFD;
+
+	/* Validate the currently committed policy before observing a transition. */
+	if (!virtsnd_pcm_capture_counters_valid(vss))
+		return -EIO;
+
+	stop_threshold = READ_ONCE(runtime->stop_threshold);
+	new_free_running = stop_threshold > runtime->buffer_size;
+	if (new_free_running != vss->capture_free_running) {
+		outstanding = vss->capture_copied_total -
+			      vss->capture_acked_total;
+		if (new_free_running) {
+			vss->capture_ready = 0;
+		} else {
+			if (outstanding > vss->buffer_bytes)
+				return -EPIPE;
+			vss->capture_ready = outstanding;
+		}
+		vss->capture_free_running = new_free_running;
+	}
+
+	*free_running = new_free_running;
+	return 0;
+}
+
+/* Queue zero-inflight streams before refills without overtaking older waiters. */
+static void virtsnd_pcm_capture_wait(struct virtio_pcm_substream *vss)
+{
+	struct virtio_pcm_substream *peer;
+	struct list_head *waiters = &vss->snd->capture_refills;
+
+	/* A policy refresh alone must not move a waiter behind its peers. */
+	if (!list_empty(&vss->capture_refill_entry))
+		return;
+	if (!vss->msg_count) {
+		list_for_each_entry(peer, waiters, capture_refill_entry) {
+			if (READ_ONCE(peer->msg_count)) {
+				list_add_tail(&vss->capture_refill_entry,
+					      &peer->capture_refill_entry);
+				return;
+			}
+		}
+	}
+	list_add_tail(&vss->capture_refill_entry, waiters);
+}
+
+/* Caller holds the RX queue and vss locks and has sampled the policy. */
+static int virtsnd_pcm_capture_enqueue(struct virtio_pcm_substream *vss,
+				       bool free_running, bool *notify,
+				       unsigned int quota, bool *queued,
+				       bool *wanted)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	struct virtqueue *vqueue = queue->vqueue;
+	unsigned long period_bytes;
+	size_t free_bytes;
+	size_t request_limit;
+	u64 outstanding;
+	unsigned int slot;
+	unsigned int sent = 0;
+
+	if (!vqueue || !vss->prepared || vss->suspended ||
+	    !vss->runtime_active)
+		return -EBADFD;
+
+	period_bytes = snd_pcm_lib_period_bytes(vss->substream);
+	if (!period_bytes || !vss->buffer_bytes ||
+	    period_bytes >= vss->buffer_bytes ||
+	    free_running != vss->capture_free_running ||
+	    !virtsnd_pcm_capture_counters_valid(vss) ||
+	    vss->msg_count > vss->nmsgs)
+		return -EIO;
+
+	outstanding = vss->capture_submit_sequence - vss->capture_commit_sequence;
+	if (free_running) {
+		u64 unobserved = vss->capture_copied_total -
+				 vss->capture_pointer_seen_total;
+
+		if (unobserved > vss->buffer_bytes)
+			return -EIO;
+
+		/* Reserve space for in-flight and out-of-order completions. */
+		request_limit = (vss->buffer_bytes - (size_t)unobserved) /
+				period_bytes;
+	} else {
+		free_bytes = vss->buffer_bytes - vss->capture_ready;
+		request_limit = DIV_ROUND_UP(free_bytes, period_bytes);
+	}
+	request_limit = min_t(size_t, request_limit, vss->nmsgs);
+
+	/* A slot is reusable only after its sequence has been committed. */
+	while (outstanding < request_limit && sent < quota) {
+		struct virtio_pcm_msg *msg;
+		struct scatterlist *sgs[3];
+		int rc;
+
+		div_u64_rem(vss->capture_submit_sequence, vss->nmsgs, &slot);
+		msg = vss->msgs[slot];
+		sgs[0] = &msg->sgs[PCM_MSG_SG_XFER];
+		sgs[1] = &msg->sgs[PCM_MSG_SG_DATA];
+		sgs[2] = &msg->sgs[PCM_MSG_SG_STATUS];
+
+		if (msg->length || msg->capture_complete)
+			return -EIO;
+		if (vss->capture_submit_sequence == U64_MAX)
+			return -EOVERFLOW;
+
+		msg->xfer->stream_id = cpu_to_le32(vss->sid);
+		/* A packed trailer may occupy the payload buffer. */
+		if (virtsnd_capture_packed_status)
+			virtsnd_pcm_capture_clear(msg, period_bytes);
+		memset(msg->status, 0, sizeof(*msg->status));
+		msg->status->status = cpu_to_le32(VIRTIO_SND_S_BAD_MSG);
+		rc = virtqueue_add_sgs(vqueue, sgs, 1, 2, msg, GFP_ATOMIC);
+		if (rc == -ENOSPC &&
+		    vqueue->num_free < virtqueue_get_vring_size(vqueue)) {
+			/* Retry when any stream returns descriptors to this RX queue. */
+			virtsnd_pcm_capture_wait(vss);
+			break;
+		}
+		if (rc)
+			return rc;
+
+		list_del_init(&vss->capture_refill_entry);
+		msg->length = period_bytes;
+		msg->capture_sequence = vss->capture_submit_sequence++;
+		msg->capture_audio_bytes = 0;
+		msg->capture_latency_bytes = 0;
+		msg->capture_valid = false;
+		msg->capture_discard = false;
+		vss->msg_count++;
+		outstanding++;
+		sent++;
+		if (!(vss->features & (1U << VIRTIO_SND_PCM_F_MSG_POLLING)))
+			*notify = true;
+	}
+	if (queued)
+		*queued = sent != 0;
+	if (wanted)
+		*wanted = outstanding < request_limit;
+
+	return 0;
+}
+
+/* The RX lock also serializes updates to the refill list. */
+static int virtsnd_pcm_capture_queue(struct virtio_pcm_substream *vss,
+				     bool *notify, unsigned int quota,
+				     bool *queued, bool *wanted)
+{
+	bool free_running;
+	int rc;
+
+	/* Keep the old position until this stream actually takes a slot. */
+	rc = virtsnd_pcm_capture_refresh_mode_locked(vss, &free_running);
+	if (!rc)
+		rc = virtsnd_pcm_capture_enqueue(vss, free_running, notify,
+						  quota, queued, wanted);
+	if (rc || (wanted && !*wanted))
+		list_del_init(&vss->capture_refill_entry);
+	return rc;
+}
+
+/**
+ * virtsnd_pcm_capture_send() - Refresh policy and queue staged requests.
+ * @vss: VirtIO PCM substream.
+ *
+ * Context: Expects the RX queue and substream spinlocks to be held by caller.
+ * Return: 0 on success, -errno on failure.
+ */
+int virtsnd_pcm_capture_send(struct virtio_pcm_substream *vss)
+{
+	struct virtqueue *vqueue = virtsnd_pcm_queue(vss)->vqueue;
+	bool notify = false;
+	bool wanted = false;
+	unsigned int quota = vss->nmsgs;
+	int rc;
+
+	/* An idle queue cannot generate an interrupt to service old waiters. */
+	if (vqueue && vqueue->num_free < virtqueue_get_vring_size(vqueue) &&
+	    !list_empty(&vss->snd->capture_refills)) {
+		/* Share returned descriptors before refilling an older stream. */
+		if (!list_is_first(&vss->capture_refill_entry,
+				   &vss->snd->capture_refills))
+			quota = 0;
+		else if (!list_is_singular(&vss->snd->capture_refills))
+			quota = 1;
+	}
+
+	rc = virtsnd_pcm_capture_queue(vss, &notify, quota, NULL, &wanted);
+	if (!rc && wanted && list_empty(&vss->capture_refill_entry))
+		virtsnd_pcm_capture_wait(vss);
+	if (notify && virtqueue_kick_prepare(vqueue))
+		virtqueue_notify(vqueue);
+
+	return rc;
+}
+
+static int virtsnd_pcm_capture_status(const struct virtio_pcm_msg *msg,
+				      size_t written_bytes,
+				      size_t frame_bytes,
+				      size_t *audio_bytes,
+				      u32 *latency_bytes)
+{
+	struct virtio_snd_pcm_status status;
+	size_t max_written;
+	size_t first;
+
+	if (!frame_bytes ||
+	    check_add_overflow(msg->length, sizeof(status), &max_written) ||
+	    written_bytes < sizeof(status) || written_bytes > max_written)
+		return -EIO;
+
+	*audio_bytes = written_bytes - sizeof(status);
+	if (*audio_bytes > msg->length || *audio_bytes % frame_bytes)
+		return -EIO;
+
+	if (virtsnd_capture_packed_status) {
+		first = min_t(size_t, sizeof(status),
+			      msg->length - *audio_bytes);
+		if (first)
+			virtsnd_pcm_capture_copy(msg, &status, *audio_bytes, first);
+		if (first < sizeof(status))
+			memcpy((u8 *)&status + first, msg->status,
+			       sizeof(status) - first);
+	} else {
+		status = *msg->status;
+	}
+
+	if (le32_to_cpu(status.status) != VIRTIO_SND_S_OK)
+		return -EIO;
+
+	*latency_bytes = le32_to_cpu(status.latency_bytes);
+	return 0;
+}
+
+static void virtsnd_pcm_capture_xrun_locked(struct virtio_pcm_substream *vss)
+{
+	if (!vss->xfer_xrun) {
+		vss->xfer_xrun = true;
+		virtsnd_pcm_schedule_period_elapsed(vss);
+	}
+}
+
+/* Refill when a free-running reader makes progress without an ACK. */
+void virtsnd_pcm_capture_refill(struct virtio_pcm_substream *vss)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+
+	guard(spinlock_irqsave)(&queue->lock);
+	guard(spinlock)(&vss->lock);
+	if (vss->runtime_active && vss->xfer_enabled && !vss->xfer_xrun &&
+	    vss->capture_free_running && virtsnd_pcm_capture_send(vss))
+		virtsnd_pcm_capture_xrun_locked(vss);
+}
+
+/* Keep ordered placeholders for completed payloads observed by RESET. */
+void virtsnd_pcm_capture_discard_completed(struct virtio_pcm_substream *vss)
+{
+	unsigned int i;
+
+	lockdep_assert_held(&vss->lock);
+	for (i = 0; i < vss->nmsgs; i++) {
+		struct virtio_pcm_msg *msg = vss->msgs[i];
+
+		if (msg->capture_complete && msg->capture_valid)
+			msg->capture_discard = true;
+	}
+}
+
+/* Discard returned buffers only; transport-owned requests keep their length. */
+static void virtsnd_pcm_capture_drop_completed(struct virtio_pcm_substream *vss)
+{
+	unsigned int i;
+
+	lockdep_assert_held(&vss->lock);
+	for (i = 0; i < vss->nmsgs; i++) {
+		struct virtio_pcm_msg *msg = vss->msgs[i];
+
+		if (msg->capture_complete) {
+			msg->capture_complete = false;
+			msg->capture_discard = false;
+			msg->length = 0;
+		}
+	}
+}
+
+/* Caller holds vss->lock; append only once every older request is complete. */
+static bool virtsnd_pcm_capture_commit_one_locked(
+	struct virtio_pcm_substream *vss, struct virtio_pcm_msg *msg)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	struct snd_pcm_runtime *runtime = vss->substream->runtime;
+	size_t audio_bytes = msg->capture_audio_bytes;
+	size_t next_ready = 0;
+	u64 next_copied_total;
+	bool free_running;
+	const char *invalid_reason = NULL;
+	size_t ring_ptr, first;
+	unsigned int limit;
+
+	if (!msg->capture_valid)
+		invalid_reason = "status";
+	else if (!runtime || !runtime->dma_area)
+		invalid_reason = "runtime";
+	else if (virtsnd_pcm_capture_refresh_mode_locked(vss, &free_running))
+		invalid_reason = "policy";
+	else if (!virtsnd_pcm_capture_counters_valid(vss))
+		invalid_reason = "counters";
+	else if (vss->hw_ptr != virtsnd_pcm_ring_offset(
+			vss->capture_copied_total, vss->buffer_bytes))
+		invalid_reason = "hw_ptr";
+	else if (check_add_overflow(vss->capture_copied_total,
+				    (u64)audio_bytes, &next_copied_total))
+		invalid_reason = "total_overflow";
+	else if (!audio_bytes)
+		goto empty;
+	else if (free_running && audio_bytes >= vss->buffer_bytes)
+		invalid_reason = "payload_exceeds_ring";
+	else if (!free_running &&
+		 audio_bytes > vss->buffer_bytes - vss->capture_ready)
+		invalid_reason = "ring_capacity";
+	else if (!free_running &&
+		 check_add_overflow(vss->capture_ready, audio_bytes, &next_ready))
+		invalid_reason = "ready_overflow";
+	else if (!free_running && next_ready > vss->buffer_bytes)
+		invalid_reason = "ring_full";
+	else if (free_running &&
+		 (next_copied_total < vss->capture_pointer_seen_total ||
+		  next_copied_total - vss->capture_pointer_seen_total >
+			vss->buffer_bytes))
+		invalid_reason = "pointer_window";
+	else if (free_running)
+		next_ready = 0;
+
+	if (invalid_reason)
+		goto invalid;
+
+	ring_ptr = virtsnd_pcm_ring_offset(vss->capture_copied_total,
+						  vss->buffer_bytes);
+	first = min(audio_bytes, vss->buffer_bytes - ring_ptr);
+	/*
+	 * Only rx_work writes this ring. Keep the request outstanding until
+	 * the copy finishes. A teardown first revokes runtime access and
+	 * waits for this CPU copy, independently of the device timeout.
+	 */
+	WRITE_ONCE(vss->capture_copying, true);
+	spin_unlock(&vss->lock);
+	spin_unlock_irq(&queue->lock);
+	virtsnd_pcm_capture_copy(msg, runtime->dma_area + ring_ptr, 0, first);
+	if (audio_bytes > first)
+		virtsnd_pcm_capture_copy(msg, runtime->dma_area, first,
+					 audio_bytes - first);
+	spin_lock_irq(&queue->lock);
+	spin_lock(&vss->lock);
+	WRITE_ONCE(vss->capture_copying, false);
+	if (!vss->runtime_active)
+		wake_up_all(&vss->msg_empty);
+
+	/* RESET may discard the reservation. ACK may consume older data. */
+	if (msg->capture_discard || !vss->runtime_active || !vss->prepared ||
+	    vss->resetting || vss->xfer_xrun ||
+	    (vss->stopped && !vss->capture_stopping))
+		return false;
+	if (virtsnd_pcm_capture_refresh_mode_locked(vss, &free_running) ||
+	    vss->capture_copied_total != next_copied_total - audio_bytes ||
+	    (!free_running && audio_bytes > vss->buffer_bytes - vss->capture_ready)) {
+		invalid_reason = "copy_window";
+		goto invalid;
+	}
+	next_ready = free_running ? 0 : vss->capture_ready + audio_bytes;
+	vss->capture_copied_total = next_copied_total;
+	vss->hw_ptr = virtsnd_pcm_ring_offset(next_copied_total,
+						      vss->buffer_bytes);
+	vss->capture_ready = next_ready;
+	if (msg->capture_sequence >= vss->capture_quiet_sequence) {
+		vss->capture_started = true;
+		vss->capture_empty = 0;
+	}
+	runtime->delay = bytes_to_frames(runtime,
+					 msg->capture_latency_bytes);
+	return true;
+
+empty:
+	if (msg->capture_sequence >= vss->capture_quiet_sequence) {
+		limit = min_t(unsigned int, vss->nmsgs, UINT_MAX / 2) * 2;
+		if (vss->capture_started || vss->capture_empty >= limit)
+			goto invalid;
+		vss->capture_empty++;
+	}
+	runtime->delay = bytes_to_frames(runtime, msg->capture_latency_bytes);
+	return false;
+
+invalid:
+	virtsnd_pcm_capture_xrun_locked(vss);
+	dev_warn_ratelimited(&vss->snd->vdev->dev,
+			     "SID %u: capture completion rejected (%s)\n",
+			     vss->sid, invalid_reason ?: "empty_limit");
+	return false;
+}
+
+/* Caller holds vss->lock. */
+static bool virtsnd_pcm_capture_commit_ready_locked(
+	struct virtio_pcm_substream *vss)
+{
+	bool got_audio = false;
+	unsigned int slot;
+
+	while (!vss->xfer_xrun &&
+	       vss->capture_commit_sequence != vss->capture_submit_sequence) {
+		struct virtio_pcm_msg *next;
+
+		div_u64_rem(vss->capture_commit_sequence, vss->nmsgs, &slot);
+		next = vss->msgs[slot];
+		if (!next->capture_complete ||
+		    next->capture_sequence != vss->capture_commit_sequence)
+			break;
+		if (!next->capture_discard)
+			got_audio |= virtsnd_pcm_capture_commit_one_locked(vss, next);
+		if (vss->xfer_xrun)
+			break;
+		next->capture_complete = false;
+		next->capture_discard = false;
+		next->length = 0;
+		vss->capture_commit_sequence++;
+	}
+
+	if (vss->xfer_xrun)
+		virtsnd_pcm_capture_drop_completed(vss);
+
+	return got_audio;
+}
+
+static void virtsnd_pcm_capture_complete(struct virtio_pcm_msg *msg,
+					 size_t written_bytes)
+{
+	struct virtio_pcm_substream *vss = msg->substream;
+	struct snd_pcm_runtime *runtime;
+	size_t audio_bytes = 0;
+	u32 latency_bytes = 0;
+	size_t frame_bytes;
+	bool got_audio = false;
+	bool accept_completion;
+	bool wanted = false;
+	bool notify = false;
+
+	guard(spinlock)(&vss->lock);
+	accept_completion = vss->runtime_active && vss->prepared &&
+		(!vss->stopped || vss->capture_stopping) && !vss->xfer_xrun;
+	if (accept_completion) {
+		runtime = vss->substream->runtime;
+		if (runtime && runtime->dma_area) {
+			frame_bytes = runtime->frame_bits /
+				gcd(runtime->frame_bits, 8);
+			msg->capture_valid = !virtsnd_pcm_capture_status(
+				msg, written_bytes, frame_bytes, &audio_bytes,
+				&latency_bytes);
+			msg->capture_audio_bytes = audio_bytes;
+			msg->capture_latency_bytes = latency_bytes;
+			msg->capture_complete = true;
+			got_audio = virtsnd_pcm_capture_commit_ready_locked(vss);
+		} else {
+			msg->length = 0;
+			msg->capture_complete = false;
+			virtsnd_pcm_capture_drop_completed(vss);
+		}
+	} else {
+		msg->length = 0;
+		msg->capture_complete = false;
+		virtsnd_pcm_capture_drop_completed(vss);
+	}
+
+	vss->msg_count--;
+	if (vss->runtime_active && vss->xfer_enabled && !vss->xfer_xrun) {
+		if (virtsnd_pcm_capture_queue(vss, &notify, 0, NULL, &wanted))
+			virtsnd_pcm_capture_xrun_locked(vss);
+		else if (wanted)
+			virtsnd_pcm_capture_wait(vss);
+	}
+	if (!vss->msg_count)
+		wake_up_all(&vss->msg_empty);
+	if (got_audio && !vss->xfer_xrun)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+}
+
 /**
  * virtsnd_pcm_msg_pending_num() - Returns the number of pending I/O messages.
  * @vss: VirtIO substream.
@@ -450,15 +1082,14 @@ unsigned int virtsnd_pcm_msg_pending_num(struct virtio_pcm_substream *vss)
  * completion. In particular, it does not advance the PCM hardware pointer or
  * schedule period work.
  *
- * Context: Process context with the PCM queue lock held.
+ * Context: Process context after the queue is unpublished.
  */
 void virtsnd_pcm_msg_cancel(struct virtio_pcm_msg *msg)
 {
 	struct virtio_pcm_substream *vss = msg->substream;
 	bool wake;
 
-	{
-		guard(spinlock)(&vss->lock);
+	scoped_guard(spinlock_irqsave, &vss->lock) {
 		msg->length = 0;
 		vss->xfer_enabled = false;
 		if (WARN_ON_ONCE(!vss->msg_count))
@@ -480,74 +1111,105 @@ void virtsnd_pcm_msg_cancel(struct virtio_pcm_msg *msg)
  * allowed, then each completed message is immediately placed back at the end
  * of the queue.
  *
- * For the playback substream, @written_bytes is equal to sizeof(msg->status).
+ * For the playback substream, @written_bytes is equal to sizeof(*msg->status).
  *
- * For the capture substream, @written_bytes is equal to sizeof(msg->status)
+ * For the capture substream, @written_bytes is equal to sizeof(*msg->status)
  * plus the number of captured bytes.
  *
- * Context: Interrupt context. Takes and releases the VirtIO substream spinlock.
+ * Context: TX interrupt or RX worker with the queue lock held.
  */
 static void virtsnd_pcm_msg_complete(struct virtio_pcm_msg *msg,
 				     size_t written_bytes)
 {
 	struct virtio_pcm_substream *vss = msg->substream;
-	bool capture_invalid = false;
+	size_t completed_bytes;
+	u32 latency_bytes;
 
-	/*
-	 * Completed requests can return captured data after STOP while the PCM
-	 * buffer remains prepared. Once preparation ends, completions only retire
-	 * queue ownership.
-	 */
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+		virtsnd_pcm_capture_complete(msg, written_bytes);
+		return;
+	}
+
+	/* Playback requests point directly at the ALSA ring. */
 	guard(spinlock)(&vss->lock);
-	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
-	    (!vss->prepared || vss->xfer_xrun ||
-	     (vss->stopped && written_bytes <= sizeof(msg->status)))) {
+	if (written_bytes != sizeof(*msg->status) ||
+	    le32_to_cpu(msg->status->status) != VIRTIO_SND_S_OK) {
+		vss->xfer_xrun = true;
 		msg->length = 0;
 		vss->msg_count--;
 		if (!vss->msg_count)
 			wake_up_all(&vss->msg_empty);
+		if (vss->prepared && !vss->preparing)
+			virtsnd_pcm_schedule_period_elapsed(vss);
 		return;
 	}
-
-	/* Validate the returned payload before advancing the capture pointer. */
-	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
-	    (written_bytes < sizeof(msg->status) ||
-	     le32_to_cpu(msg->status.status) != VIRTIO_SND_S_OK ||
-	     written_bytes - sizeof(msg->status) > msg->length)) {
-		dev_err_ratelimited(&vss->snd->vdev->dev,
-				    "SID %u: invalid capture position, status or length\n",
-			vss->sid);
+	completed_bytes = msg->length;
+	latency_bytes = le32_to_cpu(msg->status->latency_bytes);
+	if (completed_bytes > vss->buffer_bytes - vss->playback_pending_bytes)
 		vss->xfer_xrun = true;
-		capture_invalid = true;
-	}
-	/* Publish pointer progress only for a complete TX or valid RX request. */
-	if (!capture_invalid) {
-		vss->hw_ptr += vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
-			written_bytes > sizeof(msg->status) ?
-			written_bytes - sizeof(msg->status) : msg->length;
-		if (vss->hw_ptr >= vss->buffer_bytes)
-			vss->hw_ptr -= vss->buffer_bytes;
+	else {
+		vss->playback_pending_bytes += completed_bytes;
+		vss->playback_period_pending = true;
 	}
 
 	msg->length = 0;
+
+	/* Keep latched errors until prepare establishes a fresh epoch. */
 	vss->msg_count--;
 
-	if (vss->xfer_enabled) {
-		if (!capture_invalid) {
-			struct snd_pcm_runtime *runtime = vss->substream->runtime;
+	/* A queued request can outlive the ALSA runtime after hw_free. */
+	vss->playback_latency_bytes = latency_bytes;
+	if (vss->prepared && !vss->preparing)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+	if (!vss->msg_count)
+		wake_up_all(&vss->msg_empty);
+}
+
+/* Refill once per stream after returning all used descriptors. */
+static void virtsnd_pcm_rx_refill(struct virtio_snd *snd,
+				  struct virtqueue *vqueue)
+{
+	LIST_HEAD(deferred);
+	bool notify = false;
+
+	while (!list_empty(&snd->capture_refills)) {
+		struct virtio_pcm_substream *vss;
+		bool queued = false;
+		bool wanted = false;
+		int rc;
 
-			runtime->delay =
-				bytes_to_frames(runtime,
-						le32_to_cpu(msg->status.latency_bytes));
+		vss = list_first_entry(&snd->capture_refills,
+				       struct virtio_pcm_substream,
+				       capture_refill_entry);
+		list_del_init(&vss->capture_refill_entry);
+		guard(spinlock)(&vss->lock);
+		if (!vss->runtime_active || !vss->xfer_enabled || vss->xfer_xrun)
+			continue;
+		rc = virtsnd_pcm_capture_queue(vss, &notify, 1, &queued,
+					       &wanted);
+		if (rc) {
+			dev_warn_ratelimited(&snd->vdev->dev,
+					     "SID %u: failed to refill capture queue\n",
+					     vss->sid);
+			virtsnd_pcm_capture_xrun_locked(vss);
+			continue;
+		}
+		if (queued && wanted &&
+		    list_empty(&vss->capture_refill_entry)) {
+			/* Give each waiting stream one request per round. */
+			virtsnd_pcm_capture_wait(vss);
+		} else if (!queued && !list_empty(&vss->capture_refill_entry)) {
+			/* Smaller requests may still fit. Retry this one next IRQ. */
+			list_move_tail(&vss->capture_refill_entry, &deferred);
 		}
-		schedule_work(&vss->elapsed_period);
 	}
-	if (!vss->msg_count)
-		wake_up_all(&vss->msg_empty);
+	list_splice_init(&deferred, &snd->capture_refills);
+	if (notify && virtqueue_kick_prepare(vqueue))
+		virtqueue_notify(vqueue);
 }
 
 /**
- * virtsnd_pcm_notify_cb() - Process all completed I/O messages.
+ * virtsnd_pcm_notify_cb() - Process completed TX messages.
  * @queue: Underlying tx/rx queue wrapper.
  * @vqueue: Queue that raised this callback.
  *
@@ -584,7 +1246,7 @@ void virtsnd_pcm_tx_notify_cb(struct virtqueue *vqueue)
 }
 
 /**
- * virtsnd_pcm_rx_notify_cb() - Process all completed RX messages.
+ * virtsnd_pcm_rx_notify_cb() - Schedule capture processing.
  * @vqueue: Underlying rx virtqueue.
  *
  * Context: Interrupt context.
@@ -593,13 +1255,42 @@ void virtsnd_pcm_rx_notify_cb(struct virtqueue *vqueue)
 {
 	struct virtio_snd *snd = vqueue->vdev->priv;
 
-	virtsnd_pcm_notify_cb(virtsnd_rx_queue(snd), vqueue);
+	queue_work(system_highpri_wq, &snd->rx_work);
+}
+
+/* Drop the queue lock between returns, even if the device stays busy. */
+void virtsnd_pcm_rx_work(struct work_struct *work)
+{
+	struct virtio_snd *snd = container_of(work, struct virtio_snd, rx_work);
+	struct virtio_snd_queue *queue = virtsnd_rx_queue(snd);
+
+	for (;;) {
+		struct virtio_pcm_msg *msg;
+		u32 written;
+
+		scoped_guard(spinlock_irq, &queue->lock) {
+			struct virtqueue *vq = queue->vqueue;
+
+			if (!vq)
+				return;
+			virtqueue_disable_cb(vq);
+			msg = virtqueue_get_buf(vq, &written);
+			if (msg) {
+				virtsnd_pcm_msg_complete(msg, written);
+				virtsnd_pcm_rx_refill(snd, vq);
+			} else if (virtqueue_enable_cb(vq)) {
+				return;
+			}
+		}
+		cond_resched();
+	}
 }
 
 /**
  * virtsnd_pcm_ctl_msg_alloc() - Allocate and initialize the PCM device control
  *                               message for the specified substream.
  * @vss: VirtIO PCM substream.
+ * @epoch: Operation generation captured before allocation.
  * @command: Control request code (VIRTIO_SND_R_PCM_XXX).
  * @gfp: Kernel flags for memory allocation.
  *
@@ -608,7 +1299,7 @@ void virtsnd_pcm_rx_notify_cb(struct virtqueue *vqueue)
  */
 struct virtio_snd_msg *
 virtsnd_pcm_ctl_msg_alloc(struct virtio_pcm_substream *vss,
-			  unsigned int command, gfp_t gfp)
+			  unsigned int command, gfp_t gfp, u64 epoch)
 {
 	size_t request_size = sizeof(struct virtio_snd_pcm_hdr);
 	size_t response_size = sizeof(struct virtio_snd_hdr);
@@ -626,6 +1317,7 @@ virtsnd_pcm_ctl_msg_alloc(struct virtio_pcm_substream *vss,
 
 		hdr->hdr.code = cpu_to_le32(command);
 		hdr->stream_id = cpu_to_le32(vss->sid);
+		virtsnd_ctl_msg_bind_pcm(msg, vss, epoch);
 	}
 
 	return msg;
diff --git a/sound/virtio/virtio_pcm_ops.c b/sound/virtio/virtio_pcm_ops.c
index 3558bc5dfb912b4f723671377c16d6fa0d2141ce..a0bb3d26556eac54d23b4b782f67e4a0548bc24c 100644
--- a/sound/virtio/virtio_pcm_ops.c
+++ b/sound/virtio/virtio_pcm_ops.c
@@ -3,10 +3,22 @@
  * virtio-snd: Virtio sound device
  * Copyright (C) 2021 OpenSynergy GmbH
  */
+#include <linux/freezer.h>
+#include <linux/jiffies.h>
+#include <linux/moduleparam.h>
+#include <linux/overflow.h>
+#include <linux/sched.h>
+#include <linux/spinlock.h>
 #include <sound/pcm_params.h>
 
 #include "virtio_card.h"
 
+bool virtsnd_capture_packed_status;
+module_param_named(capture_packed_status, virtsnd_capture_packed_status,
+		   bool, 0444);
+MODULE_PARM_DESC(capture_packed_status,
+		 "Read an explicitly opted-in packed PCM status trailer");
+
 /*
  * I/O messages lifetime
  * ---------------------
@@ -20,12 +32,12 @@
  *   (RELEASE command in the ops->sync_stop()) and the ops->hw_free() has been
  *   called.
  *
- *   When the substream stops, the ops->sync_stop() waits until the device has
- *   completed all pending messages. This wait can be interrupted either by a
- *   signal or due to a timeout. In this case, the device can still access
- *   messages even after calling ops->hw_free(). It can also issue an interrupt,
- *   and the interrupt handler will also try to access message structures.
- *   On MMU systems messages retain references to the PCM buffer pages until they are
+ *   When the substream stops, ops->sync_stop() stops and releases the device
+ *   as required, then waits for pending messages. A failed control request or
+ *   timed-out flush can leave the device able to access messages after
+ *   ops->hw_free(). It can also issue an interrupt, and the interrupt handler
+ *   will also try to access message structures.
+ *   The messages retain references to the PCM buffer pages until they are
  *   freed, so late DMA does not target pages released by ALSA.
  *
  *   Therefore, freeing of already allocated messages occurs:
@@ -97,48 +109,288 @@ static const struct virtsnd_a2v_rate g_a2v_rate_map[] = {
 };
 
 static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream);
+static int virtsnd_pcm_sync_stop_locked(struct snd_pcm_substream *substream);
+
+static void virtsnd_pcm_trigger_failed(struct virtio_pcm_substream *vss,
+				       u64 epoch)
+{
+	bool notify;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return;
+		vss->xfer_enabled = false;
+		vss->stopped = vss->release_required || vss->msg_count;
+		vss->xfer_xrun = true;
+		notify = vss->direction != SNDRV_PCM_STREAM_CAPTURE ||
+			 vss->runtime_active;
+	}
+	snd_pcm_request_sync_stop(vss->substream);
+	if (notify)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+}
+
+/* A late control reply gets one shared wait window across PCM callbacks. */
+#define VIRTSND_PCM_SETTLE_TIMEOUTS	4
+
+static unsigned long virtsnd_pcm_settle_jiffies(void)
+{
+	u64 ms = (u64)max(READ_ONCE(virtsnd_msg_timeout_ms), 1U) *
+		 VIRTSND_PCM_SETTLE_TIMEOUTS;
+
+	return virtsnd_timeout_jiffies(ms);
+}
 
 /**
- * virtsnd_pcm_close_ack() - Update PCM prepare admission state.
- * @substream: Kernel ALSA substream.
- * @preparing: True while the driver is preparing the device.
+ * virtsnd_pcm_ctl_defer_locked() - Record a control request whose
+ *                                  sender timed out.
+ * @vss: VirtIO PCM substream.
+ * @epoch: Generation of the request.
  *
- * Context: Process context.
+ * Context: Control queue lock held with interrupts disabled.
+ * Return: false if the generation was reset, true otherwise.
  */
-static void virtsnd_pcm_close_ack(struct snd_pcm_substream *substream,
-				  bool preparing)
+bool virtsnd_pcm_ctl_defer_locked(struct virtio_pcm_substream *vss, u64 epoch)
 {
-	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	guard(spinlock)(&vss->lock);
+	if (vss->resetting || vss->reset_epoch != epoch)
+		return false;
+	if (!vss->control_uncertain)
+		vss->control_deadline = get_jiffies_64() + virtsnd_pcm_settle_jiffies();
+	vss->control_late++;
+	vss->control_uncertain = true;
+	return true;
+}
 
-	scoped_guard(pcm_stream_lock_irqsave, substream) {
-		guard(spinlock_irqsave)(&vss->lock);
-		vss->prepared = false;
-		vss->xfer_enabled = false;
-		vss->preparing = preparing;
+/**
+ * virtsnd_pcm_ctl_settle_locked() - Apply a late control reply.
+ * @vss: VirtIO PCM substream.
+ * @epoch: Generation of the request.
+ * @command: Control request code (VIRTIO_SND_R_PCM_XXX).
+ * @status: Reply status converted to an errno value.
+ *
+ * No other native control request is sent while one is outstanding, so the
+ * reply determines the device state. A failed request leaves it unchanged.
+ *
+ * Context: Control queue lock held with interrupts disabled.
+ */
+void virtsnd_pcm_ctl_settle_locked(struct virtio_pcm_substream *vss, u64 epoch,
+				   u32 command, int status)
+{
+	scoped_guard(spinlock, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch ||
+		    !vss->control_late)
+			return;
+		if (!status) {
+			switch (command) {
+			case VIRTIO_SND_R_PCM_PREPARE:
+				vss->release_required = true;
+				break;
+			case VIRTIO_SND_R_PCM_START:
+				vss->device_running = true;
+				break;
+			case VIRTIO_SND_R_PCM_STOP:
+				vss->device_running = false;
+				break;
+			case VIRTIO_SND_R_PCM_RELEASE:
+				vss->release_required = false;
+				vss->device_running = false;
+				break;
+			}
+		}
+		if (--vss->control_late)
+			return;
+		vss->control_uncertain = false;
+		vss->control_deadline = 0;
+		wake_up_all(&vss->control_wait);
 	}
+
+	dev_info_ratelimited(&vss->snd->vdev->dev,
+			     "SID %u: late PCM control 0x%08x reply settled (%d)\n",
+			     vss->sid, command, status);
 }
 
-static void virtsnd_pcm_start_failed(struct virtio_pcm_substream *vss)
+static int virtsnd_pcm_send_control(struct virtio_pcm_substream *vss,
+				    struct virtio_snd_msg *msg, bool *pending)
 {
+	struct virtio_snd_hdr *request = virtsnd_ctl_msg_request(msg);
+	u64 epoch = virtsnd_ctl_msg_pcm_epoch(msg);
+	u32 command = le32_to_cpu(request->code);
+	bool deferred = false;
+	bool uncertain;
+	int rc;
+
 	scoped_guard(spinlock_irqsave, &vss->lock) {
-		vss->xfer_enabled = false;
-		vss->stopped = true;
-		vss->xfer_xrun = true;
+		if (vss->resetting || vss->reset_epoch != epoch ||
+		    vss->control_uncertain) {
+			rc = vss->control_uncertain ? -EIO : -ECANCELED;
+			virtsnd_ctl_msg_unref(msg);
+			return rc;
+		}
 	}
-	snd_pcm_request_sync_stop(vss->substream);
-	schedule_work(&vss->elapsed_period);
+	virtsnd_ctl_msg_ref(msg);
+	rc = virtsnd_ctl_msg_send_sync(vss->snd, msg);
+	if (rc == -ETIMEDOUT || rc == -ERESTARTSYS) {
+		int wait_rc = rc;
+
+		/* The device still owns the request; its reply settles the state. */
+		rc = virtsnd_ctl_msg_defer(vss->snd, msg);
+		deferred = rc == -ETIMEDOUT;
+		if (deferred && wait_rc == -ERESTARTSYS)
+			rc = wait_rc;
+	}
+	uncertain = !deferred && virtsnd_ctl_msg_uncertain(msg, rc);
+	virtsnd_ctl_msg_unref(msg);
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (epoch != vss->reset_epoch || vss->resetting)
+			return -ECANCELED;
+		if (rc && uncertain && !vss->control_uncertain) {
+			vss->control_deadline =
+				get_jiffies_64() + virtsnd_pcm_settle_jiffies();
+			vss->control_uncertain = true;
+		}
+	}
+	if (pending)
+		*pending = deferred || uncertain;
+	if (deferred)
+		dev_warn_ratelimited(&vss->snd->vdev->dev,
+				     "SID %u: PCM control 0x%08x reply is pending; holding PCM commands\n",
+				     vss->sid, command);
+	return rc;
 }
 
-/* Keep completed RX data valid while RELEASE drains the device queue. */
-static void virtsnd_pcm_block_ack(struct snd_pcm_substream *substream)
+static int virtsnd_pcm_send_sync(struct virtio_pcm_substream *vss,
+				 struct virtio_snd_msg *msg)
 {
-	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	return virtsnd_pcm_send_control(vss, msg, NULL);
+}
 
-	scoped_guard(pcm_stream_lock_irqsave, substream) {
-		guard(spinlock_irqsave)(&vss->lock);
-		vss->preparing = true;
-		vss->xfer_enabled = false;
+static bool virtsnd_pcm_control_settled(struct virtio_pcm_substream *vss)
+{
+	guard(spinlock_irqsave)(&vss->lock);
+	return vss->resetting || !vss->control_uncertain;
+}
+
+/**
+ * virtsnd_pcm_control_settle() - Wait for a late control reply.
+ * @vss: VirtIO PCM substream.
+ *
+ * Trigger fails while a control result is unknown. Sleepable
+ * operations wait a bounded time for the reply, then continue from the
+ * device state it reports.
+ *
+ * Context: Process context with @vss->lifecycle_lock held.
+ * Return: 0 if the state is known or a device reset is in progress, -EIO if
+ *         the reply is still outstanding, or -ERESTARTSYS on a fatal signal
+ *         or a freezer request.
+ */
+static int virtsnd_pcm_control_settle(struct virtio_pcm_substream *vss)
+{
+	unsigned long timeout;
+	u64 now;
+	u64 deadline;
+	long rc;
+
+	lockdep_assert_held(&vss->lifecycle_lock);
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || !vss->control_uncertain)
+			return 0;
+		deadline = vss->control_deadline;
+		now = get_jiffies_64();
+	}
+	timeout = time_before64(now, deadline) ? deadline - now : 0;
+
+	if (!IS_ENABLED(CONFIG_FREEZER)) {
+		rc = wait_event_killable_timeout(vss->control_wait,
+				virtsnd_pcm_control_settled(vss), timeout);
+	} else {
+		for (;;) {
+			rc = wait_event_killable_timeout(vss->control_wait,
+					virtsnd_pcm_control_settled(vss),
+					min_t(unsigned long, timeout, HZ));
+			if (rc)
+				break;
+			if (freezing(current))
+				return -ERESTARTSYS;
+			now = get_jiffies_64();
+			timeout = time_before64(now, deadline) ? deadline - now : 0;
+			if (!timeout)
+				break;
+		}
+	}
+	if (rc < 0)
+		return rc;
+	if (virtsnd_pcm_control_settled(vss))
+		return 0;
+
+	dev_err_ratelimited(&vss->snd->vdev->dev,
+			    "SID %u: PCM control reply is still outstanding\n",
+			    vss->sid);
+	return -EIO;
+}
+
+static void virtsnd_pcm_quiesce_period_work(struct virtio_pcm_substream *vss)
+{
+	lockdep_assert_held(&vss->lifecycle_lock);
+	if (vss->period_work_quiesced)
+		return;
+	disable_delayed_work_sync(&vss->elapsed_period);
+	vss->period_work_quiesced = true;
+}
+
+static int virtsnd_pcm_dev_prepare(struct virtio_pcm_substream *vss, u64 epoch)
+{
+	struct virtio_snd_msg *msg;
+
+	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_PREPARE,
+					GFP_KERNEL, epoch);
+	if (!msg)
+		return -ENOMEM;
+
+	return virtsnd_pcm_send_sync(vss, msg);
+}
+
+/* Do not enter the freezer with a PCM lifecycle lock held. */
+static long virtsnd_pcm_wait_empty(struct virtio_pcm_substream *vss,
+				   unsigned long timeout)
+{
+	unsigned long deadline = jiffies + timeout;
+	long rc;
+
+	do {
+		rc = wait_event_killable_timeout(vss->msg_empty,
+				!virtsnd_pcm_msg_pending_num(vss),
+				min_t(unsigned long, timeout, HZ));
+		if (rc)
+			return rc;
+		if (freezing(current))
+			return -ERESTARTSYS;
+		timeout = deadline - jiffies;
+	} while ((long)timeout > 0);
+
+	return 0;
+}
+
+/* The PCM stream lock is held; defer a paused XRUN until resume commits. */
+static bool virtsnd_pcm_defer_resume_xrun(struct virtio_pcm_substream *vss,
+					 u64 epoch)
+{
+	struct snd_pcm_runtime *runtime = vss->substream->runtime;
+	bool defer = false;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (!vss->resetting && vss->reset_epoch == epoch && runtime &&
+		    runtime->state == SNDRV_PCM_STATE_PAUSED &&
+		    vss->xfer_xrun) {
+			vss->xfer_enabled = false;
+			snd_pcm_request_sync_stop(vss->substream);
+			defer = true;
+		}
 	}
+	if (defer)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+
+	return defer;
 }
 
 /**
@@ -153,23 +405,39 @@ static int virtsnd_pcm_open(struct snd_pcm_substream *substream)
 	struct virtio_pcm *vpcm = snd_pcm_substream_chip(substream);
 	struct virtio_pcm_stream *vs = &vpcm->streams[substream->stream];
 	struct virtio_pcm_substream *vss = vs->substreams[substream->number];
+	int rc;
 
 	substream->runtime->hw = vss->hw;
 	substream->private_data = vss;
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+			vss->runtime_active = false;
+			vss->xfer_enabled = false;
+		}
+	}
 
 	snd_pcm_hw_constraint_integer(substream->runtime,
 				      SNDRV_PCM_HW_PARAM_PERIODS);
 
 	scoped_guard(spinlock_irqsave, &vss->lock)
 		vss->stopped |= !!vss->msg_count;
-	vss->suspended = false;
 
 	/*
 	 * If the substream has already been used, then the I/O queue may be in
 	 * an invalid state. Just in case, we do a check and try to return the
 	 * queue to its original state, if necessary.
 	 */
-	return virtsnd_pcm_sync_stop(substream);
+	rc = virtsnd_pcm_sync_stop(substream);
+	if (!rc)
+		enable_delayed_work(&vss->elapsed_period);
+	return rc;
+}
+
+/* Disable runtime access under vss->lock before waiting for the sole writer. */
+static void virtsnd_pcm_wait_capture_copy(struct virtio_pcm_substream *vss)
+{
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE)
+		wait_event(vss->msg_empty, !READ_ONCE(vss->capture_copying));
 }
 
 /**
@@ -181,6 +449,16 @@ static int virtsnd_pcm_open(struct snd_pcm_substream *substream)
  */
 static int virtsnd_pcm_close(struct snd_pcm_substream *substream)
 {
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		vss->runtime_active = false;
+		vss->xfer_enabled = false;
+	}
+	virtsnd_pcm_wait_capture_copy(vss);
+	/* Block late producers as well as drain already queued notifications. */
+	disable_delayed_work_sync(&vss->elapsed_period);
+
 	return 0;
 }
 
@@ -193,6 +471,7 @@ static int virtsnd_pcm_close(struct snd_pcm_substream *substream)
  * @channels: Selected number of channels.
  * @format: Selected sample format (SNDRV_PCM_FORMAT_XXX).
  * @rate: Selected frame rate.
+ * @epoch: Operation generation captured before preparing the request.
  *
  * Context: Any context that permits to sleep.
  * Return: 0 on success, -errno on failure.
@@ -202,7 +481,7 @@ static int virtsnd_pcm_dev_set_params(struct virtio_pcm_substream *vss,
 				      unsigned int period_bytes,
 				      unsigned int channels,
 				      snd_pcm_format_t format,
-				      unsigned int rate)
+				      unsigned int rate, u64 epoch)
 {
 	struct virtio_snd_msg *msg;
 	struct virtio_snd_pcm_set_params *request;
@@ -228,7 +507,7 @@ static int virtsnd_pcm_dev_set_params(struct virtio_pcm_substream *vss,
 		return -EINVAL;
 
 	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_SET_PARAMS,
-					GFP_KERNEL);
+					GFP_KERNEL, epoch);
 	if (!msg)
 		return -ENOMEM;
 
@@ -247,7 +526,66 @@ static int virtsnd_pcm_dev_set_params(struct virtio_pcm_substream *vss,
 		request->features |=
 			cpu_to_le32(1U << VIRTIO_SND_PCM_F_EVT_XRUNS);
 
-	return virtsnd_ctl_msg_send_sync(vss->snd, msg);
+	return virtsnd_pcm_send_sync(vss, msg);
+}
+
+/*
+ * NOMMU vmalloc storage cannot be pinned one page at a time. Keep the
+ * entire TX allocation alive after hw_free if the device still owns it.
+ */
+static int virtsnd_pcm_alloc_ring(struct snd_pcm_substream *substream,
+				  size_t bytes)
+{
+	struct snd_dma_buffer *buf;
+	int rc;
+
+	if (IS_ENABLED(CONFIG_MMU) || substream->stream != SNDRV_PCM_STREAM_PLAYBACK)
+		return snd_pcm_lib_malloc_pages(substream, bytes);
+
+	buf = substream->runtime->dma_buffer_p;
+	if (buf && buf->bytes >= bytes) {
+		substream->runtime->dma_bytes = bytes;
+		return 0;
+	}
+	if (buf) {
+		snd_pcm_set_runtime_buffer(substream, NULL);
+		snd_dma_free_pages(buf);
+		kfree(buf);
+	}
+	buf = kzalloc_obj(*buf);
+	if (!buf)
+		return -ENOMEM;
+	rc = snd_dma_alloc_dir_pages(SNDRV_DMA_TYPE_VMALLOC, NULL, DMA_TO_DEVICE,
+				     bytes, buf);
+	if (rc < 0) {
+		kfree(buf);
+		return rc;
+	}
+	snd_pcm_set_runtime_buffer(substream, buf);
+	substream->runtime->dma_bytes = bytes;
+	return 1;
+}
+
+static void virtsnd_pcm_free_ring(struct snd_pcm_substream *substream)
+{
+#ifndef CONFIG_MMU
+	if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK) {
+		struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+		struct snd_dma_buffer *buf = substream->runtime->dma_buffer_p;
+
+		if (!buf || atomic_read(&substream->mmap_count))
+			return;
+		snd_pcm_set_runtime_buffer(substream, NULL);
+		if (vss->msgs) {
+			vss->retired_buffer = buf;
+		} else {
+			snd_dma_free_pages(buf);
+			kfree(buf);
+		}
+		return;
+	}
+#endif
+	snd_pcm_lib_free_pages(substream);
 }
 
 /**
@@ -266,12 +604,13 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 	unsigned int msg_count;
 	size_t period_buffer_bytes;
 	bool stopped;
+	u64 epoch;
 	int rc;
 
-	virtsnd_pcm_close_ack(substream, false);
-
+	guard(mutex)(&vss->lifecycle_lock);
 	/* Fixed descriptors require whole-byte periods covering the buffer. */
-	if (check_mul_overflow((size_t)params_periods(hw_params),
+	if (params_periods(hw_params) < 2 ||
+	    check_mul_overflow((size_t)params_periods(hw_params),
 			       (size_t)params_period_bytes(hw_params),
 			       &period_buffer_bytes) ||
 	    period_buffer_bytes != params_buffer_bytes(hw_params) ||
@@ -279,6 +618,29 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 	     (u64)snd_pcm_format_physical_width(params_format(hw_params)) *
 	     params_channels(hw_params)) % 8)
 		return -EINVAL;
+	scoped_guard(spinlock_irqsave, &vss->lock)
+		epoch = vss->reset_epoch;
+	/* Drain the previous buffer before ALSA can replace its mapping. */
+	rc = virtsnd_pcm_control_settle(vss);
+	if (rc)
+		return rc;
+	rc = virtsnd_pcm_sync_stop_locked(substream);
+	if (rc)
+		return rc;
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		vss->prepared = false;
+	}
+
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			vss->runtime_active = false;
+			vss->xfer_enabled = false;
+		}
+		virtsnd_pcm_wait_capture_copy(vss);
+		cancel_delayed_work_sync(&vss->elapsed_period);
+	}
 
 	scoped_guard(spinlock_irqsave, &vss->lock) {
 		msg_count = vss->msg_count;
@@ -292,16 +654,23 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 	if (stopped) {
 		dev_err(&vdev->dev, "SID %u: stream release failed\n",
 			vss->sid);
-		scoped_guard(pcm_stream_lock_irqsave, substream)
-			snd_pcm_request_sync_stop(substream);
+		snd_pcm_request_sync_stop(substream);
 		return -EBADFD;
 	}
 
+	/* Core has already checked the geometry of a live OSS mapping. */
+	if (!atomic_read(&substream->mmap_count)) {
+		rc = virtsnd_pcm_alloc_ring(substream, params_buffer_bytes(hw_params));
+		if (rc < 0)
+			return rc;
+		substream->runtime->buffer_changed = rc > 0;
+	}
+
 	rc = virtsnd_pcm_dev_set_params(vss, params_buffer_bytes(hw_params),
 					params_period_bytes(hw_params),
 					params_channels(hw_params),
 					params_format(hw_params),
-					params_rate(hw_params));
+					params_rate(hw_params), epoch);
 	if (rc)
 		return rc;
 
@@ -311,8 +680,18 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 	 */
 	virtsnd_pcm_msg_free(vss);
 
-	return virtsnd_pcm_msg_alloc(vss, params_periods(hw_params),
-				     params_period_bytes(hw_params));
+	rc = virtsnd_pcm_msg_alloc(vss, params_periods(hw_params),
+				   params_period_bytes(hw_params));
+	if (!rc) {
+		guard(spinlock_irqsave)(&vss->lock);
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		vss->suspended = false;
+		if (vss->direction == SNDRV_PCM_STREAM_CAPTURE)
+			vss->runtime_active = true;
+	}
+
+	return rc;
 }
 
 /**
@@ -325,177 +704,463 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 static int virtsnd_pcm_hw_free(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	int rc;
+
+	guard(mutex)(&vss->lifecycle_lock);
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		vss->stopped |= vss->prepared;
+		vss->prepared = false;
+		vss->runtime_active = false;
+		vss->xfer_enabled = false;
+	}
+	virtsnd_pcm_wait_capture_copy(vss);
+	rc = virtsnd_pcm_sync_stop_locked(substream);
+	virtsnd_pcm_quiesce_period_work(vss);
 
-	virtsnd_pcm_close_ack(substream, false);
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			vss->hw_ptr = 0;
+			vss->capture_ready = 0;
+			vss->capture_copied_total = 0;
+			vss->capture_acked_total = 0;
+			vss->capture_pointer_seen_total = 0;
+			vss->capture_notified_periods = 0;
+			vss->capture_callback_snapshot = 0;
+			vss->capture_callback_snapshot_active = false;
+			vss->capture_boundary = 0;
+			vss->capture_free_running = false;
+		}
+	}
 
 	/* If the queue is flushed, we can safely free the messages here. */
 	if (!virtsnd_pcm_msg_pending_num(vss))
 		virtsnd_pcm_msg_free(vss);
 
-	return 0;
+	virtsnd_pcm_free_ring(substream);
+	return rc;
 }
 
 /**
- * virtsnd_pcm_prepare_device() - Prepare the PCM substream on the device.
+ * virtsnd_pcm_prepare_locked() - Prepare the PCM substream.
  * @substream: Kernel ALSA substream.
  *
  * Context: Process context.
  * Return: 0 on success, -errno on failure.
  */
-static int virtsnd_pcm_prepare_device(struct snd_pcm_substream *substream)
+static int virtsnd_pcm_prepare_locked(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
 	struct virtio_device *vdev = vss->snd->vdev;
-	struct virtio_snd_msg *msg;
-	bool stopped;
+	bool free_running;
 	int rc;
+	bool stopped;
+	bool suspended;
+	u64 epoch;
+
+	scoped_guard(pcm_stream_lock_irqsave, substream) {
+		/* The stream could have started since core's pre_prepare check. */
+		if (snd_pcm_running(substream))
+			return -EBUSY;
+		guard(spinlock_irqsave)(&vss->lock);
+		if (vss->resetting)
+			return -ECANCELED;
+		epoch = vss->reset_epoch;
+		vss->prepared = false;
+		vss->preparing = true;
+		vss->xfer_enabled = false;
+	}
+	virtsnd_pcm_quiesce_period_work(vss);
+	/* Teardown decisions below depend on the settled device state. */
+	rc = virtsnd_pcm_control_settle(vss);
+	if (rc) {
+		snd_pcm_request_sync_stop(substream);
+		return rc;
+	}
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		stopped = vss->stopped || vss->release_required || vss->msg_count;
+	}
+	if (stopped) {
+		rc = virtsnd_pcm_sync_stop_locked(substream);
+		if (rc)
+			return rc;
+	}
+	scoped_guard(pcm_stream_lock_irqsave, substream) {
+		guard(spinlock_irqsave)(&vss->lock);
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		suspended = vss->suspended;
+	}
 
 	scoped_guard(spinlock_irqsave, &vss->lock)
 		stopped = vss->stopped;
 	if (stopped) {
 		dev_err(&vdev->dev, "SID %u: stream release failed\n",
 			vss->sid);
-		scoped_guard(pcm_stream_lock_irqsave, substream)
-			snd_pcm_request_sync_stop(substream);
+		snd_pcm_request_sync_stop(substream);
 		return -EBADFD;
 	}
 
-	if (!vss->suspended) {
+	if (!suspended) {
 		if (virtsnd_pcm_msg_pending_num(vss)) {
 			dev_err(&vdev->dev, "SID %u: invalid I/O queue state\n",
 				vss->sid);
 			return -EBADFD;
 		}
 
-		vss->buffer_bytes = snd_pcm_lib_buffer_bytes(substream);
-		vss->hw_ptr = 0;
 	} else {
 		struct snd_pcm_runtime *runtime = substream->runtime;
 		unsigned int buffer_bytes = snd_pcm_lib_buffer_bytes(substream);
 		unsigned int period_bytes = snd_pcm_lib_period_bytes(substream);
 
 		rc = virtsnd_pcm_dev_set_params(vss, buffer_bytes, period_bytes,
-						 runtime->channels,
-						 runtime->format, runtime->rate);
+						runtime->channels,
+						runtime->format, runtime->rate, epoch);
 		if (rc)
 			return rc;
 	}
 
-	vss->suspended = false;
-	vss->msg_count = 0;
-	virtsnd_pcm_msg_reset(vss);
-
-	memset(&vss->pcm_indirect, 0, sizeof(vss->pcm_indirect));
-	vss->pcm_indirect.sw_buffer_size =
-		vss->pcm_indirect.hw_buffer_size =
-		snd_pcm_lib_buffer_bytes(substream);
-
-	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_PREPARE,
-					GFP_KERNEL);
-	if (!msg)
-		return -ENOMEM;
-
-	rc = virtsnd_ctl_msg_send_sync(vss->snd, msg);
-	if (rc)
+	rc = virtsnd_pcm_dev_prepare(vss, epoch);
+	if (rc) {
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (vss->reset_epoch == epoch && !vss->resetting) {
+				vss->xfer_xrun = true;
+				vss->stopped = true;
+			}
+		}
 		return rc;
+	}
 
-	scoped_guard(spinlock_irqsave, &vss->lock) {
-		vss->xfer_xrun = false;
+	scoped_guard(pcm_stream_lock_irqsave, substream) {
+		guard(spinlock_irqsave)(&vss->lock);
+		if (epoch != vss->reset_epoch || vss->resetting)
+			return -ECANCELED;
 		vss->release_required = true;
+		vss->buffer_bytes = snd_pcm_lib_buffer_bytes(substream);
+		vss->hw_ptr = 0;
+		vss->suspended = false;
+		vss->msg_count = 0;
+		virtsnd_pcm_msg_reset(vss);
+		memset(&vss->pcm_indirect, 0, sizeof(vss->pcm_indirect));
+		vss->pcm_indirect.sw_buffer_size = vss->buffer_bytes;
+		vss->pcm_indirect.hw_buffer_size = vss->buffer_bytes;
+		if (vss->direction == SNDRV_PCM_STREAM_PLAYBACK) {
+			vss->playback_pending_bytes = 0;
+			vss->playback_period_pending = false;
+			vss->playback_latency_bytes = 0;
+			substream->runtime->delay = 0;
+		}
+		if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+			vss->capture_boundary = substream->runtime->boundary;
+			rc = virtsnd_pcm_capture_refresh_mode_locked(vss,
+							     &free_running);
+			if (rc) {
+				vss->xfer_xrun = true;
+				vss->stopped = true;
+				return rc;
+			}
+		}
+		vss->prepared = true;
+		vss->stopped = false;
+		vss->xfer_xrun = false;
 	}
-	return 0;
+
+	return rc;
 }
 
 static int virtsnd_pcm_prepare(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+
 	int rc;
 
-	virtsnd_pcm_close_ack(substream, true);
-	rc = virtsnd_pcm_prepare_device(substream);
+	guard(mutex)(&vss->lifecycle_lock);
+	rc = virtsnd_pcm_prepare_locked(substream);
+	/* The core holds the group buffer-access gates through prepare. */
 	scoped_guard(spinlock_irqsave, &vss->lock) {
-		vss->prepared = !rc;
+		if (!vss->preparing)
+			return rc;
 		vss->preparing = false;
+		if (rc) {
+			vss->prepared = false;
+			vss->xfer_enabled = false;
+		}
+	}
+	if (!rc && vss->period_work_quiesced) {
+		enable_delayed_work(&vss->elapsed_period);
+		vss->period_work_quiesced = false;
 	}
 	return rc;
 }
 
-/**
- * virtsnd_pcm_trigger() - Process command for the PCM substream.
- * @substream: Kernel ALSA substream.
- * @command: Substream command (SNDRV_PCM_TRIGGER_XXX).
- *
- * Context: Any context. Takes and releases the VirtIO substream spinlock.
- *          May take and release the tx/rx queue spinlock.
- * Return: 0 on success, -errno on failure.
- */
-static int virtsnd_pcm_trigger(struct snd_pcm_substream *substream, int command)
+static int virtsnd_pcm_stop_device(struct virtio_pcm_substream *vss, u64 epoch)
 {
-	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
-	struct virtio_snd *snd = vss->snd;
-	struct virtio_snd_queue *queue;
 	struct virtio_snd_msg *msg;
-	int rc = 0;
+	int rc;
 
-	switch (command) {
-	case SNDRV_PCM_TRIGGER_START:
-	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
-		queue = virtsnd_pcm_queue(vss);
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		if (vss->control_uncertain)
+			return -EIO;
+		if (!vss->device_running)
+			return 0;
+	}
+	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_STOP,
+					GFP_KERNEL, epoch);
+	if (!msg)
+		return -ENOMEM;
+	rc = virtsnd_pcm_send_sync(vss, msg);
+	if (rc)
+		return rc;
+	guard(spinlock_irqsave)(&vss->lock);
+	if (vss->resetting || vss->reset_epoch != epoch)
+		return -ECANCELED;
+	vss->device_running = false;
+	return 0;
+}
 
-		scoped_guard(spinlock_irqsave, &queue->lock) {
-			guard(spinlock)(&vss->lock);
-			if (vss->preparing || !vss->prepared)
-				return -EBADFD;
-			if (vss->stopped) {
-				snd_pcm_request_sync_stop(substream);
-				return -EBADFD;
+static int virtsnd_pcm_start_queue_check_locked(struct virtio_pcm_substream *vss,
+						u64 epoch)
+{
+	lockdep_assert_held(&vss->lock);
+	if (vss->resetting || vss->reset_epoch != epoch)
+		return -ECANCELED;
+	if (vss->preparing)
+		return -EBADFD;
+	if (vss->stopped || !vss->prepared || vss->xfer_xrun)
+		return vss->xfer_xrun ? -EPIPE : -EBADFD;
+	if (vss->control_uncertain)
+		return -EIO;
+	return 0;
+}
+
+static int virtsnd_pcm_start_queue_activate_locked(
+	struct virtio_pcm_substream *vss)
+{
+	int rc = 0;
+
+	lockdep_assert_held(&vss->lock);
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE)
+		rc = vss->runtime_active ? virtsnd_pcm_capture_send(vss) : -EBADFD;
+	if (!rc)
+		vss->xfer_enabled = true;
+	return rc;
+}
+
+static int virtsnd_pcm_start_queue(struct virtio_pcm_substream *vss, u64 epoch)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	int rc;
+
+	guard(spinlock_irqsave)(&queue->lock);
+	guard(spinlock)(&vss->lock);
+	rc = virtsnd_pcm_start_queue_check_locked(vss, epoch);
+	return rc ? rc : virtsnd_pcm_start_queue_activate_locked(vss);
+}
+
+static int virtsnd_pcm_start_queue_rollback(struct virtio_pcm_substream *vss,
+					    u64 epoch,
+					    bool capture_stopping,
+					    u64 capture_quiet_sequence)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	int rc;
+
+	guard(spinlock_irqsave)(&queue->lock);
+	guard(spinlock)(&vss->lock);
+	if (!vss->device_running)
+		return -EIO;
+	rc = virtsnd_pcm_start_queue_check_locked(vss, epoch);
+	if (rc)
+		return rc;
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+		vss->capture_stopping = capture_stopping;
+		vss->capture_quiet_sequence = capture_quiet_sequence;
+	}
+	return virtsnd_pcm_start_queue_activate_locked(vss);
+}
+
+/**
+ * virtsnd_pcm_trigger_inner() - Process command for the PCM substream.
+ * @substream: Kernel ALSA substream.
+ * @command: Substream command (SNDRV_PCM_TRIGGER_XXX).
+ *
+ * Context: Any context. Takes and releases the VirtIO substream spinlock.
+ *          May take and release the tx/rx queue spinlock.
+ * Return: 0 on success, -errno on failure.
+ */
+static int virtsnd_pcm_trigger_inner(struct snd_pcm_substream *substream,
+				     int command)
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct virtio_snd_msg *msg;
+	int rc = 0;
+	bool running;
+	bool capture_stopping = false;
+	u64 capture_quiet_sequence = 0;
+
+	u64 epoch;
+
+	scoped_guard(spinlock_irqsave, &vss->lock)
+		epoch = vss->reset_epoch;
+
+	switch (command) {
+	case SNDRV_PCM_TRIGGER_START:
+	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			running = vss->device_running;
+			if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+				vss->capture_stopping = false;
+				if (command == SNDRV_PCM_TRIGGER_PAUSE_RELEASE &&
+				    !running) {
+					vss->capture_started = false;
+					vss->capture_empty = 0;
+				}
 			}
-			if (vss->direction == SNDRV_PCM_STREAM_CAPTURE)
-				rc = virtsnd_pcm_msg_send(vss, 0, vss->buffer_bytes);
-			if (!rc)
-				vss->xfer_enabled = true;
 		}
+		/* Preserve queued requests and unread RX data across native pause. */
+		rc = virtsnd_pcm_start_queue(vss, epoch);
 		if (rc) {
-			virtsnd_pcm_start_failed(vss);
+			virtsnd_pcm_trigger_failed(vss, epoch);
 			return rc;
 		}
 
+		if (running) {
+			if (vss->direction == SNDRV_PCM_STREAM_CAPTURE ||
+			    virtsnd_pcm_playback_progress_pending(vss))
+				virtsnd_pcm_schedule_period_elapsed(vss);
+			return 0;
+		}
+
 		msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_START,
-						GFP_KERNEL);
+						GFP_KERNEL, epoch);
 		if (!msg) {
-			virtsnd_pcm_start_failed(vss);
+			virtsnd_pcm_trigger_failed(vss, epoch);
 			return -ENOMEM;
 		}
 
-		rc = virtsnd_ctl_msg_send_sync(snd, msg);
-		if (rc)
-			virtsnd_pcm_start_failed(vss);
+		rc = virtsnd_pcm_send_sync(vss, msg);
+		if (rc && rc != -ECANCELED)
+			virtsnd_pcm_trigger_failed(vss, epoch);
 
+		if (!rc) {
+			guard(spinlock_irqsave)(&vss->lock);
+			if (vss->resetting || vss->reset_epoch != epoch)
+				return -ECANCELED;
+			vss->device_running = true;
+		}
+		if (!rc && (vss->direction == SNDRV_PCM_STREAM_CAPTURE ||
+			    virtsnd_pcm_playback_progress_pending(vss)))
+			virtsnd_pcm_schedule_period_elapsed(vss);
 		return rc;
 	case SNDRV_PCM_TRIGGER_SUSPEND:
-		vss->suspended = true;
+		scoped_guard(spinlock_irqsave, &vss->lock)
+			vss->suspended = true;
 		fallthrough;
 	case SNDRV_PCM_TRIGGER_STOP:
 	case SNDRV_PCM_TRIGGER_PAUSE_PUSH:
 		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (!vss->prepared)
+				return 0;
 			if (command != SNDRV_PCM_TRIGGER_PAUSE_PUSH)
 				vss->stopped = true;
+			if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+				capture_stopping = vss->capture_stopping;
+				capture_quiet_sequence = vss->capture_quiet_sequence;
+				vss->capture_stopping = true;
+				vss->capture_quiet_sequence =
+					vss->capture_submit_sequence;
+			}
 			vss->xfer_enabled = false;
+			if (!vss->device_running)
+				return 0;
 		}
 
-		msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_STOP,
-						GFP_KERNEL);
-		if (!msg)
-			return -ENOMEM;
+		rc = virtsnd_pcm_stop_device(vss, epoch);
+		if (rc && command != SNDRV_PCM_TRIGGER_PAUSE_PUSH) {
+			guard(spinlock_irqsave)(&vss->lock);
 
-		return virtsnd_ctl_msg_send_sync(snd, msg);
+			if (vss->reset_epoch == epoch && !vss->resetting) {
+				vss->xfer_xrun = true;
+				snd_pcm_request_sync_stop(substream);
+				if (vss->direction == SNDRV_PCM_STREAM_CAPTURE)
+					virtsnd_pcm_schedule_period_elapsed(vss);
+			}
+		}
+		if (rc && command == SNDRV_PCM_TRIGGER_PAUSE_PUSH) {
+			if (substream->runtime->state != SNDRV_PCM_STATE_RUNNING) {
+				/* Failed resume rollback must leave a paused queue closed. */
+				virtsnd_pcm_trigger_failed(vss, epoch);
+			} else if (virtsnd_pcm_start_queue_rollback(vss, epoch,
+									capture_stopping,
+									capture_quiet_sequence)) {
+				virtsnd_pcm_trigger_failed(vss, epoch);
+			} else if (vss->direction == SNDRV_PCM_STREAM_CAPTURE ||
+				   virtsnd_pcm_playback_progress_pending(vss)) {
+				virtsnd_pcm_schedule_period_elapsed(vss);
+			}
+		}
+		return rc;
 	default:
 		return -EINVAL;
 	}
 }
 
+static int virtsnd_pcm_trigger_admission(struct virtio_pcm_substream *vss)
+{
+	int rc = 0;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting)
+			rc = -ECANCELED;
+		else if (vss->preparing)
+			rc = -EBADFD;
+	}
+
+	return rc;
+}
+
 /**
- * virtsnd_pcm_sync_stop() - Synchronous PCM substream stop.
+ * virtsnd_pcm_trigger() - Defer a paused XRUN until linked resume completes.
+ * @substream: Kernel ALSA substream.
+ * @command: Substream command (SNDRV_PCM_TRIGGER_XXX).
+ *
+ * Context: Called with the PCM stream and linked-group locks held.
+ * Return: 0 on success, -errno on failure.
+ */
+static int virtsnd_pcm_trigger(struct snd_pcm_substream *substream, int command)
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	u64 epoch;
+	int rc;
+
+	scoped_guard(spinlock_irqsave, &vss->lock)
+		epoch = vss->reset_epoch;
+	/* prepare drops the stream lock while waiting for control replies. */
+	rc = virtsnd_pcm_trigger_admission(vss);
+	if (rc)
+		return rc;
+
+	if (command == SNDRV_PCM_TRIGGER_PAUSE_RELEASE &&
+	    virtsnd_pcm_defer_resume_xrun(vss, epoch)) {
+		return 0;
+	}
+
+	rc = virtsnd_pcm_trigger_inner(substream, command);
+	if (!rc && command == SNDRV_PCM_TRIGGER_PAUSE_PUSH)
+		snd_pcm_request_sync_stop(substream);
+	if (command == SNDRV_PCM_TRIGGER_PAUSE_RELEASE &&
+	    (rc == 0 || rc == -EPIPE) &&
+	    virtsnd_pcm_defer_resume_xrun(vss, epoch))
+		rc = 0;
+
+	return rc;
+}
+
+/**
+ * virtsnd_pcm_release_locked() - Retire the closed PCM generation.
  * @substream: Kernel ALSA substream.
  *
  * The function can be called both from the upper level or from the driver
@@ -504,43 +1169,63 @@ static int virtsnd_pcm_trigger(struct snd_pcm_substream *substream, int command)
  * Context: Process context. Takes and releases the VirtIO substream spinlock.
  * Return: 0 on success, -errno on failure.
  */
-static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream)
+static int virtsnd_pcm_release_locked(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
 	struct virtio_snd *snd = vss->snd;
 	struct virtio_snd_msg *msg;
-	unsigned int js = msecs_to_jiffies(virtsnd_msg_timeout_ms);
+	unsigned long js = virtsnd_control_timeout();
 	bool need_release;
+	long waited;
 	int rc;
+	u64 epoch;
 
-	virtsnd_pcm_block_ack(substream);
+	lockdep_assert_held(&vss->lifecycle_lock);
+	/* Keep late RX completions from requeuing work after cancellation. */
+	virtsnd_pcm_quiesce_period_work(vss);
 
 	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting)
+			return -ECANCELED;
+		epoch = vss->reset_epoch;
 		vss->xfer_enabled = false;
 		need_release = vss->release_required;
 		if (need_release)
 			vss->stopped = true;
+		if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+			vss->capture_stopping = true;
+			vss->capture_quiet_sequence =
+				vss->capture_submit_sequence;
+		}
+	}
+	/* A rejected STOP leaves the device running and must precede RELEASE. */
+	rc = virtsnd_pcm_stop_device(vss, epoch);
+	if (rc) {
+		snd_pcm_request_sync_stop(substream);
+		return rc;
 	}
-	cancel_work_sync(&vss->elapsed_period);
 
 	if (need_release) {
 		msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_RELEASE,
-						GFP_KERNEL);
+						GFP_KERNEL, epoch);
 		if (!msg) {
-			scoped_guard(pcm_stream_lock_irqsave, substream)
-				snd_pcm_request_sync_stop(substream);
+			snd_pcm_request_sync_stop(substream);
 			return -ENOMEM;
 		}
 
-		rc = virtsnd_ctl_msg_send_sync(snd, msg);
+		rc = virtsnd_pcm_send_sync(vss, msg);
 		if (rc) {
-			scoped_guard(pcm_stream_lock_irqsave, substream)
-				snd_pcm_request_sync_stop(substream);
+			snd_pcm_request_sync_stop(substream);
 			return rc;
 		}
 
-		scoped_guard(spinlock_irqsave, &vss->lock)
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (vss->resetting || vss->reset_epoch != epoch)
+				return -ECANCELED;
 			vss->release_required = false;
+			vss->device_running = false;
+			vss->prepared = false;
+		}
 	}
 
 	/*
@@ -549,24 +1234,68 @@ static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream)
 	 * Thus, we consider the absence of I/O messages in the queue as an
 	 * indication that the substream has been released.
 	 */
-	rc = wait_event_interruptible_timeout(vss->msg_empty,
-					      !virtsnd_pcm_msg_pending_num(vss),
-					      js);
-	if (rc <= 0) {
+	waited = virtsnd_pcm_wait_empty(vss, js);
+	if (waited <= 0) {
 		dev_warn(&snd->vdev->dev, "SID %u: failed to flush I/O queue\n",
 			 vss->sid);
-		scoped_guard(pcm_stream_lock_irqsave, substream)
-			snd_pcm_request_sync_stop(substream);
+		snd_pcm_request_sync_stop(substream);
 
-		return !rc ? -ETIMEDOUT : rc;
+		return waited ? (int)waited : -ETIMEDOUT;
 	}
 
-	scoped_guard(spinlock_irqsave, &vss->lock)
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		vss->prepared = false;
 		vss->stopped = false;
+	}
 
 	return 0;
 }
 
+/* Keep ACK closed while settling control and releasing the device. */
+static int virtsnd_pcm_sync_stop_locked(struct snd_pcm_substream *substream)
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	bool preparing;
+	int rc;
+
+	lockdep_assert_held(&vss->lifecycle_lock);
+	scoped_guard(pcm_stream_lock_irqsave, substream) {
+		guard(spinlock_irqsave)(&vss->lock);
+		if (vss->resetting)
+			return -ECANCELED;
+		/* Close and disconnect can hold the PCM open mutex here. */
+		if (vss->control_uncertain) {
+			snd_pcm_request_sync_stop(substream);
+			/* -EAGAIN would put a blocking open on pcm->open_wait. */
+			return time_before64(get_jiffies_64(), vss->control_deadline) ?
+				-EBUSY : -EIO;
+		}
+		preparing = vss->preparing;
+		vss->preparing = true;
+		vss->prepared = false;
+		vss->xfer_enabled = false;
+	}
+	virtsnd_pcm_quiesce_period_work(vss);
+	rc = virtsnd_pcm_release_locked(substream);
+	if (rc)
+		snd_pcm_request_sync_stop(substream);
+	scoped_guard(pcm_stream_lock_irqsave, substream) {
+		guard(spinlock_irqsave)(&vss->lock);
+		vss->preparing = preparing;
+	}
+	return rc;
+}
+
+static snd_pcm_uframes_t
+virtsnd_pcm_cached_pointer(struct snd_pcm_runtime *runtime)
+{
+	if (!runtime->buffer_size)
+		return 0;
+	return runtime->status->hw_ptr % runtime->buffer_size;
+}
+
 /**
  * virtsnd_pcm_pb_pointer() - Get the current hardware position for the PCM
  *                         substream for playback.
@@ -580,18 +1309,83 @@ static snd_pcm_uframes_t
 virtsnd_pcm_pb_pointer(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
+	snd_pcm_uframes_t position;
 	size_t hw_ptr;
+	bool paused_pointer = false;
+	bool defer_work = false;
+	bool full_ring = false;
 
 	scoped_guard(spinlock_irqsave, &vss->lock) {
-		if (vss->xfer_xrun)
+		if (runtime->state == SNDRV_PCM_STATE_PAUSED) {
+			if (vss->xfer_xrun) {
+				virtsnd_pcm_defer_paused_xrun(vss);
+				defer_work = true;
+			}
+			paused_pointer = !vss->prepared || vss->preparing ||
+					 vss->xfer_xrun;
+		} else if (!vss->prepared || vss->preparing || vss->xfer_xrun) {
 			return SNDRV_PCM_POS_XRUN;
-
-		hw_ptr = vss->hw_ptr;
+		}
+		if (!paused_pointer) {
+			struct snd_pcm_indirect *rec = &vss->pcm_indirect;
+			size_t bytes = vss->playback_pending_bytes;
+
+			if (rec->hw_ready < 0 || bytes > (size_t)rec->hw_ready)
+				return SNDRV_PCM_POS_XRUN;
+			/*
+			 * A ring offset cannot represent one full lap. Publish
+			 * all but the last period now and report that period at
+			 * the next observation, without limiting the TX queue.
+			 */
+			full_ring = bytes == vss->buffer_bytes;
+			/* RESET discards pending progress and retains the ring offset. */
+			if (full_ring &&
+			    READ_ONCE(vss->indirect_reset_owner) == current)
+				return bytes_to_frames(runtime, rec->sw_io);
+			if (full_ring)
+				bytes -= snd_pcm_lib_period_bytes(substream);
+			vss->playback_pending_bytes -= bytes;
+			/* Consume IRQs covered by this worker's pointer sample. */
+			if (vss->playback_notifying && bytes)
+				vss->playback_period_pending = false;
+			hw_ptr = rec->hw_io + bytes;
+			if (hw_ptr >= vss->buffer_bytes)
+				hw_ptr -= vss->buffer_bytes;
+		}
+		runtime->delay = bytes_to_frames(runtime, vss->playback_latency_bytes);
+	}
+	if (paused_pointer) {
+		if (defer_work)
+			virtsnd_pcm_schedule_period_elapsed(vss);
+		return virtsnd_pcm_cached_pointer(runtime);
 	}
 
-	return snd_pcm_indirect_playback_pointer(substream,
-		&vss->pcm_indirect,
-		hw_ptr);
+	vss->playback_pointer_active = true;
+	position = snd_pcm_indirect_playback_pointer(substream,
+						     &vss->pcm_indirect, hw_ptr);
+	vss->playback_pointer_active = false;
+	if (full_ring && position != SNDRV_PCM_POS_XRUN)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+	return position;
+}
+
+/* Caller holds vss->lock. */
+static void virtsnd_pcm_capture_reset_pointer_locked(
+	struct virtio_pcm_substream *vss, struct snd_pcm_substream *substream,
+	u64 total)
+{
+	size_t period;
+
+	if (!vss->capture_reset_observing)
+		return;
+
+	virtsnd_pcm_capture_discard_completed(vss);
+
+	period = snd_pcm_lib_period_bytes(substream);
+	vss->capture_acked_total = total;
+	vss->capture_ready = 0;
+	vss->capture_notified_periods = period ? div64_ul(total, period) : 0;
 }
 
 /**
@@ -607,18 +1401,80 @@ static snd_pcm_uframes_t
 virtsnd_pcm_cp_pointer(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
-	size_t hw_ptr;
+	struct snd_pcm_runtime *runtime = substream->runtime;
+	size_t hw_ptr = 0;
+	u64 total;
+	bool free_running;
+	bool xrun = false;
+	bool paused = runtime->state == SNDRV_PCM_STATE_PAUSED;
+	bool paused_pointer = false;
+	bool defer_work = false;
 
 	scoped_guard(spinlock_irqsave, &vss->lock) {
-		if (vss->xfer_xrun)
-			return SNDRV_PCM_POS_XRUN;
-
-		hw_ptr = vss->hw_ptr;
+		if (paused) {
+			if (vss->xfer_xrun) {
+				virtsnd_pcm_defer_paused_xrun(vss);
+				defer_work = true;
+			}
+			paused_pointer = !vss->runtime_active || vss->preparing ||
+				vss->suspended ||
+				!vss->prepared ||
+				vss->xfer_xrun;
+		} else {
+			if (!vss->runtime_active || vss->preparing || vss->suspended ||
+				    !vss->prepared)
+				return SNDRV_PCM_POS_XRUN;
+		}
+		if (!paused_pointer) {
+			xrun = vss->xfer_xrun;
+			if (!xrun &&
+			    virtsnd_pcm_capture_refresh_mode_locked(vss, &free_running))
+				xrun = true;
+			if (!xrun && !virtsnd_pcm_capture_counters_valid(vss))
+				xrun = true;
+			if (!xrun) {
+				total = vss->capture_callback_snapshot_active ?
+					vss->capture_callback_snapshot :
+					vss->capture_copied_total;
+				if (total < vss->capture_pointer_seen_total ||
+				    total - vss->capture_pointer_seen_total >
+					vss->buffer_bytes) {
+					xrun = true;
+				} else {
+					/*
+					 * A full ring has the old offset. Report its last
+					 * period on the next observation, unless RESET owns
+					 * this snapshot and will discard it.
+					 */
+					if (total - vss->capture_pointer_seen_total ==
+					    vss->buffer_bytes && !vss->capture_reset_observing) {
+						total -= snd_pcm_lib_period_bytes(substream);
+						defer_work = true;
+					}
+					vss->capture_pointer_seen_total = total;
+					hw_ptr = virtsnd_pcm_ring_offset(
+						total, vss->buffer_bytes);
+					virtsnd_pcm_capture_reset_pointer_locked(
+						vss, substream, total);
+				}
+			}
+			if (xrun) {
+				vss->xfer_xrun = true;
+				if (paused) {
+					virtsnd_pcm_defer_paused_xrun(vss);
+					paused_pointer = true;
+					defer_work = true;
+				} else {
+					return SNDRV_PCM_POS_XRUN;
+				}
+			}
+		}
 	}
-
-	return snd_pcm_indirect_capture_pointer(substream,
-		&vss->pcm_indirect,
-		hw_ptr);
+	if (defer_work)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+	if (paused_pointer)
+		return virtsnd_pcm_cached_pointer(runtime);
+	return bytes_to_frames(runtime, hw_ptr);
 }
 
 struct virtsnd_pcm_transfer {
@@ -629,9 +1485,9 @@ struct virtsnd_pcm_transfer {
 /* Caller holds @vss->lock and the PCM stream lock. */
 static int virtsnd_pcm_playback_ack_validate(struct virtio_pcm_substream *vss,
 					     struct snd_pcm_runtime *runtime,
-					     const struct snd_pcm_indirect *rec)
+					     const struct snd_pcm_indirect *rec,
+					     snd_pcm_uframes_t appl_ptr)
 {
-	snd_pcm_uframes_t appl_ptr;
 	snd_pcm_uframes_t appl_diff;
 	snd_pcm_uframes_t signed_max;
 	snd_pcm_uframes_t back;
@@ -645,7 +1501,7 @@ static int virtsnd_pcm_playback_ack_validate(struct virtio_pcm_substream *vss,
 	unsigned int hw_queue_size;
 
 	if (!runtime->control || !runtime->boundary ||
-	    runtime->control->appl_ptr >= runtime->boundary ||
+	    appl_ptr >= runtime->boundary ||
 	    rec->appl_ptr >= runtime->boundary)
 		return -EPIPE;
 
@@ -660,7 +1516,6 @@ static int virtsnd_pcm_playback_ack_validate(struct virtio_pcm_substream *vss,
 		return -EPIPE;
 
 	/* Match the indirect helper's appl_ptr boundary-wrap calculation. */
-	appl_ptr = runtime->control->appl_ptr;
 	if (appl_ptr >= rec->appl_ptr) {
 		appl_diff = appl_ptr - rec->appl_ptr;
 	} else {
@@ -738,104 +1593,444 @@ static void virtsnd_pcm_transfer_failed(struct virtio_pcm_substream *vss)
 	snd_pcm_request_sync_stop(vss->substream);
 }
 
-/* The caller holds the PCM lock, also used by DROP and state transitions. */
-static int virtsnd_pcm_ack_state(struct snd_pcm_substream *substream)
+/* Caller holds vss->lock; a paused ACK must not trigger linked XRUN. */
+static int virtsnd_pcm_ack_xrun_locked(struct virtio_pcm_substream *vss,
+				       struct snd_pcm_runtime *runtime)
 {
-	switch (substream->runtime->state) {
-	case SNDRV_PCM_STATE_XRUN:
-		/* The member is already XRUN; avoid stopping its linked group twice. */
-		return -EBADFD;
-	case SNDRV_PCM_STATE_PREPARED:
-	case SNDRV_PCM_STATE_RUNNING:
-	case SNDRV_PCM_STATE_PAUSED:
-	case SNDRV_PCM_STATE_DRAINING:
-		if (atomic_read(&substream->runtime->buffer_accessing) < 0)
-			return -EBADFD;
-		return 0;
-	default:
+	vss->xfer_xrun = true;
+	if (runtime->state == SNDRV_PCM_STATE_PAUSED) {
+		vss->xfer_enabled = false;
+		snd_pcm_request_sync_stop(vss->substream);
+		virtsnd_pcm_schedule_period_elapsed(vss);
 		return -EBADFD;
 	}
+	return -EPIPE;
 }
 
-static int virtsnd_pcm_pb_ack(struct snd_pcm_substream *substream)
+static int virtsnd_pcm_pb_ack_locked(struct snd_pcm_substream *substream,
+				     snd_pcm_uframes_t appl_ptr)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
 	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
 	struct virtsnd_pcm_transfer transfer = {};
+	bool paused;
 	int rc;
 
-	rc = virtsnd_pcm_ack_state(substream);
-	if (rc)
-		return rc;
-
 	scoped_guard(spinlock_irqsave, &queue->lock) {
 		guard(spinlock)(&vss->lock);
-		if (vss->preparing || !vss->prepared)
+		paused = runtime->state == SNDRV_PCM_STATE_PAUSED;
+		if (vss->preparing)
 			return -EBADFD;
-		if (vss->stopped)
+		/* A latched XRUN must not re-arm sync_stop once teardown began. */
+		if (vss->stopped && vss->xfer_xrun)
 			return -EBADFD;
 		if (vss->xfer_xrun) {
-			rc = -EPIPE;
+			rc = virtsnd_pcm_ack_xrun_locked(vss, runtime);
 		} else {
+			if (!vss->prepared || vss->stopped)
+				return -EBADFD;
 			transfer.indirect = vss->pcm_indirect;
-			rc = virtsnd_pcm_playback_ack_validate(vss,
-							       substream->runtime,
-							       &transfer.indirect);
-			if (rc == -EBADFD ||
-			    (rc && substream->runtime->state ==
-			     SNDRV_PCM_STATE_PAUSED))
+			rc = virtsnd_pcm_playback_ack_validate(vss, runtime,
+							       &transfer.indirect, appl_ptr);
+			if (rc == -EBADFD)
 				return -EBADFD;
 			if (!rc)
-				rc = snd_pcm_indirect_playback_transfer(substream,
-							       &transfer.indirect,
-							       virtsnd_pcm_trans_copy);
-			if (!rc)
-				rc = transfer.error;
+				rc = snd_pcm_indirect_playback_transfer_appl_ptr(
+					substream, &transfer.indirect,
+					virtsnd_pcm_trans_copy, appl_ptr);
 		}
-		if (rc)
-			virtsnd_pcm_transfer_failed(vss);
-		else
+		if (!rc)
+			rc = transfer.error;
+		if (rc) {
+			if (paused)
+				rc = virtsnd_pcm_ack_xrun_locked(vss, runtime);
+			else
+				virtsnd_pcm_transfer_failed(vss);
+		} else {
 			vss->pcm_indirect = transfer.indirect;
+		}
 	}
 	if (rc) {
 		dev_err(&vss->snd->vdev->dev,
 			"SID %u: playback ACK transfer failed: %d\n",
 			vss->sid, rc);
+		/* ALSA treats -EPIPE as an XRUN in ACK and pointer paths. */
+		return paused ? -EBADFD : -EPIPE;
+	}
+
+	return 0;
+}
+
+/* The caller holds the PCM lock, also used by DROP and state transitions. */
+static int virtsnd_pcm_ack_state(struct snd_pcm_substream *substream)
+{
+	switch (substream->runtime->state) {
+	case SNDRV_PCM_STATE_XRUN:
 		return -EPIPE;
+	case SNDRV_PCM_STATE_SUSPENDED:
+		return -ESTRPIPE;
+	case SNDRV_PCM_STATE_PREPARED:
+	case SNDRV_PCM_STATE_RUNNING:
+	case SNDRV_PCM_STATE_PAUSED:
+	case SNDRV_PCM_STATE_DRAINING:
+		return 0;
+	default:
+		return -EBADFD;
+	}
+}
+
+/* The PCM lock serializes ACK with prepare's accounting reset. */
+static int virtsnd_pcm_pb_ack(struct snd_pcm_substream *substream)
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
+	snd_pcm_uframes_t appl_ptr;
+	int rc;
+
+	rc = virtsnd_pcm_ack_state(substream);
+	if (rc)
+		return rc;
+	if (snd_pcm_buffer_access_blocked(runtime)) {
+		struct task_struct *reset_owner =
+			READ_ONCE(vss->indirect_reset_owner);
+
+		/* A linked XRUN can briefly release the RESET thread's PCM lock. */
+		if (reset_owner)
+			return reset_owner == current &&
+				vss->playback_pointer_active ? 0 : -EBADFD;
+		if (!vss->playback_pointer_active)
+			return -EBADFD;
+		/*
+		 * Pointer accounting already consumed completed hardware bytes.
+		 * Refill committed data without admitting a new application
+		 * pointer while a buffer operation has closed ACK admission.
+		 */
+		appl_ptr = vss->pcm_indirect.appl_ptr;
+	} else if (runtime->control) {
+		appl_ptr = READ_ONCE(runtime->control->appl_ptr);
+	} else {
+		appl_ptr = 0;
+	}
+	return virtsnd_pcm_pb_ack_locked(substream, appl_ptr);
+}
+
+static int virtsnd_pcm_capture_ack(struct virtio_pcm_substream *vss,
+					  struct snd_pcm_runtime *runtime)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	int rc = 0;
+
+	/*
+	 * The RX callback holds the queue lock while draining completions.
+	 * Account ALSA's read under the substream lock alone so completions later
+	 * in that drain observe the newly released ring space.
+	 */
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		snd_pcm_uframes_t appl_ptr;
+		snd_pcm_uframes_t appl_diff;
+		snd_pcm_sframes_t diff;
+		size_t bytes;
+		u64 outstanding;
+		u64 next_acked_total;
+		bool free_running;
+
+		if (!vss->runtime_active || vss->preparing || !runtime || !runtime->control ||
+		    !runtime->dma_area || vss->suspended)
+			return -EBADFD;
+		/* Preserve DRAINING tails only when no transfer XRUN is latched. */
+		if (vss->stopped && vss->xfer_xrun)
+			return -EBADFD;
+		if (vss->xfer_xrun)
+			return virtsnd_pcm_ack_xrun_locked(vss, runtime);
+		if (!vss->prepared)
+			return -EBADFD;
+		if (vss->stopped && runtime->state != SNDRV_PCM_STATE_DRAINING)
+			return -EBADFD;
+		appl_ptr = runtime->control->appl_ptr;
+		diff = appl_ptr - vss->pcm_indirect.appl_ptr;
+		if (diff < -(snd_pcm_sframes_t)(runtime->boundary / 2))
+			diff += runtime->boundary;
+		if (diff < 0)
+			return virtsnd_pcm_ack_xrun_locked(vss, runtime);
+		appl_diff = diff;
+
+		if (!runtime->min_align)
+			return -EBADFD;
+		if (appl_diff > runtime->buffer_size)
+			return virtsnd_pcm_ack_xrun_locked(vss, runtime);
+		if (appl_diff % runtime->min_align)
+			return -EBADFD;
+		rc = virtsnd_pcm_capture_refresh_mode_locked(vss,
+							     &free_running);
+		if (rc || !virtsnd_pcm_capture_counters_valid(vss))
+			return virtsnd_pcm_ack_xrun_locked(vss, runtime);
+
+		/* ACK includes any subperiod tail already copied to the ring. */
+		bytes = frames_to_bytes(runtime, appl_diff);
+		outstanding = vss->capture_copied_total -
+			      vss->capture_acked_total;
+		if ((!free_running && bytes > vss->capture_ready) ||
+		    (free_running &&
+		     (bytes > vss->buffer_bytes || bytes > outstanding)) ||
+		    check_add_overflow(vss->capture_acked_total, (u64)bytes,
+				       &next_acked_total) ||
+		    next_acked_total > vss->capture_pointer_seen_total) {
+			return virtsnd_pcm_ack_xrun_locked(vss, runtime);
+		}
+
+		vss->capture_acked_total = next_acked_total;
+		if (!free_running)
+			vss->capture_ready -= bytes;
+		vss->pcm_indirect.appl_ptr += appl_diff;
+		if (vss->pcm_indirect.appl_ptr >= runtime->boundary)
+			vss->pcm_indirect.appl_ptr -= runtime->boundary;
+	}
+
+	/* Preserve the queue -> substream lock order while refilling requests. */
+	scoped_guard(spinlock_irqsave, &queue->lock) {
+		guard(spinlock)(&vss->lock);
+		if (vss->runtime_active && vss->xfer_enabled &&
+		    !vss->xfer_xrun) {
+			rc = virtsnd_pcm_capture_send(vss);
+			if (rc) {
+				vss->xfer_xrun = true;
+				if (runtime->state == SNDRV_PCM_STATE_PAUSED)
+					virtsnd_pcm_ack_xrun_locked(vss, runtime);
+				virtsnd_pcm_schedule_period_elapsed(vss);
+			}
+		}
 	}
 
+	if (rc)
+		dev_warn_ratelimited(&vss->snd->vdev->dev,
+				     "SID %u: failed to refill capture queue after ACK: %d\n",
+				     vss->sid, rc);
+
+	/* The ACK is committed; a refill failure is reported by the next XRUN. */
 	return 0;
 }
 
-static void virtsnd_pcm_legacy_capture_copy(struct snd_pcm_substream *substream,
-				   struct snd_pcm_indirect *rec, size_t bytes)
+static int virtsnd_pcm_cp_ack_locked(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	int rc = virtsnd_pcm_capture_ack(vss, substream->runtime);
 
-	virtsnd_pcm_msg_send(vss, rec->sw_data, bytes);
+	if (rc == -EPIPE) {
+		guard(spinlock_irqsave)(&vss->lock);
+		virtsnd_pcm_transfer_failed(vss);
+	}
+	return rc;
 }
 
+/* The core buffer-access gate covers every member during linked prepare. */
 static int virtsnd_pcm_cp_ack(struct snd_pcm_substream *substream)
+{
+	int rc;
+
+	rc = virtsnd_pcm_ack_state(substream);
+	if (rc)
+		return rc;
+	if (snd_pcm_buffer_access_blocked(substream->runtime))
+		return -EBADFD;
+	return virtsnd_pcm_cp_ack_locked(substream);
+}
+
+static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream)
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	bool teardown_pending;
+
+	guard(mutex)(&vss->lifecycle_lock);
+	scoped_guard(pcm_stream_lock_irqsave, substream) {
+		snd_pcm_state_t state = substream->runtime->state;
+
+		/*
+		 * Trigger holds the PCM lock through its control requests. Wait
+		 * for it, then leave a replacement active generation alone.
+		 * lifecycle_lock keeps prepare from replacing an inactive one
+		 * until sync_stop_locked has finished its teardown.
+		 */
+		guard(spinlock_irqsave)(&vss->lock);
+		teardown_pending = vss->prepared || vss->release_required ||
+			vss->msg_count || vss->device_running || vss->stopped;
+		if (state == SNDRV_PCM_STATE_RUNNING ||
+		    state == SNDRV_PCM_STATE_PAUSED ||
+		    state == SNDRV_PCM_STATE_PREPARED ||
+		    state == SNDRV_PCM_STATE_DRAINING) {
+			/* Core may consume this marker before a later inactive teardown. */
+			if (teardown_pending)
+				snd_pcm_request_sync_stop(substream);
+			return 0;
+		}
+		if (vss->resetting) {
+			snd_pcm_request_sync_stop(substream);
+			return -ECANCELED;
+		}
+
+		/*
+		 * A DROP can claim sync_stop before PREPARE and reach this
+		 * lock after the new device PREPARE. The core still shows
+		 * the old state until its prepare action commits. A healthy
+		 * prepared device has no pending stop to synchronize.
+		 * OPEN and DISCONNECTED still clean up any remaining device
+		 * state during reopen and removal.
+		 */
+		if (state != SNDRV_PCM_STATE_OPEN &&
+		    state != SNDRV_PCM_STATE_DISCONNECTED &&
+		    vss->prepared && !vss->stopped && !vss->suspended &&
+		    !vss->device_running && !vss->control_uncertain &&
+		    !vss->xfer_xrun)
+			return 0;
+	}
+	return virtsnd_pcm_sync_stop_locked(substream);
+}
+
+static void virtsnd_pcm_capture_reset_error(struct virtio_pcm_substream *vss,
+					    struct snd_pcm_runtime *runtime)
+{
+	size_t position = frames_to_bytes(runtime, runtime->status->hw_ptr);
+	size_t period = snd_pcm_lib_period_bytes(vss->substream);
+
+	vss->pcm_indirect.appl_ptr = runtime->status->hw_ptr;
+	vss->pcm_indirect.sw_ready = 0;
+	vss->hw_ptr = position;
+	vss->capture_copied_total = position;
+	vss->capture_acked_total = position;
+	vss->capture_pointer_seen_total = position;
+	vss->capture_ready = 0;
+	vss->capture_notified_periods = period ? position / period : 0;
+	vss->capture_callback_snapshot_active = false;
+	if (vss->xfer_xrun) {
+		virtsnd_pcm_transfer_failed(vss);
+		virtsnd_pcm_schedule_period_elapsed(vss);
+	}
+}
+
+/* The core holds the stream lock through the matching appl_ptr reset. */
+static int virtsnd_pcm_reset(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
 	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	size_t position;
+	size_t period;
 	int rc;
 
-	rc = virtsnd_pcm_ack_state(substream);
+	/* Reclaim RX space atomically with the pointer observation. */
+	scoped_guard(spinlock_irqsave, &vss->lock)
+		vss->capture_reset_observing = true;
+	rc = snd_pcm_lib_reset(substream);
+	scoped_guard(spinlock_irqsave, &vss->lock)
+		vss->capture_reset_observing = false;
 	if (rc)
 		return rc;
+
 	guard(spinlock_irqsave)(&queue->lock);
 	guard(spinlock)(&vss->lock);
-	if (vss->preparing || !vss->prepared)
-		return -EBADFD;
-	if (vss->xfer_xrun)
-		return -EPIPE;
-	if (vss->stopped &&
-	    substream->runtime->state != SNDRV_PCM_STATE_DRAINING)
-		return -EBADFD;
+	if (vss->resetting || vss->xfer_xrun) {
+		virtsnd_pcm_capture_reset_error(vss, runtime);
+		return 0;
+	}
+	if (snd_pcm_running(substream)) {
+		/* Keep completions arriving after the core's pointer observation. */
+		vss->capture_acked_total = vss->capture_pointer_seen_total;
+		vss->capture_ready = vss->capture_free_running ? 0 :
+			vss->capture_copied_total - vss->capture_acked_total;
+	} else if (runtime->state == SNDRV_PCM_STATE_PAUSED) {
+		virtsnd_pcm_capture_discard_completed(vss);
+		/* Rebase paused RESET at the last sample actually committed. */
+		position = virtsnd_pcm_ring_offset(vss->capture_copied_total,
+						 vss->buffer_bytes);
+		runtime->status->hw_ptr = bytes_to_frames(runtime, position);
+		vss->hw_ptr = position;
+		vss->capture_acked_total = vss->capture_copied_total;
+		vss->capture_pointer_seen_total = vss->capture_copied_total;
+		vss->capture_ready = 0;
+		period = snd_pcm_lib_period_bytes(substream);
+		vss->capture_notified_periods = period ?
+			div64_ul(vss->capture_copied_total, period) : 0;
+	} else {
+		virtsnd_pcm_capture_discard_completed(vss);
+		position = frames_to_bytes(runtime, runtime->status->hw_ptr);
+		vss->hw_ptr = position;
+		period = snd_pcm_lib_period_bytes(substream);
+		vss->capture_copied_total = position;
+		vss->capture_acked_total = position;
+		vss->capture_pointer_seen_total = position;
+		vss->capture_ready = 0;
+		vss->capture_notified_periods = period ? position / period : 0;
+	}
+	vss->capture_callback_snapshot = 0;
+	vss->capture_callback_snapshot_active = false;
+	vss->pcm_indirect.appl_ptr = runtime->status->hw_ptr;
+	if (snd_pcm_running(substream) && vss->xfer_enabled && vss->prepared) {
+		rc = virtsnd_pcm_capture_send(vss);
+		if (rc) {
+			vss->xfer_xrun = true;
+			virtsnd_pcm_schedule_period_elapsed(vss);
+		}
+	}
+	/* Complete the matching core pointer rebase before reporting XRUN. */
+	return 0;
+}
+
+/* RESET can discard partial fills only after the transport returns ownership. */
+static int virtsnd_pcm_playback_reset(struct snd_pcm_substream *substream)
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	size_t position;
+	int rc;
 
-	return snd_pcm_indirect_capture_transfer(substream, &vss->pcm_indirect,
-						 virtsnd_pcm_legacy_capture_copy);
+	/* The PCM lock excludes new ACK submissions through the entire reset. */
+	scoped_guard(spinlock_irqsave, &queue->lock) {
+		guard(spinlock)(&vss->lock);
+		if (vss->msg_count)
+			return -EBUSY;
+		vss->playback_latency_bytes = 0;
+		runtime->delay = 0;
+	}
+	WRITE_ONCE(vss->indirect_reset_owner, current);
+	rc = snd_pcm_lib_reset(substream);
+	WRITE_ONCE(vss->indirect_reset_owner, NULL);
+	if (rc)
+		return rc;
+	guard(spinlock_irqsave)(&queue->lock);
+	guard(spinlock)(&vss->lock);
+	position = frames_to_bytes(runtime, runtime->status->hw_ptr) %
+		   vss->buffer_bytes;
+	vss->playback_pending_bytes = 0;
+	vss->playback_period_pending = false;
+	vss->pcm_indirect.hw_io = position;
+	vss->pcm_indirect.hw_data = position;
+	vss->pcm_indirect.sw_io = position;
+	vss->pcm_indirect.sw_data = position;
+	vss->pcm_indirect.hw_ready = 0;
+	vss->pcm_indirect.sw_ready = 0;
+	vss->pcm_indirect.appl_ptr = runtime->status->hw_ptr;
+	virtsnd_pcm_msg_reset(vss);
+	return 0;
+}
+
+static int virtsnd_pcm_ioctl(struct snd_pcm_substream *substream,
+			     unsigned int cmd, void *arg)
+{
+	int err;
+
+	if (cmd != SNDRV_PCM_IOCTL1_RESET)
+		return snd_pcm_lib_ioctl(substream, cmd, arg);
+
+	guard(pcm_stream_lock_irqsave)(substream);
+	if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK)
+		err = virtsnd_pcm_playback_reset(substream);
+	else
+		err = virtsnd_pcm_reset(substream);
+	if (err < 0)
+		return err;
+	snd_pcm_reset_finish(substream);
+	return SNDRV_PCM_RESET_DONE;
 }
 
 /* PCM substream operators map. */
@@ -843,7 +2038,7 @@ const struct snd_pcm_ops virtsnd_pcm_ops[] = {
 	{
 		.open = virtsnd_pcm_open,
 		.close = virtsnd_pcm_close,
-		.ioctl = snd_pcm_lib_ioctl,
+		.ioctl = virtsnd_pcm_ioctl,
 		.hw_params = virtsnd_pcm_hw_params,
 		.hw_free = virtsnd_pcm_hw_free,
 		.prepare = virtsnd_pcm_prepare,
@@ -855,7 +2050,7 @@ const struct snd_pcm_ops virtsnd_pcm_ops[] = {
 	{
 		.open = virtsnd_pcm_open,
 		.close = virtsnd_pcm_close,
-		.ioctl = snd_pcm_lib_ioctl,
+		.ioctl = virtsnd_pcm_ioctl,
 		.hw_params = virtsnd_pcm_hw_params,
 		.hw_free = virtsnd_pcm_hw_free,
 		.prepare = virtsnd_pcm_prepare,

-- 
Git-157)

