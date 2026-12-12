From: Joonho Lee <mynameisjune111@gmail.com>
Date: Sat, 12 Dec 2026 22:42:19 +0900
Subject: [PATCH v35 10/16] ALSA: virtio: use request-owned capture and
 serialize recovery
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-fix-virtio-snd-recovery-final-v35-10-01f61ec0cdbd@gmail.com>
References: <20261212-fix-virtio-snd-recovery-final-v35-0-01f61ec0cdbd@gmail.com>
In-Reply-To: <20261212-fix-virtio-snd-recovery-final-v35-0-01f61ec0cdbd@gmail.com>
To: linux-sound@vger.kernel.org, 
 Anton Yakovlev <anton.yakovlev@opensynergy.com>, 
 Matias Ezequiel Vara Larsen <mvaralar@redhat.com>
Cc: tiwai@suse.com, perex@perex.cz, mst@redhat.com, 
 virtualization@lists.linux.dev, linux-kernel@vger.kernel.org, 
 corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 linux-doc@vger.kernel.org, Takashi Iwai <tiwai@suse.de>, 
 Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082948; l=108968;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=WDdSnKb05TVgwg1G5YdAkcvODRO9WQOgPFB5/ELoX5g=;
 b=VhRtDmJYENxfnYgv0+yECXnUMzJJuIwZ03Zfj5LqsReBjGDNBiVA7InocGPKeZv7qY1m1QSyN
 tC7YyCWYiiJA7dYEvhuznmEymYhRnCN5kTx2pzSu8TteCClxXcMZ1u2
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Receive capture into request-owned buffers and commit completed requests
in submission order. Append actual frame-aligned payloads contiguously
to the ALSA ring, preserve a valid STOP tail, and retire empty requests
without inventing data. Bound occupancy and report overflow through
XRUN.

Add an explicit, default-off packed-status decoder. The default
capture path uses request-owned buffers and native PAUSE.

Serialize control transitions and preparation by generation and keep
payload and DMA ownership separate from the ALSA runtime. Close transfer
admission after an uncertain control reply or failed prepare. Retain
release_required after a successful device PREPARE so close or retry
can release the device if a peer fails. The ALSA buffer-access gate
excludes new ACKs during linked prepare. The same gate rejects
unrelated ACKs during RESET. Keep the internal RESET pointer observation
separately guarded.

Implement separate capture and playback RESET paths. A paused capture
RESET keeps the modulo position of the last committed sample instead of
rebasing the logical cursor independently of RX storage. This preserves
the ordinary capture reset/reopen sample sequence.

Capture DRAINING uses the progress helper for every pending
notification, including a tail crossing a period boundary and a latched
error. Running capture and playback retain their period-timer behavior.

Keep capture DMA in per-request pages until queue ownership ends, then
copy validated audio to the ALSA ring. NOMMU playback keeps a separate
period shadow. This uses temporary memory and may allocate more than the
ALSA ring due to page rounding.

RESET discards valid completed capture payloads already waiting for an
earlier request at the pointer-observation boundary. Keep their sequence
placeholders so later completions can advance without replaying the
discarded samples. Preserve transport-owned requests and data completed
after that boundary, and retain protocol-error reporting.

When a completion is rejected after an external XRUN or inactive
runtime, release the other returned buffered entries as well. PREPARE
continues to reset the complete generation after ownership is returned.

A small shared RX virtqueue can let one stream consume every free
descriptor while another has no request in flight. Order refill waiters
by actual demand: a zero-inflight stream gets a turn before a peer
refills, and direct sends are bounded while peers wait. Normal-IRQ
QEMU tests cover two and three streams, late START, STOP/reopen and
a full-ring reader on an eight-descriptor virtqueue.

For native PAUSE resume, clear startup-empty state before queuing new
requests. Old in-flight nonempty replies may complete after resume,
but they do not mark the new generation as started. Fixed-status
QEMU tests accept its first empty reply and still reject an empty
reply after new audio has arrived.

On failed native PAUSE, restore the previous capture-stopping flag and
quiet sequence before reopening transfer admission. Otherwise old
requests can retain the empty-tail exception while capture is running.
The restore is guarded by the substream lock and reset epoch.

Keep DRAINING active in ALSA sync_stop for capture and playback, so a
replacement capture stream retains its stop marker for the later
inactive teardown.

Link: https://lore.kernel.org/linux-sound/sashiko-outbox-210240@kernel.org/
Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 sound/virtio/virtio_card.c    |   58 ++-
 sound/virtio/virtio_card.h    |    2 +
 sound/virtio/virtio_ctl_msg.c |   49 +-
 sound/virtio/virtio_ctl_msg.h |    7 +
 sound/virtio/virtio_pcm.c     |  103 +++-
 sound/virtio/virtio_pcm.h     |  125 ++++-
 sound/virtio/virtio_pcm_msg.c |  830 +++++++++++++++++++++++++----
 sound/virtio/virtio_pcm_ops.c | 1158 ++++++++++++++++++++++++++++++++++-------
 8 files changed, 2009 insertions(+), 323 deletions(-)

diff --git a/sound/virtio/virtio_card.c b/sound/virtio/virtio_card.c
index 708ef56cd..a9d74698b 100644
--- a/sound/virtio/virtio_card.c
+++ b/sound/virtio/virtio_card.c
@@ -332,6 +332,7 @@ static int virtsnd_probe(struct virtio_device *vdev)
 
 	snd->vdev = vdev;
 	INIT_LIST_HEAD(&snd->ctl_msgs);
+	INIT_LIST_HEAD(&snd->capture_refills);
 	INIT_LIST_HEAD(&snd->pcm_list);
 
 	vdev->priv = snd;
@@ -369,6 +370,23 @@ static void virtsnd_reset_vqs(struct virtio_snd *snd)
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
+		vss->capture_reset_observing = false;
+		vss->xfer_enabled = false;
+		vss->suspended = true;
+	}
 	virtio_reset_device(vdev);
 
 	/* Deleting a virtqueue does not unmap its outstanding descriptors. */
@@ -388,13 +406,35 @@ static void virtsnd_reset_vqs(struct virtio_snd *snd)
 		queue->vqueue = NULL;
 		spin_unlock_irqrestore(&queue->lock, flags);
 	}
-
 	if (snd->vqs_initialized) {
 		vdev->config->del_vqs(vdev);
 		snd->vqs_initialized = false;
 	}
 }
 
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
+		cancel_work_sync(&vss->elapsed_period);
+		guard(spinlock_irqsave)(&vss->lock);
+		vss->stopped = false;
+		vss->xfer_xrun = false;
+	}
+}
+
 /**
  * virtsnd_remove() - Remove VirtIO and ALSA devices.
  * @vdev: VirtIO parent device.
@@ -414,12 +454,13 @@ static void virtsnd_remove(struct virtio_device *vdev)
 	virtsnd_ctl_msg_cancel_all(snd);
 
 	virtsnd_reset_vqs(snd);
+	/* Wake PCM workers blocked on control replies before draining them. */
 	virtsnd_ctl_msg_cleanup(snd);
+	virtsnd_cancel_period_work(snd);
 
 	for (i = 0; snd->substreams && i < snd->nsubstreams; ++i) {
 		struct virtio_pcm_substream *vss = &snd->substreams[i];
 
-		cancel_work_sync(&vss->elapsed_period);
 		virtsnd_pcm_msg_free(vss);
 	}
 
@@ -437,16 +478,14 @@ static void virtsnd_remove(struct virtio_device *vdev)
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
@@ -465,6 +504,7 @@ static int virtsnd_restore(struct virtio_device *vdev)
 {
 	struct virtio_snd *snd = vdev->priv;
 	int rc;
+	unsigned int i;
 
 	rc = virtsnd_find_vqs(snd);
 	if (rc) {
@@ -475,6 +515,12 @@ static int virtsnd_restore(struct virtio_device *vdev)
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
index a91dbb926..0ab25fc55 100644
--- a/sound/virtio/virtio_card.h
+++ b/sound/virtio/virtio_card.h
@@ -48,6 +48,7 @@ struct virtio_kctl {
  * @vqs_initialized: Virtqueues allocated by virtio_find_vqs().
  * @card: ALSA sound card.
  * @ctl_msgs: Pending control request list.
+ * @capture_refills: Streams awaiting RX refill, protected by the RX queue lock.
  * @ctl_msgs_blocked: Control requests are blocked during teardown or suspend.
  * @event_vq_enabled: Event callbacks may dispatch, protected by the event queue lock.
  * @event_msgs: Device events.
@@ -68,6 +69,7 @@ struct virtio_snd {
 	bool vqs_initialized;
 	struct snd_card *card;
 	struct list_head ctl_msgs;
+	struct list_head capture_refills;
 	bool ctl_msgs_blocked;
 	bool event_vq_enabled;
 	struct virtio_snd_event *event_msgs;
diff --git a/sound/virtio/virtio_ctl_msg.c b/sound/virtio/virtio_ctl_msg.c
index 6a1d036ee..414fd6957 100644
--- a/sound/virtio/virtio_ctl_msg.c
+++ b/sound/virtio/virtio_ctl_msg.c
@@ -23,6 +23,9 @@
  * @list: Pending message list entry.
  * @notify: Request completed notification.
  * @ref_count: Reference count used to manage a message lifetime.
+ * @pcm: Optional PCM generation owner, valid until control queue teardown.
+ * @pcm_epoch: Operation generation captured before request allocation.
+ * @submitted: Request was handed to the device.
  * @cancelled: Request canceled during device teardown.
  */
 struct virtio_snd_msg {
@@ -37,8 +40,50 @@ struct virtio_snd_msg {
 	struct completion notify;
 	refcount_t ref_count;
 	bool cancelled;
+	bool submitted;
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
@@ -293,9 +338,9 @@ int virtsnd_ctl_msg_send(struct virtio_snd *snd, struct virtio_snd_msg *msg,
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
diff --git a/sound/virtio/virtio_ctl_msg.h b/sound/virtio/virtio_ctl_msg.h
index f867b9b92..08e78fc11 100644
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
 
diff --git a/sound/virtio/virtio_pcm.c b/sound/virtio/virtio_pcm.c
index ec2a0a883..71dd781ca 100644
--- a/sound/virtio/virtio_pcm.c
+++ b/sound/virtio/virtio_pcm.c
@@ -310,8 +310,98 @@ static void virtsnd_pcm_period_elapsed(struct work_struct *work)
 {
 	struct virtio_pcm_substream *vss =
 		container_of(work, struct virtio_pcm_substream, elapsed_period);
+	struct snd_pcm_substream *substream = vss->substream;
+	struct snd_pcm_runtime *runtime;
+	size_t period_bytes;
+	u64 period_floor;
+	u64 snapshot;
+	bool paused_xrun = false;
+	bool notify = false;
+	bool partial = false;
+	bool requeue = false;
+
+	/* Serialize the pointer snapshot with ALSA's pointer and ACK callbacks. */
+	guard(pcm_stream_lock_irqsave)(substream);
+	runtime = substream->runtime;
+	if (!runtime || snd_pcm_buffer_access_blocked(runtime))
+		return;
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
 
-	snd_pcm_period_elapsed(vss->substream);
+	if (vss->direction != SNDRV_PCM_STREAM_CAPTURE) {
+		snd_pcm_period_elapsed_under_stream_lock(substream);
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
+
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
+	if (snd_pcm_running(substream))
+		virtsnd_pcm_capture_refill(vss);
 }
 
 /**
@@ -351,8 +441,11 @@ int virtsnd_pcm_parse_cfg(struct virtio_snd *snd)
 		vss->snd = snd;
 		vss->sid = i;
 		INIT_WORK(&vss->elapsed_period, virtsnd_pcm_period_elapsed);
+		disable_work(&vss->elapsed_period);
 		init_waitqueue_head(&vss->msg_empty);
 		spin_lock_init(&vss->lock);
+		INIT_LIST_HEAD(&vss->capture_refill_entry);
+		mutex_init(&vss->lifecycle_lock);
 	}
 
 	info = kzalloc_objs(*info, snd->nsubstreams);
@@ -486,7 +579,7 @@ int virtsnd_pcm_build_devs(struct virtio_snd *snd)
 			snd_pcm_set_ops(vpcm->pcm, i, &virtsnd_pcm_ops[i]);
 		}
 
-		snd_pcm_set_managed_buffer_all(vpcm->pcm,
+		snd_pcm_lib_preallocate_pages_for_all(vpcm->pcm,
 					       SNDRV_DMA_TYPE_VMALLOC, NULL,
 					       0, 0);
 	}
@@ -517,8 +610,12 @@ void virtsnd_pcm_event(struct virtio_snd *snd, struct virtio_snd_event *event)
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
index efb3c8da7..6d256ced6 100644
--- a/sound/virtio/virtio_pcm.h
+++ b/sound/virtio/virtio_pcm.h
@@ -7,7 +7,10 @@
 #define VIRTIO_SND_PCM_H
 
 #include <linux/atomic.h>
+#include <linux/mutex.h>
+#include <linux/math64.h>
 #include <linux/virtio_config.h>
+#include <linux/workqueue.h>
 #include <sound/pcm.h>
 #include <sound/pcm-indirect.h>
 
@@ -26,16 +29,43 @@ struct page;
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
  * @hw_ptr: Substream hardware pointer value in bytes [0 ... buffer_bytes).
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
+ * @control_uncertain: Native control result requires device reset before reuse.
+ * @capture_reset_observing: Reclaim staged samples during RESET pointer capture.
  * @suspended: True if the substream is suspended and must be reconfigured on
  *             the device side at resume.
  * @msgs: Allocated I/O messages.
@@ -56,15 +86,39 @@ struct virtio_pcm_substream {
 	struct snd_pcm_hardware hw;
 	struct work_struct elapsed_period;
 	spinlock_t lock;
+	struct mutex lifecycle_lock;
+	bool period_work_quiesced;
+	u64 reset_epoch;
+	bool resetting;
 	size_t buffer_bytes;
 	size_t hw_ptr;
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
+	bool capture_reset_observing;
 	bool suspended;
 	struct virtio_pcm_msg **msgs;
 	unsigned int nmsgs;
@@ -74,6 +128,63 @@ struct virtio_pcm_substream {
 	wait_queue_head_t msg_empty;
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
+/* Queue capture notifications on the high-priority workqueue. */
+static inline bool
+virtsnd_pcm_schedule_period_elapsed(struct virtio_pcm_substream *vss)
+{
+	return schedule_work(&vss->elapsed_period);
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
@@ -104,6 +215,8 @@ struct virtio_pcm {
 
 extern const struct snd_pcm_ops virtsnd_pcm_ops[];
 
+extern bool virtsnd_capture_packed_status;
+
 int virtsnd_pcm_validate(struct virtio_device *vdev);
 
 int virtsnd_pcm_parse_cfg(struct virtio_snd *snd);
@@ -122,11 +235,19 @@ struct virtio_pcm *virtsnd_pcm_find_or_create(struct virtio_snd *snd, u32 nid);
 
 struct virtio_snd_msg *
 virtsnd_pcm_ctl_msg_alloc(struct virtio_pcm_substream *vss,
-			  unsigned int command, gfp_t gfp);
+			  unsigned int command, gfp_t gfp, u64 epoch);
 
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
index 6fab12f21..87c9002f1 100644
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
@@ -17,17 +19,33 @@
  * @xfer: Request header payload.
  * @status: Response header payload.
  * @length: Data length in bytes.
- * @data: Per-period DMA shadow on NOMMU systems.
+ * @data: Message-owned payload for NOMMU playback requests.
+ * @capture_pages: Direct-map-backed pages owned by a capture request.
+ * @capture_npages: Number of allocated capture pages.
  * @data_offset: Offset of the fixed PCM ring slice for ordinary I/O.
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
 	u8 *data;
+	struct page **capture_pages;
+	unsigned int capture_npages;
 	size_t data_offset;
+	u64 capture_sequence;
+	size_t capture_audio_bytes;
+	u32 capture_latency_bytes;
+	bool capture_complete;
+	bool capture_valid;
+	bool capture_discard;
 	struct scatterlist sgs[];
 };
 
@@ -197,6 +215,39 @@ static void virtsnd_pcm_sg_from(struct scatterlist *sgs, int nsgs, u8 *data,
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
@@ -215,16 +266,22 @@ int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
 	struct snd_pcm_runtime *runtime;
 	size_t buffer_bytes;
 	unsigned int i;
+	bool request_owned;
+	bool playback_shadow;
 	int rc;
 
 	if (vss->msgs || vss->nmsgs || vss->dma_pages || vss->ndma_pages)
 		return -EBUSY;
 	if (!periods || !period_bytes)
 		return -EINVAL;
+	request_owned = vss->direction == SNDRV_PCM_STREAM_CAPTURE;
+	playback_shadow = !request_owned && !IS_ENABLED(CONFIG_MMU);
 
 	if (check_mul_overflow((size_t)periods, (size_t)period_bytes,
 			       &buffer_bytes))
 		return -EOVERFLOW;
+	if (request_owned && periods < 2)
+		return -EINVAL;
 
 	if (!vss->substream || !vss->substream->runtime)
 		return -EINVAL;
@@ -233,9 +290,12 @@ int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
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
@@ -247,49 +307,84 @@ int virtsnd_pcm_msg_alloc(struct virtio_pcm_substream *vss,
 	vss->nmsgs = periods;
 
 	for (i = 0; i < periods; ++i) {
-		int sg_num;
 		struct virtio_pcm_msg *msg;
-		u8 *data;
-#ifdef CONFIG_MMU
-		data = runtime->dma_area + (size_t)period_bytes * i;
-#else
-		data = vzalloc(period_bytes);
-		if (!data) {
-			rc = -ENOMEM;
-			goto err_free_msgs;
-		}
-#endif
-		sg_num = virtsnd_pcm_sg_num(data, period_bytes);
-		if (sg_num < 0) {
-#ifndef CONFIG_MMU
-			vfree(data);
-#endif
-			rc = sg_num;
-			goto err_free_msgs;
+		u8 *data = NULL;
+		unsigned int page_count = 0;
+		unsigned int j;
+		int sg_num;
+
+		if (request_owned) {
+			page_count = period_bytes / PAGE_SIZE +
+				     !!(period_bytes % PAGE_SIZE);
+			sg_num = page_count;
+		} else {
+			if (playback_shadow)
+				data = vzalloc(period_bytes);
+			else
+				data = runtime->dma_area + (size_t)period_bytes * i;
+			if (!data) {
+				rc = -ENOMEM;
+				goto err_free_msgs;
+			}
+			sg_num = virtsnd_pcm_sg_num(data, period_bytes);
+			if (sg_num < 0) {
+				if (playback_shadow)
+					vfree(data);
+				rc = sg_num;
+				goto err_free_msgs;
+			}
 		}
 
 		msg = kzalloc_flex(*msg, sgs, sg_num + 2);
 		if (!msg) {
-#ifndef CONFIG_MMU
-			vfree(data);
-#endif
+			if (playback_shadow)
+				vfree(data);
 			rc = -ENOMEM;
 			goto err_free_msgs;
 		}
 
 		sg_init_table(msg->sgs, sg_num + 2);
 		msg->substream = vss;
-#ifndef CONFIG_MMU
-		msg->data = data;
-#endif
+		msg->data = playback_shadow ? data : NULL;
 		vss->msgs[i] = msg;
-		sg_init_one(&msg->sgs[PCM_MSG_SG_XFER], &msg->xfer,
-			    sizeof(msg->xfer));
-		sg_init_one(&msg->sgs[PCM_MSG_SG_STATUS], &msg->status,
-			    sizeof(msg->status));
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
+		msg->xfer = kzalloc(sizeof(*msg->xfer), GFP_KERNEL);
+		msg->status = kzalloc(sizeof(*msg->status), GFP_KERNEL);
+		if (!msg->xfer || !msg->status) {
+			rc = -ENOMEM;
+			goto err_free_msgs;
+		}
+		sg_init_one(&msg->sgs[PCM_MSG_SG_XFER], msg->xfer,
+			    sizeof(*msg->xfer));
+		sg_init_one(&msg->sgs[PCM_MSG_SG_STATUS], msg->status,
+			    sizeof(*msg->status));
 		msg->data_offset = (size_t)period_bytes * i;
-		virtsnd_pcm_sg_from(&msg->sgs[PCM_MSG_SG_DATA], sg_num, data,
-				    period_bytes);
 	}
 
 	return 0;
@@ -317,10 +412,16 @@ void virtsnd_pcm_msg_free(struct virtio_pcm_substream *vss)
 	unsigned int i;
 
 	for (i = 0; vss->msgs && i < vss->nmsgs; ++i) {
-		if (!vss->msgs[i])
-			continue;
-		vfree(vss->msgs[i]->data);
-		kfree(vss->msgs[i]);
+		if (vss->msgs[i]) {
+			vfree(vss->msgs[i]->data);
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
@@ -339,15 +440,38 @@ void virtsnd_pcm_msg_free(struct virtio_pcm_substream *vss)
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
@@ -377,6 +501,8 @@ int virtsnd_pcm_msg_send(struct virtio_pcm_substream *vss, unsigned long offset,
 	bool notify = false;
 	int rc;
 
+	if (!vqueue || !vss->prepared || vss->suspended)
+		return -EBADFD;
 	if (!bytes)
 		return 0;
 	if (!period_bytes || !vss->msgs || offset >= vss->buffer_bytes ||
@@ -402,8 +528,8 @@ int virtsnd_pcm_msg_send(struct virtio_pcm_substream *vss, unsigned long offset,
 
 		msg->length += n;
 		if (msg->length == period_bytes) {
-			msg->xfer.stream_id = cpu_to_le32(vss->sid);
-			memset(&msg->status, 0, sizeof(msg->status));
+			msg->xfer->stream_id = cpu_to_le32(vss->sid);
+			memset(msg->status, 0, sizeof(*msg->status));
 
 #ifndef CONFIG_MMU
 		if (vss->direction == SNDRV_PCM_STREAM_PLAYBACK) {
@@ -476,6 +602,485 @@ int virtsnd_pcm_msg_send(struct virtio_pcm_substream *vss, unsigned long offset,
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
+	new_free_running = stop_threshold >= vss->capture_boundary;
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
+	list_del_init(&vss->capture_refill_entry);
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
+	unsigned int i;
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
+		request_limit = (vss->buffer_bytes - unobserved) / period_bytes;
+	} else {
+		free_bytes = vss->buffer_bytes - vss->capture_ready;
+		request_limit = DIV_ROUND_UP(free_bytes, period_bytes);
+	}
+	request_limit = min_t(size_t, request_limit, vss->nmsgs);
+
+	for (i = 0; i < vss->nmsgs && outstanding < request_limit &&
+	     sent < quota; ++i) {
+		struct virtio_pcm_msg *msg = vss->msgs[i];
+		struct scatterlist *sgs[] = {
+			&msg->sgs[PCM_MSG_SG_XFER],
+			&msg->sgs[PCM_MSG_SG_DATA],
+			&msg->sgs[PCM_MSG_SG_STATUS]
+		};
+		int rc;
+
+		if (msg->length || msg->capture_complete)
+			continue;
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
+	if (wanted) {
+		*wanted = false;
+		if (outstanding < request_limit) {
+			for (i = 0; i < vss->nmsgs; i++) {
+				if (!vss->msgs[i]->length &&
+				    !vss->msgs[i]->capture_complete) {
+					*wanted = true;
+					break;
+				}
+			}
+		}
+	}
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
+	list_del_init(&vss->capture_refill_entry);
+	rc = virtsnd_pcm_capture_refresh_mode_locked(vss, &free_running);
+	if (rc)
+		return rc;
+
+	return virtsnd_pcm_capture_enqueue(vss, free_running, notify, quota,
+					  queued, wanted);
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
+	if (!list_empty(&vss->snd->capture_refills)) {
+		/* Share returned descriptors before refilling an older stream. */
+		if (!list_is_first(&vss->capture_refill_entry,
+				   &vss->snd->capture_refills))
+			quota = 0;
+		else if (!list_is_singular(&vss->snd->capture_refills))
+			quota = 1;
+	}
+
+	rc = virtsnd_pcm_capture_queue(vss, &notify, quota, NULL,
+				       quota == vss->nmsgs ? NULL : &wanted);
+	if (!rc && wanted)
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
+	virtsnd_pcm_capture_copy(msg, runtime->dma_area + ring_ptr, 0, first);
+	if (audio_bytes > first)
+		virtsnd_pcm_capture_copy(msg, runtime->dma_area, first,
+					 audio_bytes - first);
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
+	unsigned int i;
+
+	while (!vss->xfer_xrun) {
+		struct virtio_pcm_msg *next = NULL;
+
+		for (i = 0; i < vss->nmsgs; i++) {
+			struct virtio_pcm_msg *msg = vss->msgs[i];
+
+			if (msg->capture_complete &&
+			    msg->capture_sequence == vss->capture_commit_sequence) {
+				next = msg;
+				break;
+			}
+		}
+		if (!next)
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
+	vss->msg_count--;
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
+	if (vss->runtime_active && vss->xfer_enabled && !vss->xfer_xrun) {
+		if (virtsnd_pcm_capture_queue(vss, &notify, 0, NULL, &wanted))
+			virtsnd_pcm_capture_xrun_locked(vss);
+		else if (wanted)
+			virtsnd_pcm_capture_wait(vss);
+	}
+	if (!vss->msg_count) {
+		wake_up_all(&vss->msg_empty);
+	}
+	if (got_audio && !vss->xfer_xrun)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+}
+
 /**
  * virtsnd_pcm_msg_pending_num() - Returns the number of pending I/O messages.
  * @vss: VirtIO substream.
@@ -497,15 +1102,14 @@ unsigned int virtsnd_pcm_msg_pending_num(struct virtio_pcm_substream *vss)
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
@@ -527,9 +1131,9 @@ void virtsnd_pcm_msg_cancel(struct virtio_pcm_msg *msg)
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
  * Context: Interrupt context. Takes and releases the VirtIO substream spinlock.
@@ -538,84 +1142,78 @@ static void virtsnd_pcm_msg_complete(struct virtio_pcm_msg *msg,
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
-	guard(spinlock)(&vss->lock);
-	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
-	    (!vss->prepared || vss->xfer_xrun ||
-	     (vss->stopped && written_bytes <= sizeof(msg->status)))) {
-		msg->length = 0;
-		vss->msg_count--;
-		if (!vss->msg_count)
-			wake_up_all(&vss->msg_empty);
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+		virtsnd_pcm_capture_complete(msg, written_bytes);
 		return;
 	}
 
-	/* Validate the returned payload before advancing the capture pointer. */
-	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
-	    (written_bytes < sizeof(msg->status) ||
-	     le32_to_cpu(msg->status.status) != VIRTIO_SND_S_OK ||
-	     written_bytes - sizeof(msg->status) > msg->length)) {
-		dev_err_ratelimited(&vss->snd->vdev->dev,
-				    "SID %u: invalid capture position, status or length\n",
-			vss->sid);
-		vss->xfer_xrun = true;
-		capture_invalid = true;
-	}
-#ifndef CONFIG_MMU
-	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
-	    vss->prepared && !capture_invalid &&
-	    written_bytes > sizeof(msg->status)) {
-		struct snd_pcm_runtime *runtime =
-			vss->substream ? vss->substream->runtime : NULL;
-
-		if (!runtime || !runtime->dma_area || !msg->data ||
-		    msg->data_offset > runtime->dma_bytes ||
-		    written_bytes - sizeof(msg->status) > runtime->dma_bytes - msg->data_offset ||
-		    written_bytes - sizeof(msg->status) > msg->length) {
-			dev_err_ratelimited(&vss->snd->vdev->dev,
-					    "SID %u: invalid capture buffer for I/O message\n",
-				vss->sid);
-			vss->xfer_xrun = true;
-			capture_invalid = true;
-		} else {
-			memcpy(runtime->dma_area + msg->data_offset,
-			       msg->data,
-			       written_bytes - sizeof(msg->status));
-		}
-	}
-#endif
-	/* Publish pointer progress only for a complete TX or valid RX request. */
-	if (!capture_invalid) {
-		vss->hw_ptr += vss->direction == SNDRV_PCM_STREAM_CAPTURE &&
-			written_bytes > sizeof(msg->status) ?
-			written_bytes - sizeof(msg->status) : msg->length;
-		if (vss->hw_ptr >= vss->buffer_bytes)
-			vss->hw_ptr -= vss->buffer_bytes;
-	}
+	/* Playback requests point directly at the ALSA ring. */
+	guard(spinlock)(&vss->lock);
+	completed_bytes = msg->length;
+	latency_bytes = le32_to_cpu(msg->status->latency_bytes);
+	vss->hw_ptr += completed_bytes;
+	if (vss->hw_ptr >= vss->buffer_bytes)
+		vss->hw_ptr -= vss->buffer_bytes;
 
 	msg->length = 0;
+
+	/* Keep latched errors until prepare establishes a fresh epoch. */
 	vss->msg_count--;
 
 	if (vss->xfer_enabled) {
-		if (!capture_invalid) {
-			struct snd_pcm_runtime *runtime = vss->substream->runtime;
+		struct snd_pcm_runtime *runtime = vss->substream->runtime;
 
-			runtime->delay =
-				bytes_to_frames(runtime,
-						le32_to_cpu(msg->status.latency_bytes));
-		}
-		schedule_work(&vss->elapsed_period);
+		runtime->delay = bytes_to_frames(runtime, latency_bytes);
+		virtsnd_pcm_schedule_period_elapsed(vss);
 	}
 	if (!vss->msg_count)
 		wake_up_all(&vss->msg_empty);
 }
 
+/* Refill once per stream after returning all used descriptors. */
+static void virtsnd_pcm_rx_refill(struct virtio_snd *snd,
+				  struct virtqueue *vqueue)
+{
+	bool notify = false;
+
+	while (!list_empty(&snd->capture_refills)) {
+		struct virtio_pcm_substream *vss;
+		bool queued = false;
+		bool wanted = false;
+		int rc;
+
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
+			/* Wait for another completion without disturbing waiter order. */
+			break;
+		}
+	}
+	if (notify && virtqueue_kick_prepare(vqueue))
+		virtqueue_notify(vqueue);
+}
+
 /**
  * virtsnd_pcm_notify_cb() - Process all completed I/O messages.
  * @queue: Underlying tx/rx queue wrapper.
@@ -626,6 +1224,7 @@ static void virtsnd_pcm_msg_complete(struct virtio_pcm_msg *msg,
 static inline void
 virtsnd_pcm_notify_cb(struct virtio_snd_queue *queue, struct virtqueue *vqueue)
 {
+	struct virtio_snd *snd = vqueue->vdev->priv;
 	struct virtio_pcm_msg *msg;
 	u32 written_bytes;
 
@@ -638,6 +1237,9 @@ virtsnd_pcm_notify_cb(struct virtio_snd_queue *queue, struct virtqueue *vqueue)
 		while ((msg = virtqueue_get_buf(queue->vqueue, &written_bytes)))
 			virtsnd_pcm_msg_complete(msg, written_bytes);
 	} while (!virtqueue_enable_cb(queue->vqueue));
+
+	if (queue == virtsnd_rx_queue(snd))
+		virtsnd_pcm_rx_refill(snd, vqueue);
 }
 
 /**
@@ -670,6 +1272,7 @@ void virtsnd_pcm_rx_notify_cb(struct virtqueue *vqueue)
  * virtsnd_pcm_ctl_msg_alloc() - Allocate and initialize the PCM device control
  *                               message for the specified substream.
  * @vss: VirtIO PCM substream.
+ * @epoch: Operation generation captured before allocation.
  * @command: Control request code (VIRTIO_SND_R_PCM_XXX).
  * @gfp: Kernel flags for memory allocation.
  *
@@ -678,7 +1281,7 @@ void virtsnd_pcm_rx_notify_cb(struct virtqueue *vqueue)
  */
 struct virtio_snd_msg *
 virtsnd_pcm_ctl_msg_alloc(struct virtio_pcm_substream *vss,
-			  unsigned int command, gfp_t gfp)
+			  unsigned int command, gfp_t gfp, u64 epoch)
 {
 	size_t request_size = sizeof(struct virtio_snd_pcm_hdr);
 	size_t response_size = sizeof(struct virtio_snd_hdr);
@@ -696,6 +1299,7 @@ virtsnd_pcm_ctl_msg_alloc(struct virtio_pcm_substream *vss,
 
 		hdr->hdr.code = cpu_to_le32(command);
 		hdr->stream_id = cpu_to_le32(vss->sid);
+		virtsnd_ctl_msg_bind_pcm(msg, vss, epoch);
 	}
 
 	return msg;
diff --git a/sound/virtio/virtio_pcm_ops.c b/sound/virtio/virtio_pcm_ops.c
index fd22bdf55..55c89b602 100644
--- a/sound/virtio/virtio_pcm_ops.c
+++ b/sound/virtio/virtio_pcm_ops.c
@@ -3,10 +3,19 @@
  * virtio-snd: Virtio sound device
  * Copyright (C) 2021 OpenSynergy GmbH
  */
+#include <linux/moduleparam.h>
+#include <linux/overflow.h>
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
@@ -97,48 +106,87 @@ static const struct virtsnd_a2v_rate g_a2v_rate_map[] = {
 };
 
 static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream);
+static int virtsnd_pcm_sync_stop_locked(struct snd_pcm_substream *substream);
 
-/**
- * virtsnd_pcm_close_ack() - Update PCM prepare admission state.
- * @substream: Kernel ALSA substream.
- * @preparing: True while the driver is preparing the device.
- *
- * Context: Process context.
- */
-static void virtsnd_pcm_close_ack(struct snd_pcm_substream *substream,
-				  bool preparing)
+static void virtsnd_pcm_trigger_failed(struct virtio_pcm_substream *vss,
+				       u64 epoch)
 {
-	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	bool notify;
 
-	scoped_guard(pcm_stream_lock_irqsave, substream) {
-		guard(spinlock_irqsave)(&vss->lock);
-		vss->prepared = false;
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return;
 		vss->xfer_enabled = false;
-		vss->preparing = preparing;
+		vss->stopped = vss->release_required || vss->msg_count;
+		vss->xfer_xrun = true;
+		notify = vss->direction != SNDRV_PCM_STREAM_CAPTURE ||
+			 vss->runtime_active;
 	}
+	snd_pcm_request_sync_stop(vss->substream);
+	if (notify)
+		virtsnd_pcm_schedule_period_elapsed(vss);
 }
 
-static void virtsnd_pcm_start_failed(struct virtio_pcm_substream *vss)
+static int virtsnd_pcm_send_sync(struct virtio_pcm_substream *vss,
+				 struct virtio_snd_msg *msg)
 {
+	u64 epoch = virtsnd_ctl_msg_pcm_epoch(msg);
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
+	uncertain = virtsnd_ctl_msg_uncertain(msg, rc);
+	virtsnd_ctl_msg_unref(msg);
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (epoch != vss->reset_epoch || vss->resetting)
+			return -ECANCELED;
+		if (rc && uncertain)
+			vss->control_uncertain = true;
+	}
+	return rc;
 }
 
-/* Keep completed RX data valid while RELEASE drains the device queue. */
-static void virtsnd_pcm_block_ack(struct snd_pcm_substream *substream)
+static int virtsnd_pcm_dev_prepare(struct virtio_pcm_substream *vss, u64 epoch)
 {
-	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct virtio_snd_msg *msg;
 
-	scoped_guard(pcm_stream_lock_irqsave, substream) {
-		guard(spinlock_irqsave)(&vss->lock);
-		vss->preparing = true;
-		vss->xfer_enabled = false;
+	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_PREPARE,
+					GFP_KERNEL, epoch);
+	if (!msg)
+		return -ENOMEM;
+
+	return virtsnd_pcm_send_sync(vss, msg);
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
@@ -153,23 +201,32 @@ static int virtsnd_pcm_open(struct snd_pcm_substream *substream)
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
+		enable_work(&vss->elapsed_period);
+	return rc;
 }
 
 /**
@@ -181,6 +238,15 @@ static int virtsnd_pcm_open(struct snd_pcm_substream *substream)
  */
 static int virtsnd_pcm_close(struct snd_pcm_substream *substream)
 {
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		vss->runtime_active = false;
+		vss->xfer_enabled = false;
+	}
+	/* Block late producers as well as drain already queued notifications. */
+	disable_work_sync(&vss->elapsed_period);
+
 	return 0;
 }
 
@@ -193,6 +259,7 @@ static int virtsnd_pcm_close(struct snd_pcm_substream *substream)
  * @channels: Selected number of channels.
  * @format: Selected sample format (SNDRV_PCM_FORMAT_XXX).
  * @rate: Selected frame rate.
+ * @epoch: Operation generation captured before preparing the request.
  *
  * Context: Any context that permits to sleep.
  * Return: 0 on success, -errno on failure.
@@ -202,7 +269,7 @@ static int virtsnd_pcm_dev_set_params(struct virtio_pcm_substream *vss,
 				      unsigned int period_bytes,
 				      unsigned int channels,
 				      snd_pcm_format_t format,
-				      unsigned int rate)
+				      unsigned int rate, u64 epoch)
 {
 	struct virtio_snd_msg *msg;
 	struct virtio_snd_pcm_set_params *request;
@@ -228,7 +295,7 @@ static int virtsnd_pcm_dev_set_params(struct virtio_pcm_substream *vss,
 		return -EINVAL;
 
 	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_SET_PARAMS,
-					GFP_KERNEL);
+					GFP_KERNEL, epoch);
 	if (!msg)
 		return -ENOMEM;
 
@@ -247,7 +314,7 @@ static int virtsnd_pcm_dev_set_params(struct virtio_pcm_substream *vss,
 		request->features |=
 			cpu_to_le32(1U << VIRTIO_SND_PCM_F_EVT_XRUNS);
 
-	return virtsnd_ctl_msg_send_sync(vss->snd, msg);
+	return virtsnd_pcm_send_sync(vss, msg);
 }
 
 /**
@@ -266,10 +333,10 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 	unsigned int msg_count;
 	size_t period_buffer_bytes;
 	bool stopped;
+	u64 epoch;
 	int rc;
 
-	virtsnd_pcm_close_ack(substream, false);
-
+	guard(mutex)(&vss->lifecycle_lock);
 	/* Fixed descriptors require whole-byte periods covering the buffer. */
 	if (check_mul_overflow((size_t)params_periods(hw_params),
 			       (size_t)params_period_bytes(hw_params),
@@ -279,6 +346,25 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 	     (u64)snd_pcm_format_physical_width(params_format(hw_params)) *
 	     params_channels(hw_params)) % 8)
 		return -EINVAL;
+	scoped_guard(spinlock_irqsave, &vss->lock)
+		epoch = vss->reset_epoch;
+	/* Drain the previous buffer before ALSA can replace its mapping. */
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
+		cancel_work_sync(&vss->elapsed_period);
+	}
 
 	scoped_guard(spinlock_irqsave, &vss->lock) {
 		msg_count = vss->msg_count;
@@ -292,16 +378,20 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 	if (stopped) {
 		dev_err(&vdev->dev, "SID %u: stream release failed\n",
 			vss->sid);
-		scoped_guard(pcm_stream_lock_irqsave, substream)
-			snd_pcm_request_sync_stop(substream);
+		snd_pcm_request_sync_stop(substream);
 		return -EBADFD;
 	}
 
+	rc = snd_pcm_lib_malloc_pages(substream, params_buffer_bytes(hw_params));
+	if (rc < 0)
+		return rc;
+	substream->runtime->buffer_changed = rc > 0;
+
 	rc = virtsnd_pcm_dev_set_params(vss, params_buffer_bytes(hw_params),
 					params_period_bytes(hw_params),
 					params_channels(hw_params),
 					params_format(hw_params),
-					params_rate(hw_params));
+					params_rate(hw_params), epoch);
 	if (rc)
 		return rc;
 
@@ -311,8 +401,18 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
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
@@ -325,103 +425,229 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 static int virtsnd_pcm_hw_free(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	int rc;
 
-	virtsnd_pcm_close_ack(substream, false);
+	guard(mutex)(&vss->lifecycle_lock);
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		vss->stopped |= vss->prepared;
+		vss->prepared = false;
+		vss->runtime_active = false;
+		vss->xfer_enabled = false;
+	}
+	rc = virtsnd_pcm_sync_stop_locked(substream);
+	cancel_work_sync(&vss->elapsed_period);
+
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			vss->runtime_active = false;
+			vss->xfer_enabled = false;
+		}
+		cancel_work_sync(&vss->elapsed_period);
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
+	snd_pcm_lib_free_pages(substream);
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
+		guard(spinlock_irqsave)(&vss->lock);
+		if (vss->resetting)
+			return -ECANCELED;
+		epoch = vss->reset_epoch;
+		stopped = vss->stopped || vss->release_required || vss->msg_count;
+		vss->prepared = false;
+		vss->preparing = true;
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
 		vss->preparing = false;
+		if (rc) {
+			vss->prepared = false;
+			vss->xfer_enabled = false;
+		}
+	}
+	if (!rc && vss->period_work_quiesced) {
+		enable_work(&vss->elapsed_period);
+		vss->period_work_quiesced = false;
+	}
+	return rc;
+}
+
+static int virtsnd_pcm_stop_device(struct virtio_pcm_substream *vss, u64 epoch)
+{
+	struct virtio_snd_msg *msg;
+	int rc;
+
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
+
+static int virtsnd_pcm_start_queue(struct virtio_pcm_substream *vss, u64 epoch)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	int rc = 0;
+
+	guard(spinlock_irqsave)(&queue->lock);
+	guard(spinlock)(&vss->lock);
+	if (vss->resetting || vss->reset_epoch != epoch)
+		return -ECANCELED;
+	if (vss->preparing)
+		return -EBADFD;
+	if (vss->stopped || !vss->prepared || vss->xfer_xrun)
+		return vss->xfer_xrun ? -EPIPE : -EBADFD;
+	if (vss->control_uncertain)
+		return -EIO;
+	if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+		rc = vss->runtime_active ? virtsnd_pcm_capture_send(vss) : -EBADFD;
 	}
+	if (!rc)
+		vss->xfer_enabled = true;
 	return rc;
 }
 
 /**
- * virtsnd_pcm_trigger() - Process command for the PCM substream.
+ * virtsnd_pcm_trigger_inner() - Process command for the PCM substream.
  * @substream: Kernel ALSA substream.
  * @command: Substream command (SNDRV_PCM_TRIGGER_XXX).
  *
@@ -429,73 +655,181 @@ static int virtsnd_pcm_prepare(struct snd_pcm_substream *substream)
  *          May take and release the tx/rx queue spinlock.
  * Return: 0 on success, -errno on failure.
  */
-static int virtsnd_pcm_trigger(struct snd_pcm_substream *substream, int command)
+static int virtsnd_pcm_trigger_inner(struct snd_pcm_substream *substream,
+				     int command)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
-	struct virtio_snd *snd = vss->snd;
-	struct virtio_snd_queue *queue;
 	struct virtio_snd_msg *msg;
 	int rc = 0;
+	bool running;
+	bool capture_stopping = false;
+	u64 capture_quiet_sequence = 0;
+
+	u64 epoch;
+
+	scoped_guard(spinlock_irqsave, &vss->lock)
+		epoch = vss->reset_epoch;
 
 	switch (command) {
 	case SNDRV_PCM_TRIGGER_START:
 	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
-		queue = virtsnd_pcm_queue(vss);
-
-		scoped_guard(spinlock_irqsave, &queue->lock) {
-			guard(spinlock)(&vss->lock);
-			if (vss->preparing || !vss->prepared)
-				return -EBADFD;
-			if (vss->stopped) {
-				snd_pcm_request_sync_stop(substream);
-				return -EBADFD;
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
+			if (vss->direction == SNDRV_PCM_STREAM_CAPTURE)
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
+		if (!rc && (vss->direction == SNDRV_PCM_STREAM_CAPTURE))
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
+			scoped_guard(spinlock_irqsave, &vss->lock) {
+				if (vss->reset_epoch == epoch && !vss->resetting &&
+				    vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+					vss->capture_stopping = capture_stopping;
+					vss->capture_quiet_sequence = capture_quiet_sequence;
+				}
+			}
+			if (substream->runtime->state != SNDRV_PCM_STATE_RUNNING) {
+				/* Failed resume rollback must leave a paused queue closed. */
+				virtsnd_pcm_trigger_failed(vss, epoch);
+			} else if (virtsnd_pcm_start_queue(vss, epoch)) {
+				virtsnd_pcm_trigger_failed(vss, epoch);
+			} else if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+				virtsnd_pcm_schedule_period_elapsed(vss);
+			}
+		}
+		return rc;
 	default:
 		return -EINVAL;
 	}
 }
 
+static int virtsnd_pcm_start_admission(struct virtio_pcm_substream *vss)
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
+/**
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
+	if (command == SNDRV_PCM_TRIGGER_START ||
+	    command == SNDRV_PCM_TRIGGER_PAUSE_RELEASE) {
+		rc = virtsnd_pcm_start_admission(vss);
+		if (rc) {
+			return rc;
+		}
+	}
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
 /**
- * virtsnd_pcm_sync_stop() - Synchronous PCM substream stop.
+ * virtsnd_pcm_release_locked() - Retire the closed PCM generation.
  * @substream: Kernel ALSA substream.
  *
  * The function can be called both from the upper level or from the driver
@@ -504,43 +838,65 @@ static int virtsnd_pcm_trigger(struct snd_pcm_substream *substream, int command)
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
+	unsigned long js = msecs_to_jiffies(virtsnd_msg_timeout_ms);
 	bool need_release;
+	long waited;
 	int rc;
+	u64 epoch;
 
-	virtsnd_pcm_block_ack(substream);
-
+	lockdep_assert_held(&vss->lifecycle_lock);
+	/* Keep late RX completions from requeuing work after cancellation. */
+	if (!vss->period_work_quiesced) {
+		disable_work_sync(&vss->elapsed_period);
+		vss->period_work_quiesced = true;
+	}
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
@@ -549,24 +905,58 @@ static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream)
 	 * Thus, we consider the absence of I/O messages in the queue as an
 	 * indication that the substream has been released.
 	 */
-	rc = wait_event_interruptible_timeout(vss->msg_empty,
-					      !virtsnd_pcm_msg_pending_num(vss),
-					      js);
-	if (rc <= 0) {
+	waited = wait_event_timeout(vss->msg_empty,
+				    !virtsnd_pcm_msg_pending_num(vss),
+				    js);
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
+		preparing = vss->preparing;
+		vss->preparing = true;
+		vss->prepared = false;
+		vss->xfer_enabled = false;
+	}
+	rc = virtsnd_pcm_release_locked(substream);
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
@@ -580,18 +970,51 @@ static snd_pcm_uframes_t
 virtsnd_pcm_pb_pointer(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
 	size_t hw_ptr;
+	bool paused_pointer = false;
+	bool defer_work = false;
 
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
+		if (!paused_pointer)
+			hw_ptr = vss->hw_ptr;
+	}
+	if (paused_pointer) {
+		if (defer_work)
+			virtsnd_pcm_schedule_period_elapsed(vss);
+		return virtsnd_pcm_cached_pointer(runtime);
 	}
 
 	return snd_pcm_indirect_playback_pointer(substream,
-		&vss->pcm_indirect,
-		hw_ptr);
+		&vss->pcm_indirect, hw_ptr);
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
@@ -607,18 +1030,78 @@ static snd_pcm_uframes_t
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
+				vss->suspended || !vss->prepared || vss->xfer_xrun;
+		} else {
+			if (!vss->runtime_active || vss->preparing ||
+			    vss->suspended || !vss->prepared)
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
@@ -738,116 +1221,397 @@ static void virtsnd_pcm_transfer_failed(struct virtio_pcm_substream *vss)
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
+static int virtsnd_pcm_pb_ack_locked(struct snd_pcm_substream *substream)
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
+			rc = virtsnd_pcm_playback_ack_validate(vss, runtime,
 							       &transfer.indirect);
-			if (rc == -EBADFD ||
-			    (rc && substream->runtime->state ==
-			     SNDRV_PCM_STATE_PAUSED))
+			if (rc == -EBADFD)
 				return -EBADFD;
 			if (!rc)
 				rc = snd_pcm_indirect_playback_transfer(substream,
-							       &transfer.indirect,
-							       virtsnd_pcm_trans_copy);
-			if (!rc)
-				rc = transfer.error;
+									&transfer.indirect,
+									virtsnd_pcm_trans_copy);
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
+		if (atomic_read(&substream->runtime->buffer_accessing) < 0)
+			return -EBADFD;
+		return 0;
+	default:
+		return -EBADFD;
+	}
+}
+
+/* The PCM lock serializes ACK with prepare's accounting reset. */
+static int virtsnd_pcm_pb_ack(struct snd_pcm_substream *substream)
+{
+	int rc;
+
+	rc = virtsnd_pcm_ack_state(substream);
+	if (rc)
+		return rc;
+	return virtsnd_pcm_pb_ack_locked(substream);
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
+		if (!runtime->min_align) {
+			return -EBADFD;
+		}
+		if (appl_diff > runtime->buffer_size)
+			return virtsnd_pcm_ack_xrun_locked(vss, runtime);
+		if (appl_diff % runtime->min_align) {
+			return -EBADFD;
+		}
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
+	return virtsnd_pcm_cp_ack_locked(substream);
+}
+
+static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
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
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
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
-
-	return snd_pcm_indirect_capture_transfer(substream, &vss->pcm_indirect,
-						 virtsnd_pcm_legacy_capture_copy);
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
 }
 
-/**
- * virtsnd_pcm_reset() - Reset PCM pointers.
- * @substream: Kernel ALSA substream.
- *
- * Context: PCM stream lock held.
- * Return: 0 on success, -errno on failure.
- */
-static int virtsnd_pcm_reset(struct snd_pcm_substream *substream)
+/* RESET can discard partial fills only after the transport returns ownership. */
+static int virtsnd_pcm_playback_reset(struct snd_pcm_substream *substream)
 {
-	return snd_pcm_lib_reset(substream);
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	size_t position;
+	int rc;
+
+	/* The PCM lock excludes new ACK submissions through the entire reset. */
+	scoped_guard(spinlock_irqsave, &queue->lock) {
+		guard(spinlock)(&vss->lock);
+		if (vss->msg_count)
+			return -EBUSY;
+	}
+	rc = snd_pcm_lib_reset(substream);
+	if (rc)
+		return rc;
+	guard(spinlock_irqsave)(&queue->lock);
+	guard(spinlock)(&vss->lock);
+	position = frames_to_bytes(runtime, runtime->status->hw_ptr) %
+		   vss->buffer_bytes;
+	vss->hw_ptr = position;
+	vss->pcm_indirect.hw_io = position;
+	vss->pcm_indirect.hw_data = position;
+	vss->pcm_indirect.sw_io = position;
+	vss->pcm_indirect.sw_data = position;
+	vss->pcm_indirect.hw_ready = 0;
+	vss->pcm_indirect.sw_ready = 0;
+	vss->pcm_indirect.appl_ptr = runtime->status->hw_ptr;
+	virtsnd_pcm_msg_reset(vss);
+	return 0;
 }
 
 /* PCM substream operators map. */
@@ -859,11 +1623,11 @@ const struct snd_pcm_ops virtsnd_pcm_ops[] = {
 		.hw_params = virtsnd_pcm_hw_params,
 		.hw_free = virtsnd_pcm_hw_free,
 		.prepare = virtsnd_pcm_prepare,
-		.reset = virtsnd_pcm_reset,
 		.trigger = virtsnd_pcm_trigger,
 		.sync_stop = virtsnd_pcm_sync_stop,
 		.pointer = virtsnd_pcm_pb_pointer,
 		.ack = virtsnd_pcm_pb_ack,
+		.reset = virtsnd_pcm_playback_reset,
 	},
 	{
 		.open = virtsnd_pcm_open,
@@ -872,10 +1636,10 @@ const struct snd_pcm_ops virtsnd_pcm_ops[] = {
 		.hw_params = virtsnd_pcm_hw_params,
 		.hw_free = virtsnd_pcm_hw_free,
 		.prepare = virtsnd_pcm_prepare,
-		.reset = virtsnd_pcm_reset,
 		.trigger = virtsnd_pcm_trigger,
 		.sync_stop = virtsnd_pcm_sync_stop,
 		.pointer = virtsnd_pcm_cp_pointer,
 		.ack = virtsnd_pcm_cp_ack,
+		.reset = virtsnd_pcm_reset,
 	},
 };

-- 
Git-157)

