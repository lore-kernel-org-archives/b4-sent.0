From: Bin Luo <luob87709@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH] ALSA: aloop: Fix format mismatch bypass via
 paused/suspended capture
Date: Wed, 16 Dec 2026 19:53:38 +0800
Message-ID: <20261216115338.399-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797422018; l=7022;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=FZpuH2owkmPz3GJibK0E81Y5wn6WXqFEl+LQDba00UQ=;
 b=wA5RwMEk3b6ZqYrQjmEc2XxUSHA5ApCVazLGAHqcMzLgEohM1JricgMx6F8JCbl4C0Zp8rwKc
 3htj0tiHLvFB2PcA0sAjrm4xqhFDSxKkGHezHk5m0n61/k+xnaKlK61
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In loopback_check_format(), a playback stream starting with parameters
that differ from capture only stops capture when cruntime->state is
SNDRV_PCM_STATE_RUNNING.  If capture is in SNDRV_PCM_STATE_PAUSED or
SNDRV_PCM_STATE_SUSPENDED, playback starts without stopping capture.
Moreover, loopback_trigger() does not call loopback_check_format() on
SNDRV_PCM_TRIGGER_PAUSE_RELEASE or SNDRV_PCM_TRIGGER_RESUME, allowing
the paused capture stream to resume alongside a running playback stream
with incompatible format, rate, channels, or interleaved access mode.

A second window also exists in loopback_trigger(): loopback_check_format()
releases cable->lock before loopback_trigger() re-acquires it to mark the
stream running, while cable->valid updates in loopback_prepare() and
loopback_hw_free() were not serialized with cable->lock.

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

Fix this by:
- Extracting a loopback_params_mismatch() helper and stopping capture in
  loopback_check_format() when capture is RUNNING, PAUSED, or SUSPENDED
  (also clearing capture's cable->running and cable->pause bits for
  non-running states since snd_pcm_stop() skips trigger(STOP) when
  !snd_pcm_running()).
- Calling loopback_check_format() on SNDRV_PCM_TRIGGER_PAUSE_RELEASE and
  SNDRV_PCM_TRIGGER_RESUME, and re-checking capture parameter match under
  cable->lock before enabling capture in START, PAUSE_RELEASE, and RESUME.
- Updating cable->valid under cable->lock in loopback_prepare() and
  loopback_hw_free().

Fixes: 5de9e45fcfcc ("ALSA: snd-aloop - add pause support")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 sound/drivers/aloop.c | 55 ++++++++++++++++++++++++++++++++++++-------
 1 file changed, 46 insertions(+), 9 deletions(-)

diff --git a/sound/drivers/aloop.c b/sound/drivers/aloop.c
index 824d320..89392e9 100644
--- a/sound/drivers/aloop.c
+++ b/sound/drivers/aloop.c
@@ -384,6 +384,21 @@ static bool is_access_interleaved(snd_pcm_access_t access)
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
@@ -391,7 +406,7 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 	struct loopback_setup *setup;
 	struct snd_card *card;
 	bool stop_capture = false;
-	int check;
+	bool check;
 
 	scoped_guard(spinlock_irqsave, &cable->lock) {
 		dpcm_play = cable->streams[SNDRV_PCM_STREAM_PLAYBACK];
@@ -407,11 +422,7 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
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
@@ -419,7 +430,14 @@ static int loopback_check_format(struct loopback_cable *cable, int stream)
 			 */
 			if (check && stream == SNDRV_PCM_STREAM_CAPTURE)
 				return -EIO;
-			else if (check && cruntime->state == SNDRV_PCM_STATE_RUNNING) {
+			else if (check &&
+				 (cruntime->state == SNDRV_PCM_STATE_RUNNING ||
+				  cruntime->state == SNDRV_PCM_STATE_PAUSED ||
+				  cruntime->state == SNDRV_PCM_STATE_SUSPENDED)) {
+				if (cruntime->state != SNDRV_PCM_STATE_RUNNING) {
+					cable->running &= ~(1 << SNDRV_PCM_STREAM_CAPTURE);
+					cable->pause &= ~(1 << SNDRV_PCM_STREAM_CAPTURE);
+				}
 				/* close must not free the peer runtime below */
 				snd_refcount_get(&cable->stop_count);
 				stop_capture = true;
@@ -483,6 +501,12 @@ static int loopback_trigger(struct snd_pcm_substream *substream, int cmd)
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
@@ -510,7 +534,16 @@ static int loopback_trigger(struct snd_pcm_substream *substream, int cmd)
 		break;
 	case SNDRV_PCM_TRIGGER_PAUSE_RELEASE:
 	case SNDRV_PCM_TRIGGER_RESUME:
+		err = loopback_check_format(cable, substream->stream);
+		if (err < 0)
+			return err;
 		scoped_guard(spinlock, &cable->lock) {
+			if (substream->stream == SNDRV_PCM_STREAM_CAPTURE &&
+			    cable->valid == CABLE_VALID_BOTH &&
+			    (!cable->streams[SNDRV_PCM_STREAM_PLAYBACK] ||
+			     loopback_params_mismatch(cable->streams[SNDRV_PCM_STREAM_PLAYBACK],
+						      dpcm)))
+				return -EIO;
 			dpcm->last_jiffies = jiffies;
 			cable->pause &= ~stream;
 			err = cable->ops->start(dpcm);
@@ -584,7 +617,9 @@ static int loopback_prepare(struct snd_pcm_substream *substream)
             (get_setup(dpcm)->notify &&
 	     substream->stream == SNDRV_PCM_STREAM_PLAYBACK))
 		params_change(substream);
-	cable->valid |= 1 << substream->stream;
+	scoped_guard(spinlock_irq, &cable->lock) {
+		cable->valid |= 1 << substream->stream;
+	}
 
 	return 0;
 }
@@ -1069,7 +1104,9 @@ static int loopback_hw_free(struct snd_pcm_substream *substream)
 	struct loopback_cable *cable = dpcm->cable;
 
 	guard(mutex)(&dpcm->loopback->cable_lock);
-	cable->valid &= ~(1 << substream->stream);
+	scoped_guard(spinlock_irq, &cable->lock) {
+		cable->valid &= ~(1 << substream->stream);
+	}
 	return 0;
 }
 
-- 
2.43.0


