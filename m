From: Joonho Lee <mynameisjune111@gmail.com>
Date: Sat, 12 Dec 2026 22:42:24 +0900
Subject: [PATCH v35 15/16] ALSA: virtio: preserve playback progress across
 pause and buffer access
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-fix-virtio-snd-recovery-final-v35-15-01f61ec0cdbd@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082949; l=18823;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=uY4Ool/zkEzCEcCgBlzurJt14J4pqFHkyewCJk9b2zw=;
 b=fCb/xtk1KZdHzxdvItd40NDtKYidm/erLJ0UqXlRShIK63ECOG1C/lgGFhQUHt1qMkxdCVuUb
 5l74RpX27AMCw7bJpvnWZgkD51GuVi7Ui34MMfZAue6053UZ4KKqO+V
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

TX completions can arrive after PAUSE closes transfer admission.
Preserve that progress and schedule catch-up when the stream resumes or
a rejected pause restores RUNNING. Cache device latency in stream-owned
state so a late completion does not need to dereference the ALSA
runtime. Clear both the cache and runtime delay on prepare and before
RESET observes the hardware pointer.

A playback pointer callback can also invoke ACK while the core has
closed buffer-access admission, after the pointer helper has already
accounted for completed hardware bytes. Track that callback context and
refill only previously committed data using pcm_indirect.appl_ptr. Keep
rejecting other ACKs while the gate is closed, and use the
snd_pcm_indirect_playback_transfer_appl_ptr() for the refill. If
runtime->control is absent, route the condition through the common
playback validator and XRUN error path rather than returning before
transfer failure handling.

Track completed bytes separately from the ring offset. When a full
ring completes, publish all but one period in the pointer callback
and schedule another observation for the remaining period. This
preserves the TX queue capacity while avoiding an ambiguous modulo
position. Continue using the ALSA pointer update for silence, drain,
stop-threshold and wakeup policy.

Check for pending progress or a latched transfer error again in the
period worker under the PCM stream lock. A queued notification can
outlive a paused RESET or an earlier pointer observation. Calling the
period helper without new progress after resume can turn equal cursors
into a false wrap when the core has backdated its pointer timestamp.

During playback RESET, identify the task that owns the pointer observation.
Linked XRUN handling can briefly release the PCM lock; unrelated pointer
callbacks must still account for progress while their ACK is rejected by
the core buffer-access gate.

The final candidate was tested on ARM64 QEMU with KASAN and lockdep.
RW/MMAP boundary pause, release, HWSYNC/poll, drop and reopen passed
with two- and eight-period rings. RW/MMAP also passed accepted RESET
from PREPARED followed by DRAIN and reopen, and accepted RESET while
RUNNING after the full 2,048-frame buffer became available.

A separate paired RW/MMAP gate fixture reproduced the baseline failure.
The generic ALSA indirect helper invokes ACK for each pointer callback
but masks its internal -EBADFD. Once hw_ptr == hw_io with no completion
outstanding, virtio period-work progress suppresses further callbacks,
so there is no ACK to retry the refill. Baseline stopped after 3,072
completed bytes with 1,024 bytes in sw_ready. The candidate drained
sw_ready and completed 4,096 bytes without any further client ACK. A
test-only hook changed appl_ptr to 2,560 while only 2,048 frames were
committed; the candidate refilled only committed data. The hostile
mutation used a test-only kernel hook because ARM64 control-page mmap is
unsupported. KASAN and lockdep reported no diagnostics.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 sound/virtio/virtio_pcm.c     |   6 +++
 sound/virtio/virtio_pcm.h     |  25 +++++++++-
 sound/virtio/virtio_pcm_msg.c |  17 ++++---
 sound/virtio/virtio_pcm_ops.c | 111 ++++++++++++++++++++++++++++++++++--------
 4 files changed, 129 insertions(+), 30 deletions(-)

diff --git a/sound/virtio/virtio_pcm.c b/sound/virtio/virtio_pcm.c
index 71dd781ca..3f3f30437 100644
--- a/sound/virtio/virtio_pcm.c
+++ b/sound/virtio/virtio_pcm.c
@@ -338,6 +338,12 @@ static void virtsnd_pcm_period_elapsed(struct work_struct *work)
 	}
 
 	if (vss->direction != SNDRV_PCM_STREAM_CAPTURE) {
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (!vss->xfer_xrun && !vss->playback_period_pending &&
+			    !vss->playback_pending_bytes)
+				return;
+			vss->playback_period_pending = false;
+		}
 		snd_pcm_period_elapsed_under_stream_lock(substream);
 		return;
 	}
diff --git a/sound/virtio/virtio_pcm.h b/sound/virtio/virtio_pcm.h
index 7328a3fc9..d16c2061d 100644
--- a/sound/virtio/virtio_pcm.h
+++ b/sound/virtio/virtio_pcm.h
@@ -17,6 +17,7 @@
 struct virtio_pcm;
 struct virtio_pcm_msg;
 struct page;
+struct task_struct;
 
 enum virtio_pcm_pause_restart_state {
 	VIRTSND_PCM_PAUSE_RESTART_NONE,
@@ -52,7 +53,10 @@ enum virtio_pcm_pause_restart_state {
  * @lock: Spinlock that protects fields shared by interrupt handlers and
  *        substream operators, including @stopped.
  * @buffer_bytes: Current buffer size in bytes.
- * @hw_ptr: Substream hardware pointer value in bytes [0 ... buffer_bytes).
+ * @hw_ptr: Capture hardware pointer in bytes [0 ... buffer_bytes).
+ * @playback_period_pending: A TX completion still needs a period notification.
+ * @playback_pending_bytes: Completed playback bytes not yet reported to ALSA.
+ * @playback_latency_bytes: Device delay cached independently of the ALSA runtime.
  * @capture_ready: Managed-mode bytes copied but not yet acknowledged by ALSA;
  *                 always zero in free-running mode.
  * @capture_boundary: ALSA boundary captured for this prepared epoch.
@@ -82,6 +86,11 @@ enum virtio_pcm_pause_restart_state {
  * @release_required: Successful PREPARE still needs a successful RELEASE.
  * @control_uncertain: Native control result requires device reset before reuse.
  * @capture_reset_observing: Reclaim staged samples during RESET pointer capture.
+ * @indirect_reset_owner: Task observing the playback pointer during RESET.
+ *                        Protected by the PCM stream lock; RESET may briefly
+ *                        release that lock during linked XRUN handling.
+ * @playback_pointer_active: Internal playback ACK context; protected by the
+ *                           PCM stream lock.
  * @suspended: True if the substream is suspended and must be reconfigured on
  *             the device side at resume.
  * @pause_restart_state: Device-side state for opt-in pause compatibility.
@@ -109,6 +118,9 @@ struct virtio_pcm_substream {
 	bool resetting;
 	size_t buffer_bytes;
 	size_t hw_ptr;
+	size_t playback_pending_bytes;
+	bool playback_period_pending;
+	u32 playback_latency_bytes;
 	size_t capture_ready;
 	snd_pcm_uframes_t capture_boundary;
 	u64 capture_copied_total;
@@ -136,6 +148,8 @@ struct virtio_pcm_substream {
 	bool release_required;
 	bool control_uncertain;
 	bool capture_reset_observing;
+	struct task_struct *indirect_reset_owner;
+	bool playback_pointer_active;
 	bool suspended;
 	enum virtio_pcm_pause_restart_state pause_restart_state;
 	struct virtio_pcm_msg **msgs;
@@ -168,6 +182,15 @@ virtsnd_pcm_schedule_period_elapsed(struct virtio_pcm_substream *vss)
 	return schedule_work(&vss->elapsed_period);
 }
 
+/* Caller holds the PCM stream lock so RESET cannot rebase these cursors. */
+static inline bool
+virtsnd_pcm_playback_progress_pending(struct virtio_pcm_substream *vss)
+{
+	guard(spinlock_irqsave)(&vss->lock);
+	return vss->xfer_xrun || vss->playback_period_pending ||
+	       vss->playback_pending_bytes;
+}
+
 /*
  * ALSA may observe a subperiod tail before its period callback. Keep actual
  * unread occupancy separate from pointer observations and notification state;
diff --git a/sound/virtio/virtio_pcm_msg.c b/sound/virtio/virtio_pcm_msg.c
index d80c466b5..6a43d55e2 100644
--- a/sound/virtio/virtio_pcm_msg.c
+++ b/sound/virtio/virtio_pcm_msg.c
@@ -1165,21 +1165,22 @@ static void virtsnd_pcm_msg_complete(struct virtio_pcm_msg *msg,
 	}
 	completed_bytes = msg->length;
 	latency_bytes = le32_to_cpu(msg->status->latency_bytes);
-	vss->hw_ptr += completed_bytes;
-	if (vss->hw_ptr >= vss->buffer_bytes)
-		vss->hw_ptr -= vss->buffer_bytes;
+	if (completed_bytes > vss->buffer_bytes - vss->playback_pending_bytes)
+		vss->xfer_xrun = true;
+	else {
+		vss->playback_pending_bytes += completed_bytes;
+		vss->playback_period_pending = true;
+	}
 
 	msg->length = 0;
 
 	/* Keep latched errors until prepare establishes a fresh epoch. */
 	vss->msg_count--;
 
-	if (vss->xfer_enabled) {
-		struct snd_pcm_runtime *runtime = vss->substream->runtime;
-
-		runtime->delay = bytes_to_frames(runtime, latency_bytes);
+	/* A queued request can outlive the ALSA runtime after hw_free. */
+	vss->playback_latency_bytes = latency_bytes;
+	if (vss->prepared && !vss->preparing)
 		virtsnd_pcm_schedule_period_elapsed(vss);
-	}
 	if (!vss->msg_count)
 		wake_up_all(&vss->msg_empty);
 }
diff --git a/sound/virtio/virtio_pcm_ops.c b/sound/virtio/virtio_pcm_ops.c
index 7be4962a7..42bafb2e5 100644
--- a/sound/virtio/virtio_pcm_ops.c
+++ b/sound/virtio/virtio_pcm_ops.c
@@ -5,6 +5,7 @@
  */
 #include <linux/moduleparam.h>
 #include <linux/overflow.h>
+#include <linux/sched.h>
 #include <linux/spinlock.h>
 #include <sound/pcm_params.h>
 
@@ -529,7 +530,8 @@ static int virtsnd_pcm_hw_params(struct snd_pcm_substream *substream,
 
 	guard(mutex)(&vss->lifecycle_lock);
 	/* Fixed descriptors require whole-byte periods covering the buffer. */
-	if (check_mul_overflow((size_t)params_periods(hw_params),
+	if (params_periods(hw_params) < 2 ||
+	    check_mul_overflow((size_t)params_periods(hw_params),
 			       (size_t)params_period_bytes(hw_params),
 			       &period_buffer_bytes) ||
 	    period_buffer_bytes != params_buffer_bytes(hw_params) ||
@@ -764,6 +766,12 @@ static int virtsnd_pcm_prepare_locked(struct snd_pcm_substream *substream)
 		memset(&vss->pcm_indirect, 0, sizeof(vss->pcm_indirect));
 		vss->pcm_indirect.sw_buffer_size = vss->buffer_bytes;
 		vss->pcm_indirect.hw_buffer_size = vss->buffer_bytes;
+		if (vss->direction == SNDRV_PCM_STREAM_PLAYBACK) {
+			vss->playback_pending_bytes = 0;
+			vss->playback_period_pending = false;
+			vss->playback_latency_bytes = 0;
+			substream->runtime->delay = 0;
+		}
 		if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
 			vss->capture_boundary = substream->runtime->boundary;
 			rc = virtsnd_pcm_capture_refresh_mode_locked(vss,
@@ -1182,7 +1190,8 @@ static int virtsnd_pcm_trigger_inner(struct snd_pcm_substream *substream,
 		}
 
 		if (running) {
-			if (vss->direction == SNDRV_PCM_STREAM_CAPTURE)
+			if (vss->direction == SNDRV_PCM_STREAM_CAPTURE ||
+			    virtsnd_pcm_playback_progress_pending(vss))
 				virtsnd_pcm_schedule_period_elapsed(vss);
 			return 0;
 		}
@@ -1204,7 +1213,8 @@ static int virtsnd_pcm_trigger_inner(struct snd_pcm_substream *substream,
 				return -ECANCELED;
 			vss->device_running = true;
 		}
-		if (!rc && (vss->direction == SNDRV_PCM_STREAM_CAPTURE))
+		if (!rc && (vss->direction == SNDRV_PCM_STREAM_CAPTURE ||
+			    virtsnd_pcm_playback_progress_pending(vss)))
 			virtsnd_pcm_schedule_period_elapsed(vss);
 		return rc;
 	case SNDRV_PCM_TRIGGER_SUSPEND:
@@ -1254,7 +1264,8 @@ static int virtsnd_pcm_trigger_inner(struct snd_pcm_substream *substream,
 				virtsnd_pcm_trigger_failed(vss, epoch);
 			} else if (virtsnd_pcm_start_queue(vss, epoch)) {
 				virtsnd_pcm_trigger_failed(vss, epoch);
-			} else if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+			} else if (vss->direction == SNDRV_PCM_STREAM_CAPTURE ||
+				   virtsnd_pcm_playback_progress_pending(vss)) {
 				virtsnd_pcm_schedule_period_elapsed(vss);
 			}
 		}
@@ -1588,9 +1599,11 @@ virtsnd_pcm_pb_pointer(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
 	struct snd_pcm_runtime *runtime = substream->runtime;
+	snd_pcm_uframes_t position;
 	size_t hw_ptr;
 	bool paused_pointer = false;
 	bool defer_work = false;
+	bool full_ring = false;
 
 	scoped_guard(spinlock_irqsave, &vss->lock) {
 		if (runtime->state == SNDRV_PCM_STATE_PAUSED) {
@@ -1603,8 +1616,30 @@ virtsnd_pcm_pb_pointer(struct snd_pcm_substream *substream)
 		} else if (!vss->prepared || vss->preparing || vss->xfer_xrun) {
 			return SNDRV_PCM_POS_XRUN;
 		}
-		if (!paused_pointer)
-			hw_ptr = vss->hw_ptr;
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
+			hw_ptr = rec->hw_io + bytes;
+			if (hw_ptr >= vss->buffer_bytes)
+				hw_ptr -= vss->buffer_bytes;
+		}
+		runtime->delay = bytes_to_frames(runtime, vss->playback_latency_bytes);
 	}
 	if (paused_pointer) {
 		if (defer_work)
@@ -1612,8 +1647,13 @@ virtsnd_pcm_pb_pointer(struct snd_pcm_substream *substream)
 		return virtsnd_pcm_cached_pointer(runtime);
 	}
 
-	return snd_pcm_indirect_playback_pointer(substream,
-		&vss->pcm_indirect, hw_ptr);
+	vss->playback_pointer_active = true;
+	position = snd_pcm_indirect_playback_pointer(substream,
+						     &vss->pcm_indirect, hw_ptr);
+	vss->playback_pointer_active = false;
+	if (full_ring && position != SNDRV_PCM_POS_XRUN)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+	return position;
 }
 
 /* Caller holds vss->lock. */
@@ -1737,9 +1777,9 @@ struct virtsnd_pcm_transfer {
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
@@ -1753,7 +1793,7 @@ static int virtsnd_pcm_playback_ack_validate(struct virtio_pcm_substream *vss,
 	unsigned int hw_queue_size;
 
 	if (!runtime->control || !runtime->boundary ||
-	    runtime->control->appl_ptr >= runtime->boundary ||
+	    appl_ptr >= runtime->boundary ||
 	    rec->appl_ptr >= runtime->boundary)
 		return -EPIPE;
 
@@ -1768,7 +1808,6 @@ static int virtsnd_pcm_playback_ack_validate(struct virtio_pcm_substream *vss,
 		return -EPIPE;
 
 	/* Match the indirect helper's appl_ptr boundary-wrap calculation. */
-	appl_ptr = runtime->control->appl_ptr;
 	if (appl_ptr >= rec->appl_ptr) {
 		appl_diff = appl_ptr - rec->appl_ptr;
 	} else {
@@ -1860,7 +1899,8 @@ static int virtsnd_pcm_ack_xrun_locked(struct virtio_pcm_substream *vss,
 	return -EPIPE;
 }
 
-static int virtsnd_pcm_pb_ack_locked(struct snd_pcm_substream *substream)
+static int virtsnd_pcm_pb_ack_locked(struct snd_pcm_substream *substream,
+				     snd_pcm_uframes_t appl_ptr)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
 	struct snd_pcm_runtime *runtime = substream->runtime;
@@ -1884,13 +1924,13 @@ static int virtsnd_pcm_pb_ack_locked(struct snd_pcm_substream *substream)
 				return -EBADFD;
 			transfer.indirect = vss->pcm_indirect;
 			rc = virtsnd_pcm_playback_ack_validate(vss, runtime,
-							       &transfer.indirect);
+							       &transfer.indirect, appl_ptr);
 			if (rc == -EBADFD)
 				return -EBADFD;
 			if (!rc)
-				rc = snd_pcm_indirect_playback_transfer(substream,
-									&transfer.indirect,
-									virtsnd_pcm_trans_copy);
+				rc = snd_pcm_indirect_playback_transfer_appl_ptr(
+					substream, &transfer.indirect,
+					virtsnd_pcm_trans_copy, appl_ptr);
 		}
 		if (!rc)
 			rc = transfer.error;
@@ -1926,8 +1966,6 @@ static int virtsnd_pcm_ack_state(struct snd_pcm_substream *substream)
 	case SNDRV_PCM_STATE_RUNNING:
 	case SNDRV_PCM_STATE_PAUSED:
 	case SNDRV_PCM_STATE_DRAINING:
-		if (atomic_read(&substream->runtime->buffer_accessing) < 0)
-			return -EBADFD;
 		return 0;
 	default:
 		return -EBADFD;
@@ -1937,12 +1975,36 @@ static int virtsnd_pcm_ack_state(struct snd_pcm_substream *substream)
 /* The PCM lock serializes ACK with prepare's accounting reset. */
 static int virtsnd_pcm_pb_ack(struct snd_pcm_substream *substream)
 {
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	struct snd_pcm_runtime *runtime = substream->runtime;
+	snd_pcm_uframes_t appl_ptr;
 	int rc;
 
 	rc = virtsnd_pcm_ack_state(substream);
 	if (rc)
 		return rc;
-	return virtsnd_pcm_pb_ack_locked(substream);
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
 }
 
 static int virtsnd_pcm_capture_ack(struct virtio_pcm_substream *vss,
@@ -2069,6 +2131,8 @@ static int virtsnd_pcm_cp_ack(struct snd_pcm_substream *substream)
 	rc = virtsnd_pcm_ack_state(substream);
 	if (rc)
 		return rc;
+	if (snd_pcm_buffer_access_blocked(substream->runtime))
+		return -EBADFD;
 	return virtsnd_pcm_cp_ack_locked(substream);
 }
 
@@ -2225,15 +2289,20 @@ static int virtsnd_pcm_playback_reset(struct snd_pcm_substream *substream)
 		guard(spinlock)(&vss->lock);
 		if (vss->msg_count)
 			return -EBUSY;
+		vss->playback_latency_bytes = 0;
+		runtime->delay = 0;
 	}
+	WRITE_ONCE(vss->indirect_reset_owner, current);
 	rc = snd_pcm_lib_reset(substream);
+	WRITE_ONCE(vss->indirect_reset_owner, NULL);
 	if (rc)
 		return rc;
 	guard(spinlock_irqsave)(&queue->lock);
 	guard(spinlock)(&vss->lock);
 	position = frames_to_bytes(runtime, runtime->status->hw_ptr) %
 		   vss->buffer_bytes;
-	vss->hw_ptr = position;
+	vss->playback_pending_bytes = 0;
+	vss->playback_period_pending = false;
 	vss->pcm_indirect.hw_io = position;
 	vss->pcm_indirect.hw_data = position;
 	vss->pcm_indirect.sw_io = position;

-- 
Git-157)

