From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:23 +0900
Subject: [PATCH v36 02/16] ALSA: pcm: preserve pending sync_stop requests
 during cleanup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-2-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=4610;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=o+M8A4TGzhH/FK+XbGICmE1Hn+RdAY4mpJ8DNKvIrq8=;
 b=nIHQJow0lv6YbXkORHSPPGO6TXUWAMGyj+ZEVfcfWBnDhwZ1mCb9gA1M23hvj6QNRLKSfDKZX
 8D68yDQqnu+CuGLqPGCkzU9eImDAVJalyHGfs1iIaSSN2X69E8b1AKw
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A stop request can arrive while the previous stop is being consumed.
Exchange the pending flag with zero and provide
snd_pcm_request_sync_stop() for producers. Expose the buffer access
gate to drivers. Avoid a second XRUN transition when the ACK callback
has already reported one.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 include/sound/pcm.h     | 20 +++++++++++++++++++-
 sound/core/pcm_lib.c    |  2 +-
 sound/core/pcm_native.c |  9 ++++-----
 3 files changed, 24 insertions(+), 7 deletions(-)

diff --git a/include/sound/pcm.h b/include/sound/pcm.h
index 92ff263e7479343b0c06d347392e2918de59f569..9f6dd73bc0669788077c6bd4b4c82194938d79e7 100644
--- a/include/sound/pcm.h
+++ b/include/sound/pcm.h
@@ -417,7 +417,7 @@ struct snd_pcm_runtime {
 	wait_queue_head_t tsleep;	/* transfer sleep */
 	struct snd_refcount refcnt;	/* refcount for draining, etc */
 	struct snd_fasync *fasync;
-	bool stop_operating;		/* sync_stop will be called */
+	unsigned int stop_operating;		/* sync_stop will be called */
 	struct mutex buffer_mutex;	/* protect for buffer changes */
 	atomic_t buffer_accessing;	/* >0: in r/w operation, <0: blocked */
 
@@ -705,6 +705,24 @@ DEFINE_LOCK_GUARD_1(pcm_stream_lock_irqsave, struct snd_pcm_substream,
 /*
  * helpers for restricting hw_params / hw_refine changes
  */
+/* True while an exclusive PCM buffer operation has closed I/O admission. */
+static inline bool snd_pcm_buffer_access_blocked(struct snd_pcm_runtime *runtime)
+{
+	return atomic_read(&runtime->buffer_accessing) < 0;
+}
+
+/**
+ * snd_pcm_request_sync_stop - request synchronization before the next setup
+ * @substream: PCM substream with a live runtime
+ *
+ * Requests coalesce until snd_pcm_sync_stop() consumes the pending bit.
+ * A request made after that exchange remains pending for the next call.
+ */
+static inline void snd_pcm_request_sync_stop(struct snd_pcm_substream *substream)
+{
+	WRITE_ONCE(substream->runtime->stop_operating, 1);
+}
+
 static inline int snd_pcm_buffer_access_get(struct snd_pcm_runtime *runtime)
 {
 	if (!atomic_inc_unless_negative(&runtime->buffer_accessing))
diff --git a/sound/core/pcm_lib.c b/sound/core/pcm_lib.c
index 65562a86133fca8198f271e20261ec84b099d68f..6ffa350668cd82a9c739a6fa0ab66fe6bdb31b56 100644
--- a/sound/core/pcm_lib.c
+++ b/sound/core/pcm_lib.c
@@ -2265,7 +2265,7 @@ int pcm_lib_apply_appl_ptr(struct snd_pcm_substream *substream,
 		ret = substream->ops->ack(substream);
 		if (ret < 0) {
 			runtime->control->appl_ptr = old_appl_ptr;
-			if (ret == -EPIPE)
+			if (ret == -EPIPE && runtime->state != SNDRV_PCM_STATE_XRUN)
 				__snd_pcm_xrun(substream);
 			return ret;
 		}
diff --git a/sound/core/pcm_native.c b/sound/core/pcm_native.c
index e84207e7d788da61fb940c5b8ff12b556c2f0273..c29f3f4fad202633f3b09e1fc0d2be1a6bbf00b5 100644
--- a/sound/core/pcm_native.c
+++ b/sound/core/pcm_native.c
@@ -642,8 +642,7 @@ static inline void snd_pcm_timer_notify(struct snd_pcm_substream *substream,
 
 void snd_pcm_sync_stop(struct snd_pcm_substream *substream, bool sync_irq)
 {
-	if (substream->runtime && substream->runtime->stop_operating) {
-		substream->runtime->stop_operating = false;
+	if (substream->runtime && xchg(&substream->runtime->stop_operating, 0)) {
 		if (substream->ops && substream->ops->sync_stop)
 			substream->ops->sync_stop(substream);
 		else if (sync_irq && substream->pcm->card->sync_irq > 0)
@@ -1577,7 +1576,7 @@ static void snd_pcm_undo_start(struct snd_pcm_substream *substream,
 {
 	if (substream->runtime->trigger_master == substream) {
 		substream->ops->trigger(substream, SNDRV_PCM_TRIGGER_STOP);
-		substream->runtime->stop_operating = true;
+		snd_pcm_request_sync_stop(substream);
 	}
 }
 
@@ -1642,7 +1641,7 @@ static int snd_pcm_do_stop(struct snd_pcm_substream *substream,
 	if (substream->runtime->trigger_master == substream &&
 	    snd_pcm_running(substream)) {
 		substream->ops->trigger(substream, SNDRV_PCM_TRIGGER_STOP);
-		substream->runtime->stop_operating = true;
+		snd_pcm_request_sync_stop(substream);
 	}
 	return 0; /* unconditionally stop all substreams */
 }
@@ -1828,7 +1827,7 @@ static int snd_pcm_do_suspend(struct snd_pcm_substream *substream,
 	if (! snd_pcm_running(substream))
 		return 0;
 	substream->ops->trigger(substream, SNDRV_PCM_TRIGGER_SUSPEND);
-	runtime->stop_operating = true;
+	snd_pcm_request_sync_stop(substream);
 	return 0; /* suspend unconditionally */
 }
 

-- 
Git-157)

