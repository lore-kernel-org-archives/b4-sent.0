From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:25 +0900
Subject: [PATCH v36 04/16] ALSA: pcm: let IOCTL1_RESET finish the pointer
 rebase
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-4-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=7315;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=ZJtz7E+QFKrd4jfPCUu1AwakLXxC7Uy/5HUY/UTwcCQ=;
 b=dQLWerZThfj3zn/m4zESV6HfSVfhAN+/0QmS29ODeO53HPIp4Zex5wWet28KPj2plQi2PoZ4x
 h4QW4lOt63vBgsJsZBl08ejf86G1dL05VNxTdXcIKp39D7dQLqLVXRe
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An interrupt between resetting the hardware position and moving
appl_ptr can leave the driver and core using different origins. Let the
driver complete both updates under the stream lock and return
SNDRV_PCM_RESET_DONE through the existing ioctl. Preserve the normal
post-action path for zero returns. An earlier linked member keeps a
completed reset if a later member fails.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 include/sound/pcm.h     |  5 +++++
 sound/core/pcm_lib.c    | 31 ++++++++++++++++++++++-----
 sound/core/pcm_native.c | 56 ++++++++++++++++++++++++++++++++++++++++---------
 3 files changed, 77 insertions(+), 15 deletions(-)

diff --git a/include/sound/pcm.h b/include/sound/pcm.h
index 95a6241081393fefea4826a493fe24274463f8ef..68324a7dbbd5d0b350d92943ff79a2a16f6615a0 100644
--- a/include/sound/pcm.h
+++ b/include/sound/pcm.h
@@ -417,6 +417,7 @@ struct snd_pcm_runtime {
 	wait_queue_head_t tsleep;	/* transfer sleep */
 	struct snd_refcount refcnt;	/* refcount for draining, etc */
 	struct snd_fasync *fasync;
+	bool reset_appl_ptr_done;
 	unsigned int stop_operating;		/* sync_stop will be called */
 	struct mutex buffer_mutex;	/* protect for buffer changes */
 	atomic_t buffer_accessing;	/* >0: in r/w operation, <0: blocked */
@@ -1224,6 +1225,10 @@ static inline void snd_pcm_set_sync(struct snd_pcm_substream *substream)
 {
 	substream->runtime->std_sync_id = true;
 }
+/* IOCTL1_RESET completed both the hardware and application pointer rebase. */
+#define SNDRV_PCM_RESET_DONE 1
+void snd_pcm_reset_finish(struct snd_pcm_substream *substream);
+int snd_pcm_lib_reset(struct snd_pcm_substream *substream);
 int snd_pcm_lib_ioctl(struct snd_pcm_substream *substream,
 		      unsigned int cmd, void *arg);                      
 void snd_pcm_period_elapsed_under_stream_lock(struct snd_pcm_substream *substream);
diff --git a/sound/core/pcm_lib.c b/sound/core/pcm_lib.c
index 831a675511eed8d6a629b5b3465047c8d0d2e0e5..d07a27386fe4f4ea899ea4c3308bed4884d9dc39 100644
--- a/sound/core/pcm_lib.c
+++ b/sound/core/pcm_lib.c
@@ -1770,14 +1770,27 @@ int snd_pcm_hw_params_bits(const struct snd_pcm_hw_params *p)
 }
 EXPORT_SYMBOL(snd_pcm_hw_params_bits);
 
-static int snd_pcm_lib_ioctl_reset(struct snd_pcm_substream *substream,
-				   void *arg)
+/**
+ * snd_pcm_lib_reset - Reset the pointer while holding the PCM stream lock
+ * @substream: PCM substream
+ *
+ * Update a running stream through the ordinary pointer path. Other states
+ * start at zero. Pointer errors keep the existing RESET return semantics;
+ * a zero return does not imply recovery from XRUN. For linked streams,
+ * XRUN handling may drop and reacquire the PCM stream lock.
+ * This helper does not update appl_ptr.
+ *
+ * Context: Hold the PCM stream lock with local IRQs disabled for atomic
+ * streams. Do not hold locks needed by linked streams or by callbacks
+ * for pointer, timestamp, silence, ACK or STOP processing.
+ *
+ * Return: zero.
+ */
+int snd_pcm_lib_reset(struct snd_pcm_substream *substream)
 {
 	struct snd_pcm_runtime *runtime = substream->runtime;
 
-	guard(pcm_stream_lock_irqsave)(substream);
-	if (snd_pcm_running(substream) &&
-	    snd_pcm_update_hw_ptr(substream) >= 0)
+	if (snd_pcm_running(substream) && snd_pcm_update_hw_ptr(substream) >= 0)
 		runtime->status->hw_ptr %= runtime->buffer_size;
 	else {
 		runtime->status->hw_ptr = 0;
@@ -1785,6 +1798,14 @@ static int snd_pcm_lib_ioctl_reset(struct snd_pcm_substream *substream,
 	}
 	return 0;
 }
+EXPORT_SYMBOL(snd_pcm_lib_reset);
+
+static int snd_pcm_lib_ioctl_reset(struct snd_pcm_substream *substream,
+				   void *arg)
+{
+	guard(pcm_stream_lock_irqsave)(substream);
+	return snd_pcm_lib_reset(substream);
+}
 
 static int snd_pcm_lib_ioctl_channel_info(struct snd_pcm_substream *substream,
 					  void *arg)
diff --git a/sound/core/pcm_native.c b/sound/core/pcm_native.c
index c29f3f4fad202633f3b09e1fc0d2be1a6bbf00b5..1236408e7c131077e1f4e8b9e812afa6914eb4bb 100644
--- a/sound/core/pcm_native.c
+++ b/sound/core/pcm_native.c
@@ -2016,28 +2016,63 @@ static int snd_pcm_pre_reset(struct snd_pcm_substream *substream,
 	}
 }
 
-static int snd_pcm_do_reset(struct snd_pcm_substream *substream,
-			    snd_pcm_state_t state)
+static void snd_pcm_rebase_reset(struct snd_pcm_runtime *runtime)
 {
-	struct snd_pcm_runtime *runtime = substream->runtime;
-	int err = snd_pcm_ops_ioctl(substream, SNDRV_PCM_IOCTL1_RESET, NULL);
-	if (err < 0)
-		return err;
-	guard(pcm_stream_lock_irq)(substream);
 	runtime->hw_ptr_base = 0;
 	runtime->hw_ptr_interrupt = runtime->status->hw_ptr -
 		runtime->status->hw_ptr % runtime->period_size;
 	runtime->silence_start = runtime->status->hw_ptr;
 	runtime->silence_filled = 0;
+}
+
+/**
+ * snd_pcm_reset_finish - finish a driver-managed RESET
+ * @substream: PCM substream with the stream lock held
+ *
+ * Call after synchronizing the driver's private pointers and return
+ * SNDRV_PCM_RESET_DONE from IOCTL1_RESET. A later linked member may fail
+ * without rolling this member back.
+ */
+void snd_pcm_reset_finish(struct snd_pcm_substream *substream)
+{
+	struct snd_pcm_runtime *runtime = substream->runtime;
+
+	snd_pcm_rebase_reset(runtime);
+	runtime->control->appl_ptr = runtime->status->hw_ptr;
+}
+EXPORT_SYMBOL_GPL(snd_pcm_reset_finish);
+
+static int snd_pcm_reset_substream(struct snd_pcm_substream *substream)
+{
+	struct snd_pcm_runtime *runtime = substream->runtime;
+	int err;
+
+	err = snd_pcm_ops_ioctl(substream, SNDRV_PCM_IOCTL1_RESET, NULL);
+	if (err < 0)
+		return err;
+	runtime->reset_appl_ptr_done = err == SNDRV_PCM_RESET_DONE;
+	if (!runtime->reset_appl_ptr_done) {
+		guard(pcm_stream_lock_irq)(substream);
+
+		snd_pcm_rebase_reset(runtime);
+	}
 	return 0;
 }
 
+static int snd_pcm_do_reset(struct snd_pcm_substream *substream,
+			    snd_pcm_state_t state)
+{
+	return snd_pcm_reset_substream(substream);
+}
+
 static void snd_pcm_post_reset(struct snd_pcm_substream *substream,
 			       snd_pcm_state_t state)
 {
 	struct snd_pcm_runtime *runtime = substream->runtime;
+
 	guard(pcm_stream_lock_irq)(substream);
-	runtime->control->appl_ptr = runtime->status->hw_ptr;
+	if (!runtime->reset_appl_ptr_done)
+		runtime->control->appl_ptr = runtime->status->hw_ptr;
 	if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK &&
 	    runtime->silence_size > 0)
 		snd_pcm_playback_silence(substream, ULONG_MAX);
@@ -2085,14 +2120,15 @@ static int snd_pcm_do_prepare(struct snd_pcm_substream *substream,
 	if (err < 0)
 		return err;
 	pcm_qos_req_update(substream, period_to_usecs(substream->runtime));
-	return snd_pcm_do_reset(substream, state);
+	return snd_pcm_reset_substream(substream);
 }
 
 static void snd_pcm_post_prepare(struct snd_pcm_substream *substream,
 				 snd_pcm_state_t state)
 {
 	struct snd_pcm_runtime *runtime = substream->runtime;
-	runtime->control->appl_ptr = runtime->status->hw_ptr;
+	if (!runtime->reset_appl_ptr_done)
+		runtime->control->appl_ptr = runtime->status->hw_ptr;
 	snd_pcm_set_state(substream, SNDRV_PCM_STATE_PREPARED);
 }
 

-- 
Git-157)

