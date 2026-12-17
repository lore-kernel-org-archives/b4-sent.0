From: Bin Luo <luob87709@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v3] ALSA: aloop: Fix format mismatch bypass via
 paused/suspended capture
Date: Thu, 17 Dec 2026 13:02:17 +0800
Message-ID: <20261217050217.496-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797483737; l=16785;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=hbdMgL5ixTWYhuMV4ib20TNRXpHsMPmT/0uPlai2/lM=;
 b=1w2yNAxw7l2TpD3mib8CWszhXCyiUV4aIyTNFcTEJ/MSxBF5dMhofBeGFkoQXltylcblnkDw4
 Y2I3FFC7eNkAlns37uSHZSnJApkyhua2boRHeV9BkToucfwUIFy+ZAZ
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In aloop, loopback_check_format() previously only stopped a mismatched
capture stream when cruntime->state == SNDRV_PCM_STATE_RUNNING, and
loopback_trigger() never checked parameter compatibility on
SNDRV_PCM_TRIGGER_PAUSE_RELEASE or SNDRV_PCM_TRIGGER_RESUME.

If a capture stream is paused (or suspended) while playback is started
with incompatible parameters (for example, different access mode,
channel count, format, or rate) -- which is possible even with the
default notify=0 because rule_format/rate/channels do not constrain
access mode or buffer geometry -- capture can later be unpaused or
resumed and run concurrently with playback.  On the next timer tick,
copy_play_buf() copies between mismatched buffers and panics in
interrupt context:

  BUG: unable to handle page fault for address: ffffc90000c30000
  RIP: 0010:copy_play_buf+0x441/0xa20
  Call Trace:
   loopback_jiffies_timer_pos_update+0x5f3/0x9e0
   loopback_jiffies_timer_function+0x4f/0x1c0

In addition, calling snd_pcm_stop(dpcm_capt->substream, ...) directly
inside loopback_trigger() both lacks dpcm_capt's stream lock when
unlinked and self-deadlocks on group->lock when playback and capture are
linked via SNDRV_PCM_IOCTL_LINK.

Fix this as follows:

1. Replace the XOR active-stream check (cable->running ^ cable->pause)
   with a dedicated helper (cable->running & ~cable->pause), guard
   cable->ops->stop() on was_active, and clear stale running/pause bits
   in loopback_prepare(), loopback_hw_free(), and free_cable().
2. Defer stopping a mismatched RUNNING, PAUSED, or SUSPENDED capture
   stream to a cable work item (cable->stop_capture_work), scheduled
   after playback starts/resumes and cancelled in free_cable().  The
   worker acquires dpcm_capt's pcm_stream_lock_irq, re-validates that
   playback is active and parameters still mismatch, clears cable bits
   for PAUSED/SUSPENDED capture, and calls snd_pcm_stop(..., DRAINING)
   with the proper lock held.
3. Check format compatibility in loopback_trigger() on
   SNDRV_PCM_TRIGGER_PAUSE_RELEASE and SNDRV_PCM_TRIGGER_RESUME:
   playback schedules stop_capture_work if needed, while capture
   returns -EIO whenever cable->valid == CABLE_VALID_BOTH and
   parameters mismatch (matching SNDRV_PCM_TRIGGER_START).
4. Guard copy_play_buf() in loopback_jiffies_timer_pos_update() and
   loopback_snd_timer_period_elapsed() with loopback_params_mismatch()
   as defense-in-depth before the async worker completes.

Fixes: c18fb26595b6 ("ALSA: aloop: Fix runtime UAF in loopback_check_format()")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v3:
- Defer stopping a mismatched capture stream to cable->stop_capture_work
  taking pcm_stream_lock_irq(substream) and re-checking active playback
  and parameter mismatch, avoiding both linked-group self-deadlock on
  group->lock and unlinked snd_pcm_stop() races (Sashiko AI review).
- Only match capture states RUNNING, PAUSED, and SUSPENDED (never
  cable->running) so a SETUP stream dropped after suspend is not forced
  into DRAINING (Sashiko AI review).
- Return -EIO on capture PAUSE_RELEASE/RESUME whenever
  cable->valid == CABLE_VALID_BOTH and parameters mismatch, matching
  START and avoiding wedging capture in RUNNING; guard ops->stop() on
  was_active and clear stale running/pause bits on prepare/hw_free/close
  so snd_pcm_undo_pause() and drop/prepare/close remain clean (Sashiko
  AI review).

Changes in v2:
- Replace cable->running ^ cable->pause with cable->running & ~cable->pause
  and add copy_play_buf() mismatch guard.
---
 sound/drivers/aloop.c | 182 +++++++++++++++++++++++++++++++++++-------
 1 file changed, 155 insertions(+), 27 deletions(-)

diff --git a/sound/drivers/aloop.c b/sound/drivers/aloop.c
index 824d320..04dec30 100644
--- a/sound/drivers/aloop.c
+++ b/sound/drivers/aloop.c
@@ -102,6 +102,7 @@ struct loopback_cable {
 	struct loopback_pcm *streams[2];
 	/* in-flight PCM callbacks running outside cable->lock */
 	struct snd_refcount stop_count;
+	struct work_struct stop_capture_work;
 	struct snd_pcm_hardware hw;
 	/* flags */
 	unsigned int valid;
@@ -316,7 +317,7 @@ static int loopback_snd_timer_stop(struct loopback_pcm *dpcm)
 	int err;
 
 	/* only stop if both devices (playback and capture) are not running */
-	if (cable->running ^ cable->pause)
+	if (cable->running & ~cable->pause)
 		return 0;
 
 	err = snd_timer_stop(cable->snd_timer.instance);
@@ -384,15 +385,93 @@ static bool is_access_interleaved(snd_pcm_access_t access)
 	}
 };
 
-static int loopback_check_format(struct loopback_cable *cable, int stream)
+static inline unsigned int loopback_active_streams(struct loopback_cable *cable)
+{
+	return cable->running & ~cable->pause;
+}
+
+static bool loopback_params_mismatch(struct loopback_pcm *dpcm_play,
+				     struct loopback_pcm *dpcm_capt)
+{
+	struct snd_pcm_runtime *runtime = dpcm_play->substream->runtime;
+	struct snd_pcm_runtime *cruntime = dpcm_capt->substream->runtime;
+
+	if (!runtime || !cruntime)
+		return true;
+
+	return runtime->format != cruntime->format ||
+	       runtime->rate != cruntime->rate ||
+	       runtime->channels != cruntime->channels ||
+	       is_access_interleaved(runtime->access) !=
+	       is_access_interleaved(cruntime->access);
+}
+
+static void loopback_stop_capture_work(struct work_struct *work)
+{
+	struct loopback_cable *cable =
+		container_of(work, struct loopback_cable, stop_capture_work);
+	struct snd_pcm_substream *substream = NULL;
+	struct loopback_pcm *dpcm_play, *dpcm_capt;
+
+	scoped_guard(spinlock_irqsave, &cable->lock) {
+		dpcm_play = cable->streams[SNDRV_PCM_STREAM_PLAYBACK];
+		dpcm_capt = cable->streams[SNDRV_PCM_STREAM_CAPTURE];
+		if (cable->valid == CABLE_VALID_BOTH &&
+		    (loopback_active_streams(cable) &
+		     (1 << SNDRV_PCM_STREAM_PLAYBACK)) &&
+		    dpcm_play && dpcm_capt &&
+		    loopback_params_mismatch(dpcm_play, dpcm_capt)) {
+			snd_refcount_get(&cable->stop_count);
+			substream = dpcm_capt->substream;
+		}
+	}
+	if (!substream)
+		return;
+
+	scoped_guard(pcm_stream_lock_irq, substream) {
+		struct snd_pcm_runtime *cruntime = substream->runtime;
+		bool should_stop = false;
+
+		scoped_guard(spinlock, &cable->lock) {
+			dpcm_play = cable->streams[SNDRV_PCM_STREAM_PLAYBACK];
+			dpcm_capt = cable->streams[SNDRV_PCM_STREAM_CAPTURE];
+			if (cruntime &&
+			    dpcm_capt && dpcm_capt->substream == substream &&
+			    cable->valid == CABLE_VALID_BOTH &&
+			    (loopback_active_streams(cable) &
+			     (1 << SNDRV_PCM_STREAM_PLAYBACK)) &&
+			    dpcm_play &&
+			    loopback_params_mismatch(dpcm_play, dpcm_capt) &&
+			    (cruntime->state == SNDRV_PCM_STATE_RUNNING ||
+			     cruntime->state == SNDRV_PCM_STATE_PAUSED ||
+			     cruntime->state == SNDRV_PCM_STATE_SUSPENDED)) {
+				should_stop = true;
+				if (cruntime->state != SNDRV_PCM_STATE_RUNNING) {
+					cable->running &=
+						~(1 << SNDRV_PCM_STREAM_CAPTURE);
+					cable->pause &=
+						~(1 << SNDRV_PCM_STREAM_CAPTURE);
+				}
+			}
+		}
+		if (should_stop)
+			snd_pcm_stop(substream, SNDRV_PCM_STATE_DRAINING);
+	}
+	snd_refcount_put(&cable->stop_count);
+}
+
+static int loopback_check_format(struct loopback_cable *cable, int stream,
+				 bool *stop_capture)
 {
 	struct loopback_pcm *dpcm_play, *dpcm_capt;
 	struct snd_pcm_runtime *runtime, *cruntime;
 	struct loopback_setup *setup;
 	struct snd_card *card;
-	bool stop_capture = false;
 	int check;
 
+	if (stop_capture)
+		*stop_capture = false;
+
 	scoped_guard(spinlock_irqsave, &cable->lock) {
 		dpcm_play = cable->streams[SNDRV_PCM_STREAM_PLAYBACK];
 		dpcm_capt = cable->streams[SNDRV_PCM_STREAM_CAPTURE];
@@ -407,11 +486,7 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 			cruntime = dpcm_capt->substream->runtime;
 			if (!runtime || !cruntime)
 				return -EIO;
-			check = runtime->format != cruntime->format ||
-			runtime->rate != cruntime->rate ||
-			runtime->channels != cruntime->channels ||
-			is_access_interleaved(runtime->access) !=
-			is_access_interleaved(cruntime->access);
+			check = loopback_params_mismatch(dpcm_play, dpcm_capt);
 			/*
 			 * Matching params also go on to the update below, so that
 			 * the setup controls follow a playback that joins an open
@@ -419,10 +494,12 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 			 */
 			if (check && stream == SNDRV_PCM_STREAM_CAPTURE)
 				return -EIO;
-			else if (check && cruntime->state == SNDRV_PCM_STATE_RUNNING) {
-				/* close must not free the peer runtime below */
-				snd_refcount_get(&cable->stop_count);
-				stop_capture = true;
+			else if (check &&
+				 (cruntime->state == SNDRV_PCM_STATE_RUNNING ||
+				  cruntime->state == SNDRV_PCM_STATE_PAUSED ||
+				  cruntime->state == SNDRV_PCM_STATE_SUSPENDED)) {
+				if (stop_capture)
+					*stop_capture = true;
 			}
 		}
 
@@ -452,11 +529,6 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 		}
 	}
 
-	if (stop_capture) {
-		snd_pcm_stop(dpcm_capt->substream, SNDRV_PCM_STATE_DRAINING);
-		snd_refcount_put(&cable->stop_count);
-	}
-
 	return 0;
 }
 
@@ -473,10 +545,12 @@ static int loopback_trigger(struct snd_pcm_substream *substream, int cmd)
 	struct loopback_pcm *dpcm = runtime->private_data;
 	struct loopback_cable *cable = dpcm->cable;
 	int err = 0, stream = 1 << substream->stream;
+	bool stop_capture = false;
 
 	switch (cmd) {
 	case SNDRV_PCM_TRIGGER_START:
-		err = loopback_check_format(cable, substream->stream);
+		err = loopback_check_format(cable, substream->stream,
+					    &stop_capture);
 		if (err < 0)
 			return err;
 		dpcm->last_jiffies = jiffies;
@@ -487,14 +561,19 @@ static int loopback_trigger(struct snd_pcm_substream *substream, int cmd)
 			cable->pause &= ~stream;
 			err = cable->ops->start(dpcm);
 		}
+		if (!err && stop_capture)
+			schedule_work(&cable->stop_capture_work);
 		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK)
 			loopback_active_notify(dpcm);
 		break;
 	case SNDRV_PCM_TRIGGER_STOP:
 		scoped_guard(spinlock, &cable->lock) {
+			bool was_active = loopback_active_streams(cable) & stream;
+
 			cable->running &= ~stream;
 			cable->pause &= ~stream;
-			err = cable->ops->stop(dpcm);
+			if (was_active)
+				err = cable->ops->stop(dpcm);
 		}
 		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK)
 			loopback_active_notify(dpcm);
@@ -502,19 +581,37 @@ static int loopback_trigger(struct snd_pcm_substream *substream, int cmd)
 	case SNDRV_PCM_TRIGGER_PAUSE_PUSH:
 	case SNDRV_PCM_TRIGGER_SUSPEND:
 		scoped_guard(spinlock, &cable->lock) {
+			bool was_active = loopback_active_streams(cable) & stream;
+
 			cable->pause |= stream;
-			err = cable->ops->stop(dpcm);
+			if (was_active)
+				err = cable->ops->stop(dpcm);
 		}
 		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK)
 			loopback_active_notify(dpcm);
 		break;
 	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
 	case SNDRV_PCM_TRIGGER_RESUME:
+		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK) {
+			err = loopback_check_format(cable, substream->stream,
+						    &stop_capture);
+			if (err < 0)
+				return err;
+		}
 		scoped_guard(spinlock, &cable->lock) {
+			if (substream->stream == SNDRV_PCM_STREAM_CAPTURE &&
+			    cable->valid == CABLE_VALID_BOTH &&
+			    (!cable->streams[SNDRV_PCM_STREAM_PLAYBACK] ||
+			     loopback_params_mismatch(cable->streams[SNDRV_PCM_STREAM_PLAYBACK],
+						      dpcm)))
+				return -EIO;
 			dpcm->last_jiffies = jiffies;
 			cable->pause &= ~stream;
-			err = cable->ops->start(dpcm);
+			if (cable->running & stream)
+				err = cable->ops->start(dpcm);
 		}
+		if (!err && stop_capture)
+			schedule_work(&cable->stop_capture_work);
 		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK)
 			loopback_active_notify(dpcm);
 		break;
@@ -579,6 +676,11 @@ static int loopback_prepare(struct snd_pcm_substream *substream)
 	dpcm->pcm_salign = salign;
 	dpcm->pcm_period_size = frames_to_bytes(runtime, runtime->period_size);
 
+	scoped_guard(spinlock_irqsave, &cable->lock) {
+		cable->running &= ~(1 << substream->stream);
+		cable->pause &= ~(1 << substream->stream);
+	}
+
 	guard(mutex)(&dpcm->loopback->cable_lock);
 	if (!(cable->valid & ~(1 << substream->stream)) ||
             (get_setup(dpcm)->notify &&
@@ -721,7 +823,7 @@ static unsigned int loopback_jiffies_timer_pos_update
 	unsigned int running, count1, count2;
 
 	cur_jiffies = jiffies;
-	running = cable->running ^ cable->pause;
+	running = loopback_active_streams(cable);
 	if (running & (1 << SNDRV_PCM_STREAM_PLAYBACK)) {
 		delta_play = cur_jiffies - dpcm_play->last_jiffies;
 		dpcm_play->last_jiffies += delta_play;
@@ -752,6 +854,12 @@ static unsigned int loopback_jiffies_timer_pos_update
 	/* note delta_capt == delta_play at this moment */
 	count1 = bytepos_delta(dpcm_play, delta_play);
 	count2 = bytepos_delta(dpcm_capt, delta_capt);
+	if (unlikely(loopback_params_mismatch(dpcm_play, dpcm_capt))) {
+		bytepos_finish(dpcm_play, count1);
+		clear_capture_buf(dpcm_capt, count2);
+		bytepos_finish(dpcm_capt, count2);
+		goto unlock;
+	}
 	if (count1 < count2) {
 		dpcm_capt->last_drift = count2 - count1;
 		count1 = count2;
@@ -854,7 +962,7 @@ static void loopback_snd_timer_period_elapsed(struct loopback_cable *cable,
 	bool xrun = false;
 
 	scoped_guard(spinlock_irqsave, &cable->lock) {
-		running = cable->running ^ cable->pause;
+		running = loopback_active_streams(cable);
 		/* no need to do anything if no stream is running */
 		if (!running)
 			return;
@@ -897,9 +1005,19 @@ static void loopback_snd_timer_period_elapsed(struct loopback_cable *cable,
 		/* The same timer interrupt is used for playback and capture device */
 		if ((running & (1 << SNDRV_PCM_STREAM_PLAYBACK)) &&
 		    (running & (1 << SNDRV_PCM_STREAM_CAPTURE))) {
-			copy_play_buf(dpcm_play, dpcm_capt, elapsed_bytes);
-			bytepos_finish(dpcm_play, elapsed_bytes);
-			bytepos_finish(dpcm_capt, elapsed_bytes);
+			if (unlikely(loopback_params_mismatch(dpcm_play, dpcm_capt))) {
+				unsigned int capt_bytes =
+					frames_to_bytes(dpcm_capt->substream->runtime,
+							dpcm_capt->substream->runtime->period_size);
+
+				bytepos_finish(dpcm_play, elapsed_bytes);
+				clear_capture_buf(dpcm_capt, capt_bytes);
+				bytepos_finish(dpcm_capt, capt_bytes);
+			} else {
+				copy_play_buf(dpcm_play, dpcm_capt, elapsed_bytes);
+				bytepos_finish(dpcm_play, elapsed_bytes);
+				bytepos_finish(dpcm_capt, elapsed_bytes);
+			}
 		} else if (running & (1 << SNDRV_PCM_STREAM_PLAYBACK)) {
 			bytepos_finish(dpcm_play, elapsed_bytes);
 		} else if (running & (1 << SNDRV_PCM_STREAM_CAPTURE)) {
@@ -1068,6 +1186,10 @@ static int loopback_hw_free(struct snd_pcm_substream *substream)
 	struct loopback_pcm *dpcm = runtime->private_data;
 	struct loopback_cable *cable = dpcm->cable;
 
+	scoped_guard(spinlock_irqsave, &cable->lock) {
+		cable->running &= ~(1 << substream->stream);
+		cable->pause &= ~(1 << substream->stream);
+	}
 	guard(mutex)(&dpcm->loopback->cable_lock);
 	cable->valid &= ~(1 << substream->stream);
 	return 0;
@@ -1179,9 +1301,13 @@ static void free_cable(struct snd_pcm_substream *substream)
 
 	scoped_guard(spinlock_irq, &cable->lock) {
 		cable->streams[substream->stream] = NULL;
+		cable->running &= ~(1 << substream->stream);
+		cable->pause &= ~(1 << substream->stream);
 		other_alive = cable->streams[!substream->stream];
 	}
 
+	cancel_work_sync(&cable->stop_capture_work);
+
 	/* Wait for PCM callbacks running outside cable->lock. */
 	snd_refcount_sync(&cable->stop_count);
 	if (other_alive)
@@ -1407,6 +1533,8 @@ static int __loopback_open(struct snd_pcm_substream *substream)
 		}
 		spin_lock_init(&cable->lock);
 		snd_refcount_init(&cable->stop_count);
+		INIT_WORK(&cable->stop_capture_work,
+			  loopback_stop_capture_work);
 		cable->hw = loopback_pcm_hardware;
 #ifdef CONFIG_HIGH_RES_TIMERS
 		if (loopback->timer_source && !strcmp(loopback->timer_source, "hrtimer"))
@@ -1624,7 +1752,7 @@ static int loopback_active_get(struct snd_kcontrol *kcontrol,
 	guard(mutex)(&loopback->cable_lock);
 	cable = loopback->cables[kcontrol->id.subdevice][kcontrol->id.device ^ 1];
 	if (cable != NULL) {
-		unsigned int running = cable->running ^ cable->pause;
+		unsigned int running = loopback_active_streams(cable);
 
 		val = (running & (1 << SNDRV_PCM_STREAM_PLAYBACK)) ? 1 : 0;
 	}
-- 
2.43.0


