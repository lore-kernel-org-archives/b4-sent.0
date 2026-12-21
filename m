From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:36 +0900
Subject: [PATCH v36 15/16] ALSA: virtio: reprepare capture on resume for
 Apple VZ
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-15-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=28592;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=ZipgkxCVbRZcDFHrREdknCgCjfT/Zyoz/XPdYDjvPFU=;
 b=dHXuRHNt/ETS0rGJkMRRF5WY4ZHyYoV/y+A4idaRrmyTfESjC7ZFBhNMFTXlMNAYb+caa7IZd
 Mk/XPW4VYNOBqthzukR7aQrgH58cdVZS5ipT6/HlZhIvDwtTVmGaxLI
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Apple VZ can acknowledge START after STOP without returning more
capture buffers. Release on PAUSE and prepare again before resuming on
detected Apple VZ guests. Allow an explicit override in either
direction.

Use a single pending state for serialized commands. Keep the previous
and target states until the reply is known. Share STOP and PREPARE
submission while retaining the stricter resume admission check.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 sound/virtio/virtio_card.c    |   1 +
 sound/virtio/virtio_card.h    |   2 +
 sound/virtio/virtio_pcm.c     |  22 ++
 sound/virtio/virtio_pcm.h     |  19 ++
 sound/virtio/virtio_pcm_ops.c | 593 +++++++++++++++++++++++++++++++++++++++++-
 5 files changed, 627 insertions(+), 10 deletions(-)

diff --git a/sound/virtio/virtio_card.c b/sound/virtio/virtio_card.c
index 49bd8f6c3fa6caede544373134256754ddeebfeb..0a056430adf2aa1b3d6743737d141ed8b0effdbe 100644
--- a/sound/virtio/virtio_card.c
+++ b/sound/virtio/virtio_card.c
@@ -452,6 +452,7 @@ static void virtsnd_cancel_period_work(struct virtio_snd *snd)
 		guard(spinlock_irqsave)(&vss->lock);
 		vss->stopped = false;
 		vss->xfer_xrun = false;
+		vss->pause_restart_state = VIRTSND_PCM_PAUSE_RESTART_NONE;
 	}
 }
 
diff --git a/sound/virtio/virtio_card.h b/sound/virtio/virtio_card.h
index 4be600629ac2c66e6745b2d1dd8a187f627c1d0d..e574b785962b30893eb029769fe0a18386b2f52b 100644
--- a/sound/virtio/virtio_card.h
+++ b/sound/virtio/virtio_card.h
@@ -49,6 +49,7 @@ struct virtio_kctl {
  * @card: ALSA sound card.
  * @ctl_msgs: Pending control request list.
  * @rx_work: Drain completed capture requests outside hard IRQ context.
+ * @capture_pause_restart: Release and reprepare capture across PAUSE.
  * @capture_refills: Streams awaiting RX refill, protected by the RX queue lock.
  * @ctl_msgs_blocked: Control requests are blocked during teardown or suspend.
  * @event_vq_enabled: Event callbacks may dispatch, protected by the event queue lock.
@@ -72,6 +73,7 @@ struct virtio_snd {
 	struct list_head ctl_msgs;
 	struct work_struct rx_work;
 	struct list_head capture_refills;
+	bool capture_pause_restart;
 	bool ctl_msgs_blocked;
 	bool event_vq_enabled;
 	struct virtio_snd_event *event_msgs;
diff --git a/sound/virtio/virtio_pcm.c b/sound/virtio/virtio_pcm.c
index 54dc73727e675d12d5a60e8ed9cafae2c6942d9c..f2eaa6c3b52851274ccc4a90f4bec76d8b90d776 100644
--- a/sound/virtio/virtio_pcm.c
+++ b/sound/virtio/virtio_pcm.c
@@ -4,10 +4,31 @@
  * Copyright (C) 2021 OpenSynergy GmbH
  */
 #include <linux/moduleparam.h>
+#include <linux/of.h>
 #include <linux/virtio_config.h>
 
 #include "virtio_card.h"
 
+static int capture_pause_restart = -1;
+module_param(capture_pause_restart, bint, 0444);
+MODULE_PARM_DESC(capture_pause_restart,
+		 "Release and reprepare capture on pause (default: auto, 0: off, 1: on)");
+
+/* Apple VZ can acknowledge START after STOP without returning RX buffers. */
+static bool virtsnd_capture_needs_restart(void)
+{
+	struct device_node *node;
+	bool restart;
+
+	if (capture_pause_restart >= 0)
+		return capture_pause_restart;
+
+	node = of_find_node_by_path("/hypervisor");
+	restart = node && of_device_is_compatible(node, "apple,virtualization-generic-platform");
+	of_node_put(node);
+	return restart;
+}
+
 static u32 pcm_buffer_ms = 160;
 module_param(pcm_buffer_ms, uint, 0644);
 MODULE_PARM_DESC(pcm_buffer_ms, "PCM substream buffer time in milliseconds");
@@ -442,6 +463,7 @@ int virtsnd_pcm_parse_cfg(struct virtio_snd *snd)
 	if (!snd->nsubstreams)
 		return 0;
 
+	snd->capture_pause_restart = virtsnd_capture_needs_restart();
 	snd->substreams = devm_kzalloc_objs(&vdev->dev, *snd->substreams,
 					    snd->nsubstreams);
 	if (!snd->substreams)
diff --git a/sound/virtio/virtio_pcm.h b/sound/virtio/virtio_pcm.h
index 3fb49c23b8e61bc8aacbbe307b057b072ae1ec90..2e76eab5744f23fa8f063d3f7e42c5594153cc3c 100644
--- a/sound/virtio/virtio_pcm.h
+++ b/sound/virtio/virtio_pcm.h
@@ -19,6 +19,19 @@ struct virtio_pcm_msg;
 struct page;
 struct task_struct;
 
+enum virtio_pcm_pause_restart_state {
+	VIRTSND_PCM_PAUSE_RESTART_NONE,
+	/* A single outstanding command selects the previous or next state. */
+	VIRTSND_PCM_PAUSE_RESTART_PENDING,
+	VIRTSND_PCM_PAUSE_RESTART_CONFIGURED,
+	VIRTSND_PCM_PAUSE_RESTART_PREPARED,
+	VIRTSND_PCM_PAUSE_RESTART_RUNNING,
+	VIRTSND_PCM_PAUSE_RESTART_STOPPED,
+	VIRTSND_PCM_PAUSE_RESTART_RELEASE_SENT,
+	VIRTSND_PCM_PAUSE_RESTART_RELEASED,
+	VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED,
+};
+
 /**
  * struct virtio_pcm_substream - VirtIO PCM substream.
  * @snd: VirtIO sound device.
@@ -84,6 +97,9 @@ struct task_struct;
  *                           PCM stream lock.
  * @suspended: True if the substream is suspended and must be reconfigured on
  *             the device side at resume.
+ * @pause_restart_state: Capture state across release and reprepare.
+ * @restart_previous: State to restore on a rejected delayed command.
+ * @restart_next: State to publish on a successful delayed command.
  * @msgs: Allocated I/O messages.
  * @nmsgs: Number of allocated I/O messages.
  * @msg_count: Number of pending I/O messages in the virtqueue.
@@ -147,6 +163,9 @@ struct virtio_pcm_substream {
 	struct task_struct *indirect_reset_owner;
 	bool playback_pointer_active;
 	bool suspended;
+	enum virtio_pcm_pause_restart_state pause_restart_state;
+	enum virtio_pcm_pause_restart_state restart_previous;
+	enum virtio_pcm_pause_restart_state restart_next;
 	struct virtio_pcm_msg **msgs;
 	unsigned int nmsgs;
 	unsigned int msg_count;
diff --git a/sound/virtio/virtio_pcm_ops.c b/sound/virtio/virtio_pcm_ops.c
index a0bb3d26556eac54d23b4b782f67e4a0548bc24c..115e92c4d2b09baf464a16ab95326182084311a1 100644
--- a/sound/virtio/virtio_pcm_ops.c
+++ b/sound/virtio/virtio_pcm_ops.c
@@ -110,6 +110,7 @@ static const struct virtsnd_a2v_rate g_a2v_rate_map[] = {
 
 static int virtsnd_pcm_sync_stop(struct snd_pcm_substream *substream);
 static int virtsnd_pcm_sync_stop_locked(struct snd_pcm_substream *substream);
+static int virtsnd_pcm_pause_restart_sync_stop(struct snd_pcm_substream *substream);
 
 static void virtsnd_pcm_trigger_failed(struct virtio_pcm_substream *vss,
 				       u64 epoch)
@@ -130,6 +131,13 @@ static void virtsnd_pcm_trigger_failed(struct virtio_pcm_substream *vss,
 		virtsnd_pcm_schedule_period_elapsed(vss);
 }
 
+static bool
+virtsnd_pcm_pause_restart_enabled(struct virtio_pcm_substream *vss)
+{
+	return vss->snd->capture_pause_restart &&
+	       vss->direction == SNDRV_PCM_STREAM_CAPTURE;
+}
+
 /* A late control reply gets one shared wait window across PCM callbacks. */
 #define VIRTSND_PCM_SETTLE_TIMEOUTS	4
 
@@ -181,7 +189,10 @@ void virtsnd_pcm_ctl_settle_locked(struct virtio_pcm_substream *vss, u64 epoch,
 		if (vss->resetting || vss->reset_epoch != epoch ||
 		    !vss->control_late)
 			return;
-		if (!status) {
+		if (virtsnd_pcm_pause_restart_enabled(vss)) {
+			vss->pause_restart_state = status ? vss->restart_previous :
+							   vss->restart_next;
+		} else if (!status) {
 			switch (command) {
 			case VIRTIO_SND_R_PCM_PREPARE:
 				vss->release_required = true;
@@ -329,6 +340,90 @@ static int virtsnd_pcm_control_settle(struct virtio_pcm_substream *vss)
 	return -EIO;
 }
 
+static int
+virtsnd_pcm_pause_restart_send(struct virtio_pcm_substream *vss,
+			       struct virtio_snd_msg *msg,
+			       unsigned long allowed_states,
+			       enum virtio_pcm_pause_restart_state success_state)
+{
+	enum virtio_pcm_pause_restart_state state;
+	bool pending = false;
+	u64 epoch = virtsnd_ctl_msg_pcm_epoch(msg);
+	int rc;
+
+	if (!virtsnd_pcm_pause_restart_enabled(vss))
+		return virtsnd_pcm_send_sync(vss, msg);
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		state = vss->pause_restart_state;
+		if (vss->resetting || vss->reset_epoch != epoch) {
+			rc = -ECANCELED;
+		} else if (vss->control_uncertain ||
+			   state == VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED) {
+			rc = -EIO;
+		} else if (state == VIRTSND_PCM_PAUSE_RESTART_PENDING) {
+			vss->pause_restart_state =
+				VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED;
+			rc = -EIO;
+		} else if (!(allowed_states & BIT(state))) {
+			rc = -EBADFD;
+		} else {
+			vss->restart_previous = state;
+			vss->restart_next = success_state;
+			vss->pause_restart_state = VIRTSND_PCM_PAUSE_RESTART_PENDING;
+			rc = 0;
+		}
+	}
+
+	if (rc) {
+		virtsnd_ctl_msg_unref(msg);
+		return rc;
+	}
+
+	rc = virtsnd_pcm_send_control(vss, msg, &pending);
+	/* The reply may already have settled before the sender runs again. */
+	if (pending)
+		return rc;
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->reset_epoch != epoch || vss->resetting)
+			return -ECANCELED;
+		if (vss->pause_restart_state != VIRTSND_PCM_PAUSE_RESTART_PENDING) {
+			vss->pause_restart_state =
+				VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED;
+			if (!rc)
+				rc = -EIO;
+		} else if (rc) {
+			vss->pause_restart_state = state;
+		} else {
+			vss->pause_restart_state = success_state;
+		}
+	}
+
+	return rc;
+}
+
+static void
+virtsnd_pcm_pause_restart_fail(struct virtio_pcm_substream *vss,
+			       bool reset_required, u64 epoch)
+{
+	bool notify_xrun;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return;
+		notify_xrun = vss->runtime_active;
+		vss->xfer_enabled = false;
+		vss->stopped = true;
+		vss->xfer_xrun = true;
+		if (reset_required)
+			vss->pause_restart_state =
+				VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED;
+	}
+	if (notify_xrun)
+		virtsnd_pcm_schedule_period_elapsed(vss);
+	snd_pcm_request_sync_stop(vss->substream);
+}
+
 static void virtsnd_pcm_quiesce_period_work(struct virtio_pcm_substream *vss)
 {
 	lockdep_assert_held(&vss->lifecycle_lock);
@@ -338,16 +433,23 @@ static void virtsnd_pcm_quiesce_period_work(struct virtio_pcm_substream *vss)
 	vss->period_work_quiesced = true;
 }
 
-static int virtsnd_pcm_dev_prepare(struct virtio_pcm_substream *vss, u64 epoch)
+static int virtsnd_pcm_dev_prepare(struct virtio_pcm_substream *vss, u64 epoch,
+				   bool resume)
 {
+	unsigned long allowed = BIT(VIRTSND_PCM_PAUSE_RESTART_RELEASED);
 	struct virtio_snd_msg *msg;
 
+	if (!resume)
+		allowed |= BIT(VIRTSND_PCM_PAUSE_RESTART_CONFIGURED) |
+			   BIT(VIRTSND_PCM_PAUSE_RESTART_STOPPED) |
+			   BIT(VIRTSND_PCM_PAUSE_RESTART_PREPARED);
 	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_PREPARE,
 					GFP_KERNEL, epoch);
 	if (!msg)
 		return -ENOMEM;
 
-	return virtsnd_pcm_send_sync(vss, msg);
+	return virtsnd_pcm_pause_restart_send(vss, msg, allowed,
+		VIRTSND_PCM_PAUSE_RESTART_PREPARED);
 }
 
 /* Do not enter the freezer with a PCM lifecycle lock held. */
@@ -371,6 +473,54 @@ static long virtsnd_pcm_wait_empty(struct virtio_pcm_substream *vss,
 	return 0;
 }
 
+static int virtsnd_pcm_release_wait(struct virtio_pcm_substream *vss, u64 epoch)
+{
+	unsigned long js = virtsnd_control_timeout();
+	long waited;
+
+	waited = virtsnd_pcm_wait_empty(vss, js);
+	guard(spinlock_irqsave)(&vss->lock);
+	if (vss->resetting || vss->reset_epoch != epoch)
+		return -ECANCELED;
+	if (waited < 0)
+		return waited;
+	if (!waited || vss->msg_count ||
+	    vss->pause_restart_state != VIRTSND_PCM_PAUSE_RESTART_RELEASE_SENT)
+		return -ETIMEDOUT;
+	vss->prepared = false;
+	vss->release_required = false;
+	vss->pause_restart_state = VIRTSND_PCM_PAUSE_RESTART_RELEASED;
+	return 0;
+}
+
+static int
+virtsnd_pcm_pause_release_flush(struct virtio_pcm_substream *vss,
+				unsigned long allowed_states, u64 epoch)
+{
+	struct virtio_snd_msg *msg;
+	int rc;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+	}
+	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_RELEASE,
+					GFP_KERNEL, epoch);
+	if (!msg)
+		return -ENOMEM;
+	rc = virtsnd_pcm_pause_restart_send(vss, msg, allowed_states,
+			VIRTSND_PCM_PAUSE_RESTART_RELEASE_SENT);
+	if (rc)
+		return rc;
+	return virtsnd_pcm_release_wait(vss, epoch);
+}
+
+static void virtsnd_pcm_pause_restart_failed(struct virtio_pcm_substream *vss,
+					     u64 epoch)
+{
+	virtsnd_pcm_pause_restart_fail(vss, false, epoch);
+}
+
 /* The PCM stream lock is held; defer a paused XRUN until resume commits. */
 static bool virtsnd_pcm_defer_resume_xrun(struct virtio_pcm_substream *vss,
 					 u64 epoch)
@@ -526,7 +676,13 @@ static int virtsnd_pcm_dev_set_params(struct virtio_pcm_substream *vss,
 		request->features |=
 			cpu_to_le32(1U << VIRTIO_SND_PCM_F_EVT_XRUNS);
 
-	return virtsnd_pcm_send_sync(vss, msg);
+	return virtsnd_pcm_pause_restart_send(vss, msg,
+		BIT(VIRTSND_PCM_PAUSE_RESTART_NONE) |
+		BIT(VIRTSND_PCM_PAUSE_RESTART_CONFIGURED) |
+		BIT(VIRTSND_PCM_PAUSE_RESTART_PREPARED) |
+		BIT(VIRTSND_PCM_PAUSE_RESTART_STOPPED) |
+		BIT(VIRTSND_PCM_PAUSE_RESTART_RELEASED),
+		VIRTSND_PCM_PAUSE_RESTART_CONFIGURED);
 }
 
 /*
@@ -751,6 +907,7 @@ static int virtsnd_pcm_prepare_locked(struct snd_pcm_substream *substream)
 {
 	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
 	struct virtio_device *vdev = vss->snd->vdev;
+	bool pause_restart = virtsnd_pcm_pause_restart_enabled(vss);
 	bool free_running;
 	int rc;
 	bool stopped;
@@ -793,6 +950,18 @@ static int virtsnd_pcm_prepare_locked(struct snd_pcm_substream *substream)
 		suspended = vss->suspended;
 	}
 
+	if (pause_restart) {
+		enum virtio_pcm_pause_restart_state state;
+
+		scoped_guard(spinlock_irqsave, &vss->lock)
+			state = vss->pause_restart_state;
+		if (state == VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED ||
+		    state == VIRTSND_PCM_PAUSE_RESTART_PENDING) {
+			virtsnd_pcm_pause_restart_fail(vss, true, epoch);
+			return -EIO;
+		}
+	}
+
 	scoped_guard(spinlock_irqsave, &vss->lock)
 		stopped = vss->stopped;
 	if (stopped) {
@@ -817,12 +986,17 @@ static int virtsnd_pcm_prepare_locked(struct snd_pcm_substream *substream)
 		rc = virtsnd_pcm_dev_set_params(vss, buffer_bytes, period_bytes,
 						runtime->channels,
 						runtime->format, runtime->rate, epoch);
-		if (rc)
+		if (rc) {
+			if (pause_restart && rc != -ECANCELED)
+				virtsnd_pcm_pause_restart_fail(vss, false, epoch);
 			return rc;
+		}
 	}
 
-	rc = virtsnd_pcm_dev_prepare(vss, epoch);
+	rc = virtsnd_pcm_dev_prepare(vss, epoch, false);
 	if (rc) {
+		if (pause_restart && rc != -ECANCELED)
+			virtsnd_pcm_pause_restart_fail(vss, false, epoch);
 		scoped_guard(spinlock_irqsave, &vss->lock) {
 			if (vss->reset_epoch == epoch && !vss->resetting) {
 				vss->xfer_xrun = true;
@@ -894,6 +1068,262 @@ static int virtsnd_pcm_prepare(struct snd_pcm_substream *substream)
 	return rc;
 }
 
+static int virtsnd_pcm_pause_restart_start(struct virtio_pcm_substream *vss,
+					   bool resume)
+{
+	struct virtio_snd_queue *queue = virtsnd_pcm_queue(vss);
+	struct virtio_snd_msg *msg;
+	enum virtio_pcm_pause_restart_state state;
+	bool reset_required;
+	bool invalid_state;
+	bool xrun;
+	int rc = 0;
+	u64 epoch;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting)
+			return -ECANCELED;
+		if (vss->preparing)
+			return -EBADFD;
+		epoch = vss->reset_epoch;
+		state = vss->pause_restart_state;
+		xrun = vss->xfer_xrun;
+		vss->capture_stopping = false;
+		reset_required =
+			state == VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED ||
+			state == VIRTSND_PCM_PAUSE_RESTART_PENDING;
+		invalid_state =
+			(resume &&
+			 (state != VIRTSND_PCM_PAUSE_RESTART_RELEASED ||
+			  !vss->stopped || vss->msg_count ||
+			  !vss->runtime_active)) ||
+			(!resume &&
+			 (state != VIRTSND_PCM_PAUSE_RESTART_PREPARED ||
+			  vss->stopped));
+	}
+	if (reset_required) {
+		virtsnd_pcm_pause_restart_fail(vss, true, epoch);
+		return -EIO;
+	}
+	if (xrun) {
+		virtsnd_pcm_pause_restart_failed(vss, epoch);
+		return -EPIPE;
+	}
+	if (invalid_state) {
+		virtsnd_pcm_pause_restart_fail(vss, false, epoch);
+		return -EBADFD;
+	}
+
+	if (resume) {
+		rc = virtsnd_pcm_dev_prepare(vss, epoch, true);
+		if (rc) {
+			if (rc == -ECANCELED)
+				return rc;
+			virtsnd_pcm_pause_restart_failed(vss, epoch);
+			return rc;
+		}
+
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (vss->resetting || vss->reset_epoch != epoch) {
+				rc = -ECANCELED;
+			} else {
+				vss->release_required = true;
+				if (vss->pause_restart_state !=
+				    VIRTSND_PCM_PAUSE_RESTART_PREPARED ||
+				    vss->msg_count || !vss->runtime_active) {
+					rc = -EBADFD;
+				} else {
+					/* RX may complete before START responds to this PREPARE. */
+					vss->prepared = true;
+					vss->stopped = false;
+					vss->capture_started = false;
+					vss->capture_empty = 0;
+				}
+			}
+		}
+		if (rc) {
+			if (rc == -ECANCELED)
+				return rc;
+			virtsnd_pcm_pause_restart_failed(vss, epoch);
+			return rc;
+		}
+	}
+
+	scoped_guard(spinlock_irqsave, &queue->lock) {
+		guard(spinlock)(&vss->lock);
+		if (vss->resetting || vss->reset_epoch != epoch) {
+			rc = -ECANCELED;
+		} else if (vss->xfer_xrun) {
+			rc = -EPIPE;
+		} else if (vss->pause_restart_state !=
+			    VIRTSND_PCM_PAUSE_RESTART_PREPARED ||
+		    vss->msg_count || !vss->runtime_active) {
+			rc = -EBADFD;
+		} else {
+			rc = virtsnd_pcm_capture_send(vss);
+			if (!rc)
+				vss->xfer_enabled = true;
+		}
+	}
+	if (rc) {
+		if (rc == -ECANCELED)
+			return rc;
+		virtsnd_pcm_pause_restart_failed(vss, epoch);
+		return rc;
+	}
+
+	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_START, GFP_KERNEL, epoch);
+	if (!msg) {
+		virtsnd_pcm_pause_restart_failed(vss, epoch);
+		return -ENOMEM;
+	}
+
+	rc = virtsnd_pcm_pause_restart_send(vss, msg,
+					    BIT(VIRTSND_PCM_PAUSE_RESTART_PREPARED),
+					    VIRTSND_PCM_PAUSE_RESTART_RUNNING);
+	if (rc) {
+		if (rc == -ECANCELED)
+			return rc;
+		virtsnd_pcm_pause_restart_failed(vss, epoch);
+		return rc;
+	}
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		vss->stopped = false;
+	}
+	virtsnd_pcm_schedule_period_elapsed(vss);
+
+	return 0;
+}
+
+static int virtsnd_pcm_pause_send_stop(struct virtio_pcm_substream *vss, u64 epoch)
+{
+	struct virtio_snd_msg *msg;
+
+	msg = virtsnd_pcm_ctl_msg_alloc(vss, VIRTIO_SND_R_PCM_STOP,
+					GFP_KERNEL, epoch);
+	if (!msg)
+		return -ENOMEM;
+
+	return virtsnd_pcm_pause_restart_send(vss, msg,
+			BIT(VIRTSND_PCM_PAUSE_RESTART_RUNNING),
+			VIRTSND_PCM_PAUSE_RESTART_STOPPED);
+}
+
+static int virtsnd_pcm_pause_restart_pause(struct virtio_pcm_substream *vss)
+{
+	enum virtio_pcm_pause_restart_state state;
+	bool xrun;
+	int rc;
+	u64 epoch;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting)
+			return -ECANCELED;
+		epoch = vss->reset_epoch;
+		state = vss->pause_restart_state;
+		xrun = vss->xfer_xrun;
+		if (state != VIRTSND_PCM_PAUSE_RESTART_RELEASED) {
+			vss->xfer_enabled = false;
+			vss->stopped = true;
+			vss->capture_stopping = true;
+			vss->capture_quiet_sequence =
+				vss->capture_submit_sequence;
+		}
+	}
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RELEASED) {
+		if (xrun) {
+			virtsnd_pcm_pause_restart_failed(vss, epoch);
+			return -EPIPE;
+		}
+		return 0;
+	}
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RELEASE_SENT) {
+		/* Trigger holds the PCM lock; this helper never cancels work. */
+		rc = virtsnd_pcm_release_wait(vss, epoch);
+		if (!rc) {
+			guard(spinlock_irqsave)(&vss->lock);
+			rc = vss->xfer_xrun ? -EPIPE : 0;
+		}
+		if (rc && rc != -ECANCELED)
+			virtsnd_pcm_pause_restart_failed(vss, epoch);
+		return rc;
+	}
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED ||
+	    state == VIRTSND_PCM_PAUSE_RESTART_PENDING) {
+		virtsnd_pcm_pause_restart_fail(vss, true, epoch);
+		return -EIO;
+	}
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RUNNING) {
+		rc = virtsnd_pcm_pause_send_stop(vss, epoch);
+		if (rc) {
+			if (rc == -ECANCELED)
+				return rc;
+			virtsnd_pcm_pause_restart_failed(vss, epoch);
+			return rc;
+		}
+		state = VIRTSND_PCM_PAUSE_RESTART_STOPPED;
+	} else if (state != VIRTSND_PCM_PAUSE_RESTART_STOPPED &&
+		   state != VIRTSND_PCM_PAUSE_RESTART_PREPARED) {
+		virtsnd_pcm_pause_restart_failed(vss, epoch);
+		return -EBADFD;
+	}
+
+	rc = virtsnd_pcm_pause_release_flush(vss,
+					     BIT(VIRTSND_PCM_PAUSE_RESTART_STOPPED) |
+					     BIT(VIRTSND_PCM_PAUSE_RESTART_PREPARED), epoch);
+	if (rc) {
+		if (rc == -ECANCELED)
+			return rc;
+		virtsnd_pcm_pause_restart_failed(vss, epoch);
+		return rc;
+	}
+
+	return 0;
+}
+
+static int virtsnd_pcm_pause_restart_stop(struct virtio_pcm_substream *vss,
+					  bool suspend)
+{
+	enum virtio_pcm_pause_restart_state state;
+	int rc;
+	u64 epoch;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting)
+			return -ECANCELED;
+		epoch = vss->reset_epoch;
+		if (suspend)
+			vss->suspended = true;
+		if (!vss->prepared && !vss->msg_count)
+			return 0;
+		vss->xfer_enabled = false;
+		vss->stopped = true;
+		vss->capture_stopping = true;
+		vss->capture_quiet_sequence = vss->capture_submit_sequence;
+		state = vss->pause_restart_state;
+	}
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED ||
+	    state == VIRTSND_PCM_PAUSE_RESTART_PENDING) {
+		virtsnd_pcm_pause_restart_fail(vss, true, epoch);
+		return -EIO;
+	}
+	if (state != VIRTSND_PCM_PAUSE_RESTART_RUNNING)
+		return 0;
+
+	rc = virtsnd_pcm_pause_send_stop(vss, epoch);
+	if (rc && rc != -ECANCELED)
+		virtsnd_pcm_pause_restart_failed(vss, epoch);
+
+	return rc;
+}
+
 static int virtsnd_pcm_stop_device(struct virtio_pcm_substream *vss, u64 epoch)
 {
 	struct virtio_snd_msg *msg;
@@ -1006,6 +1436,23 @@ static int virtsnd_pcm_trigger_inner(struct snd_pcm_substream *substream,
 	scoped_guard(spinlock_irqsave, &vss->lock)
 		epoch = vss->reset_epoch;
 
+	if (virtsnd_pcm_pause_restart_enabled(vss)) {
+		switch (command) {
+		case SNDRV_PCM_TRIGGER_START:
+			return virtsnd_pcm_pause_restart_start(vss, false);
+		case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
+			return virtsnd_pcm_pause_restart_start(vss, true);
+		case SNDRV_PCM_TRIGGER_PAUSE_PUSH:
+			return virtsnd_pcm_pause_restart_pause(vss);
+		case SNDRV_PCM_TRIGGER_STOP:
+			return virtsnd_pcm_pause_restart_stop(vss, false);
+		case SNDRV_PCM_TRIGGER_SUSPEND:
+			return virtsnd_pcm_pause_restart_stop(vss, true);
+		default:
+			return -EINVAL;
+		}
+	}
+
 	switch (command) {
 	case SNDRV_PCM_TRIGGER_START:
 	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
@@ -1159,6 +1606,118 @@ static int virtsnd_pcm_trigger(struct snd_pcm_substream *substream, int command)
 	return rc;
 }
 
+static int
+virtsnd_pcm_pause_restart_sync_stop(struct snd_pcm_substream *substream)
+{
+	struct virtio_pcm_substream *vss = snd_pcm_substream_chip(substream);
+	unsigned long js = virtsnd_control_timeout();
+	enum virtio_pcm_pause_restart_state state;
+	long waited;
+	int rc;
+	u64 epoch;
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting)
+			return -ECANCELED;
+		epoch = vss->reset_epoch;
+		vss->xfer_enabled = false;
+		vss->stopped = true;
+		if (vss->direction == SNDRV_PCM_STREAM_CAPTURE) {
+			vss->capture_stopping = true;
+			vss->capture_quiet_sequence =
+				vss->capture_submit_sequence;
+		}
+		state = vss->pause_restart_state;
+	}
+	cancel_delayed_work_sync(&vss->elapsed_period);
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RESET_REQUIRED ||
+	    state == VIRTSND_PCM_PAUSE_RESTART_PENDING) {
+		virtsnd_pcm_pause_restart_fail(vss, true, epoch);
+		dev_err(&vss->snd->vdev->dev,
+			"SID %u: PCM state is unknown; device reprobe required\n",
+			vss->sid);
+		return -EIO;
+	}
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_NONE ||
+	    state == VIRTSND_PCM_PAUSE_RESTART_CONFIGURED) {
+		if (virtsnd_pcm_msg_pending_num(vss)) {
+			virtsnd_pcm_pause_restart_fail(vss, true, epoch);
+			return -EIO;
+		}
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (vss->resetting || vss->reset_epoch != epoch)
+				return -ECANCELED;
+			vss->stopped = false;
+		}
+		return 0;
+	}
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RUNNING) {
+		rc = virtsnd_pcm_pause_send_stop(vss, epoch);
+		if (rc) {
+			if (rc == -ECANCELED)
+				return rc;
+			virtsnd_pcm_pause_restart_fail(vss, false, epoch);
+			return rc;
+		}
+		state = VIRTSND_PCM_PAUSE_RESTART_STOPPED;
+	}
+
+	if (state == VIRTSND_PCM_PAUSE_RESTART_RELEASE_SENT ||
+	    state == VIRTSND_PCM_PAUSE_RESTART_RELEASED) {
+		waited = virtsnd_pcm_wait_empty(vss, js);
+		if (waited <= 0) {
+			rc = waited ? (int)waited : -ETIMEDOUT;
+			virtsnd_pcm_pause_restart_fail(vss, false, epoch);
+			return rc;
+		}
+		scoped_guard(spinlock_irqsave, &vss->lock) {
+			if (vss->resetting || vss->reset_epoch != epoch)
+				return -ECANCELED;
+			if (vss->msg_count) {
+				rc = -ETIMEDOUT;
+			} else {
+				vss->pause_restart_state =
+					VIRTSND_PCM_PAUSE_RESTART_RELEASED;
+				vss->prepared = false;
+				vss->release_required = false;
+				vss->stopped = false;
+				rc = 0;
+			}
+		}
+		if (rc)
+			virtsnd_pcm_pause_restart_fail(vss, false, epoch);
+		return rc;
+	}
+
+	if (state != VIRTSND_PCM_PAUSE_RESTART_PREPARED &&
+	    state != VIRTSND_PCM_PAUSE_RESTART_STOPPED) {
+		virtsnd_pcm_pause_restart_fail(vss, true, epoch);
+		return -EIO;
+	}
+
+	rc = virtsnd_pcm_pause_release_flush(vss,
+					     BIT(VIRTSND_PCM_PAUSE_RESTART_PREPARED) |
+					     BIT(VIRTSND_PCM_PAUSE_RESTART_STOPPED), epoch);
+	if (rc) {
+		if (rc == -ECANCELED)
+			return rc;
+		virtsnd_pcm_pause_restart_fail(vss, false, epoch);
+		return rc;
+	}
+
+	scoped_guard(spinlock_irqsave, &vss->lock) {
+		if (vss->resetting || vss->reset_epoch != epoch)
+			return -ECANCELED;
+		vss->prepared = false;
+		vss->stopped = false;
+	}
+
+	return 0;
+}
+
 /**
  * virtsnd_pcm_release_locked() - Retire the closed PCM generation.
  * @substream: Kernel ALSA substream.
@@ -1183,6 +1742,8 @@ static int virtsnd_pcm_release_locked(struct snd_pcm_substream *substream)
 	lockdep_assert_held(&vss->lifecycle_lock);
 	/* Keep late RX completions from requeuing work after cancellation. */
 	virtsnd_pcm_quiesce_period_work(vss);
+	if (virtsnd_pcm_pause_restart_enabled(vss))
+		return virtsnd_pcm_pause_restart_sync_stop(substream);
 
 	scoped_guard(spinlock_irqsave, &vss->lock) {
 		if (vss->resetting)
@@ -1418,11 +1979,17 @@ virtsnd_pcm_cp_pointer(struct snd_pcm_substream *substream)
 			}
 			paused_pointer = !vss->runtime_active || vss->preparing ||
 				vss->suspended ||
-				!vss->prepared ||
+				(!vss->prepared &&
+				 !(virtsnd_pcm_pause_restart_enabled(vss) &&
+				   vss->pause_restart_state ==
+					VIRTSND_PCM_PAUSE_RESTART_RELEASED)) ||
 				vss->xfer_xrun;
 		} else {
 			if (!vss->runtime_active || vss->preparing || vss->suspended ||
-				    !vss->prepared)
+			    (!vss->prepared &&
+			     !(virtsnd_pcm_pause_restart_enabled(vss) &&
+			       vss->pause_restart_state ==
+				VIRTSND_PCM_PAUSE_RESTART_RELEASED)))
 				return SNDRV_PCM_POS_XRUN;
 		}
 		if (!paused_pointer) {
@@ -1743,9 +2310,15 @@ static int virtsnd_pcm_capture_ack(struct virtio_pcm_substream *vss,
 			return -EBADFD;
 		if (vss->xfer_xrun)
 			return virtsnd_pcm_ack_xrun_locked(vss, runtime);
-		if (!vss->prepared)
+		if (!vss->prepared &&
+		    !(runtime->state == SNDRV_PCM_STATE_PAUSED &&
+		      virtsnd_pcm_pause_restart_enabled(vss) &&
+		      vss->pause_restart_state == VIRTSND_PCM_PAUSE_RESTART_RELEASED))
 			return -EBADFD;
-		if (vss->stopped && runtime->state != SNDRV_PCM_STATE_DRAINING)
+		if (vss->stopped && runtime->state != SNDRV_PCM_STATE_DRAINING &&
+		    !(runtime->state == SNDRV_PCM_STATE_PAUSED &&
+		      virtsnd_pcm_pause_restart_enabled(vss) &&
+		      vss->pause_restart_state == VIRTSND_PCM_PAUSE_RESTART_RELEASED))
 			return -EBADFD;
 		appl_ptr = runtime->control->appl_ptr;
 		diff = appl_ptr - vss->pcm_indirect.appl_ptr;

-- 
Git-157)

