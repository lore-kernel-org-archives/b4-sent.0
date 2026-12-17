From: Bin Luo <luob87709@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH v2] ALSA: aloop: Fix format mismatch bypass via
 paused/suspended capture
Date: Thu, 17 Dec 2026 11:37:53 +0800
Message-ID: <20261217033753.521-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797478673; l=13647;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=uNXJRlqwTdTKmqJBE4wKLPB01KvuNi8LR9H56jpg59w=;
 b=OglWy++f8/UcSHfpI3D4G0DBs7+j9xZU6Z1dKihmK4iyf0tCfPFG+9UZEh2RS7wQExm/9vn5H
 +RF6blS9ImWB66ldQsCfJKo9PabrE4KRYCHXTWUAXIPfzF2/T/xslHL
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In loopback_check_format(), a playback stream starting with parameters
that differ from capture only stops capture when cruntime->state is
SNDRV_PCM_STATE_RUNNING.  If capture is in SNDRV_PCM_STATE_PAUSED or
SNDRV_PCM_STATE_SUSPENDED, playback starts without stopping capture.
Capture can then be resumed via SNDRV_PCM_TRIGGER_PAUSE_RELEASE or
SNDRV_PCM_TRIGGER_RESUME alongside the running playback stream with
incompatible format, rate, channels, or interleaved access mode.

A second race window exists when capture has set cable->running in
loopback_trigger(START) before ALSA core updates cruntime->state to
SNDRV_PCM_STATE_RUNNING in snd_pcm_post_start(): a concurrent playback
start sees cruntime->state == SNDRV_PCM_STATE_PREPARED, skips stopping
capture, and both streams run with mismatched parameters.

When playback runs in non-interleaved mode with fewer channels than
capture (for example, 1-channel non-interleaved playback with a 4 KiB
buffer and 32-channel interleaved capture), copy_play_buf_part_n()
iterates over capture's channel count while indexing play->dma_area by
play->channel_buf_n, reading past the end of the vmalloc buffer and
crashing in timer softirq context:

  BUG: unable to handle page fault for address: ffffc90000c30000
  Oops: Oops: 0000 [#1] SMP KASAN NOPTI
  RIP: 0010:memcpy+0xc/0x30
  Call Trace:
   copy_play_buf+0x441/0xa20
   loopback_jiffies_timer_pos_update+0x937/0xd90
   loopback_jiffies_timer_function+0x67/0x190

Fix this cleanly without breaking ALSA core teardown on paused streams:
- Compute active streams via loopback_active_streams()
  (cable->running & ~cable->pause) instead of XOR so a cleared running
  bit with a set pause bit can never evaluate as active.
- Extract loopback_params_mismatch() and stop capture in
  loopback_check_format() whenever capture has cable->running set or is
  in RUNNING, PAUSED, or SUSPENDED state.  After snd_pcm_stop() returns,
  clear capture's cable->running and cable->pause bits under cable->lock
  and stop its timer if it was still active (covering non-running states
  where snd_pcm_do_stop() skips trigger(STOP)).
- In loopback_trigger(), check format on playback PAUSE_RELEASE/RESUME,
  re-verify capture parameters under cable->lock on START, and on capture
  PAUSE_RELEASE/RESUME avoid returning -EIO (which would trigger
  snd_pcm_undo_pause() and break snd_pcm_drop()/prepare()/drain()/close()
  on paused streams); instead clear capture's bits without starting its
  timer if a mismatched playback is already active, and only restart the
  timer when cable->running is still set.
- Guard copy_play_buf() in loopback_jiffies_timer_pos_update() and
  loopback_snd_timer_period_elapsed() against parameter mismatches under
  cable->lock, and serialize cable->valid/running/pause cleanup under
  cable->lock in loopback_prepare(), loopback_hw_free(), and free_cable().

Fixes: 5de9e45fcfcc ("ALSA: snd-aloop - add pause support")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2 (addressing Sashiko AI review):
- Replace cable->running ^ cable->pause with cable->running & ~cable->pause
  everywhere so running=0, pause=1 can never evaluate as active.
- Do not return -EIO from capture SNDRV_PCM_TRIGGER_PAUSE_RELEASE/RESUME,
  avoiding snd_pcm_undo_pause() bit inversion and preserving snd_pcm_drop(),
  snd_pcm_prepare(), snd_pcm_drain(), and close() on paused capture streams.
- Check (cable->running & BIT(CAPTURE)) in loopback_check_format() to close
  the snd_pcm_do_start()..snd_pcm_post_start() PREPARED state window, clear
  capture running/pause bits after snd_pcm_stop() returns, and guard
  copy_play_buf() against parameter mismatch under cable->lock.
- Added KVM regression tests for drop/prepare/drain/close on paused capture
  with mismatched prepared playback in both jiffies and hrtimer modes.

 sound/drivers/aloop.c | 114 +++++++++++++++++++++++++++++++++++-------
 1 file changed, 97 insertions(+), 17 deletions(-)

diff --git a/sound/drivers/aloop.c b/sound/drivers/aloop.c
index 824d320..4e0a02e 100644
--- a/sound/drivers/aloop.c
+++ b/sound/drivers/aloop.c
@@ -196,6 +196,11 @@ static inline unsigned int frac_pos(struct loopback_pcm *dpcm, unsigned int x)
 	return x;
 }
 
+static inline unsigned int loopback_active_streams(const struct loopback_cable *cable)
+{
+	return cable->running & ~cable->pause;
+}
+
 static inline struct loopback_setup *get_setup(struct loopback_pcm *dpcm)
 {
 	int device = dpcm->substream->pstr->pcm->device;
@@ -316,7 +321,7 @@ static int loopback_snd_timer_stop(struct loopback_pcm *dpcm)
 	int err;
 
 	/* only stop if both devices (playback and capture) are not running */
-	if (cable->running ^ cable->pause)
+	if (loopback_active_streams(cable))
 		return 0;
 
 	err = snd_timer_stop(cable->snd_timer.instance);
@@ -384,6 +389,21 @@ static bool is_access_interleaved(snd_pcm_access_t access)
 	}
 };
 
+static bool loopback_params_mismatch(struct loopback_pcm *dpcm_play,
+				     struct loopback_pcm *dpcm_capt)
+{
+	struct snd_pcm_runtime *runtime = dpcm_play->substream->runtime;
+	struct snd_pcm_runtime *cruntime = dpcm_capt->substream->runtime;
+
+	if (!runtime || !cruntime)
+		return true;
+	return runtime->format != cruntime->format ||
+	       runtime->rate != cruntime->rate ||
+	       runtime->channels != cruntime->channels ||
+	       is_access_interleaved(runtime->access) !=
+	       is_access_interleaved(cruntime->access);
+}
+
 static int loopback_check_format(struct loopback_cable *cable, int stream)
 {
 	struct loopback_pcm *dpcm_play, *dpcm_capt;
@@ -391,7 +411,7 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 	struct loopback_setup *setup;
 	struct snd_card *card;
 	bool stop_capture = false;
-	int check;
+	bool check;
 
 	scoped_guard(spinlock_irqsave, &cable->lock) {
 		dpcm_play = cable->streams[SNDRV_PCM_STREAM_PLAYBACK];
@@ -407,11 +427,7 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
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
@@ -419,7 +435,11 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 			 */
 			if (check && stream == SNDRV_PCM_STREAM_CAPTURE)
 				return -EIO;
-			else if (check && cruntime->state == SNDRV_PCM_STATE_RUNNING) {
+			else if (check &&
+				 ((cable->running & (1 << SNDRV_PCM_STREAM_CAPTURE)) ||
+				  cruntime->state == SNDRV_PCM_STATE_RUNNING ||
+				  cruntime->state == SNDRV_PCM_STATE_PAUSED ||
+				  cruntime->state == SNDRV_PCM_STATE_SUSPENDED)) {
 				/* close must not free the peer runtime below */
 				snd_refcount_get(&cable->stop_count);
 				stop_capture = true;
@@ -454,6 +474,17 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 
 	if (stop_capture) {
 		snd_pcm_stop(dpcm_capt->substream, SNDRV_PCM_STATE_DRAINING);
+		scoped_guard(spinlock_irqsave, &cable->lock) {
+			if (cable->streams[SNDRV_PCM_STREAM_CAPTURE] == dpcm_capt) {
+				bool was_active = loopback_active_streams(cable) &
+						  (1 << SNDRV_PCM_STREAM_CAPTURE);
+
+				cable->running &= ~(1 << SNDRV_PCM_STREAM_CAPTURE);
+				cable->pause &= ~(1 << SNDRV_PCM_STREAM_CAPTURE);
+				if (was_active)
+					cable->ops->stop(dpcm_capt);
+			}
+		}
 		snd_refcount_put(&cable->stop_count);
 	}
 
@@ -483,6 +514,12 @@ static int loopback_trigger(struct snd_pcm_substream *substream, int cmd)
 		dpcm->pcm_rate_shift = 0;
 		dpcm->last_drift = 0;
 		scoped_guard(spinlock, &cable->lock) {
+			if (substream->stream == SNDRV_PCM_STREAM_CAPTURE &&
+			    cable->valid == CABLE_VALID_BOTH &&
+			    (!cable->streams[SNDRV_PCM_STREAM_PLAYBACK] ||
+			     loopback_params_mismatch(cable->streams[SNDRV_PCM_STREAM_PLAYBACK],
+						      dpcm)))
+				return -EIO;
 			cable->running |= stream;
 			cable->pause &= ~stream;
 			err = cable->ops->start(dpcm);
@@ -510,10 +547,26 @@ static int loopback_trigger(struct snd_pcm_substream *substream, int cmd)
 		break;
 	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
 	case SNDRV_PCM_TRIGGER_RESUME:
+		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK) {
+			err = loopback_check_format(cable, substream->stream);
+			if (err < 0)
+				return err;
+		}
 		scoped_guard(spinlock, &cable->lock) {
+			if (substream->stream == SNDRV_PCM_STREAM_CAPTURE &&
+			    cable->valid == CABLE_VALID_BOTH &&
+			    (loopback_active_streams(cable) & (1 << SNDRV_PCM_STREAM_PLAYBACK)) &&
+			    (!cable->streams[SNDRV_PCM_STREAM_PLAYBACK] ||
+			     loopback_params_mismatch(cable->streams[SNDRV_PCM_STREAM_PLAYBACK],
+						      dpcm))) {
+				cable->running &= ~stream;
+				cable->pause &= ~stream;
+				break;
+			}
 			dpcm->last_jiffies = jiffies;
 			cable->pause &= ~stream;
-			err = cable->ops->start(dpcm);
+			if (cable->running & stream)
+				err = cable->ops->start(dpcm);
 		}
 		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK)
 			loopback_active_notify(dpcm);
@@ -584,7 +637,11 @@ static int loopback_prepare(struct snd_pcm_substream *substream)
             (get_setup(dpcm)->notify &&
 	     substream->stream == SNDRV_PCM_STREAM_PLAYBACK))
 		params_change(substream);
-	cable->valid |= 1 << substream->stream;
+	scoped_guard(spinlock_irq, &cable->lock) {
+		cable->valid |= 1 << substream->stream;
+		cable->running &= ~(1 << substream->stream);
+		cable->pause &= ~(1 << substream->stream);
+	}
 
 	return 0;
 }
@@ -721,7 +778,7 @@ static unsigned int loopback_jiffies_timer_pos_update
 	unsigned int running, count1, count2;
 
 	cur_jiffies = jiffies;
-	running = cable->running ^ cable->pause;
+	running = loopback_active_streams(cable);
 	if (running & (1 << SNDRV_PCM_STREAM_PLAYBACK)) {
 		delta_play = cur_jiffies - dpcm_play->last_jiffies;
 		dpcm_play->last_jiffies += delta_play;
@@ -752,6 +809,12 @@ static unsigned int loopback_jiffies_timer_pos_update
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
@@ -854,7 +917,7 @@ static void loopback_snd_timer_period_elapsed(struct loopback_cable *cable,
 	bool xrun = false;
 
 	scoped_guard(spinlock_irqsave, &cable->lock) {
-		running = cable->running ^ cable->pause;
+		running = loopback_active_streams(cable);
 		/* no need to do anything if no stream is running */
 		if (!running)
 			return;
@@ -897,9 +960,20 @@ static void loopback_snd_timer_period_elapsed(struct loopback_cable *cable,
 		/* The same timer interrupt is used for playback and capture device */
 		if ((running & (1 << SNDRV_PCM_STREAM_PLAYBACK)) &&
 		    (running & (1 << SNDRV_PCM_STREAM_CAPTURE))) {
-			copy_play_buf(dpcm_play, dpcm_capt, elapsed_bytes);
-			bytepos_finish(dpcm_play, elapsed_bytes);
-			bytepos_finish(dpcm_capt, elapsed_bytes);
+			if (unlikely(loopback_params_mismatch(dpcm_play, dpcm_capt))) {
+				struct snd_pcm_runtime *cruntime =
+					dpcm_capt->substream->runtime;
+				unsigned int capt_bytes =
+					frames_to_bytes(cruntime, cruntime->period_size);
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
@@ -1069,7 +1143,11 @@ static int loopback_hw_free(struct snd_pcm_substream *substream)
 	struct loopback_cable *cable = dpcm->cable;
 
 	guard(mutex)(&dpcm->loopback->cable_lock);
-	cable->valid &= ~(1 << substream->stream);
+	scoped_guard(spinlock_irq, &cable->lock) {
+		cable->valid &= ~(1 << substream->stream);
+		cable->running &= ~(1 << substream->stream);
+		cable->pause &= ~(1 << substream->stream);
+	}
 	return 0;
 }
 
@@ -1179,6 +1257,8 @@ static void free_cable(struct snd_pcm_substream *substream)
 
 	scoped_guard(spinlock_irq, &cable->lock) {
 		cable->streams[substream->stream] = NULL;
+		cable->running &= ~(1 << substream->stream);
+		cable->pause &= ~(1 << substream->stream);
 		other_alive = cable->streams[!substream->stream];
 	}
 
@@ -1624,7 +1704,7 @@ static int loopback_active_get(struct snd_kcontrol *kcontrol,
 	guard(mutex)(&loopback->cable_lock);
 	cable = loopback->cables[kcontrol->id.subdevice][kcontrol->id.device ^ 1];
 	if (cable != NULL) {
-		unsigned int running = cable->running ^ cable->pause;
+		unsigned int running = loopback_active_streams(cable);
 
 		val = (running & (1 << SNDRV_PCM_STREAM_PLAYBACK)) ? 1 : 0;
 	}
-- 
2.43.0


