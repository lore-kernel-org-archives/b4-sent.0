From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 29 Dec 2026 18:55:55 -0600
Subject: [PATCH] media: go7007: only copy audio while the PCM stream is
 running
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-kbug-v058-v1-1-4c3eceab6953@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAJpWNGsC/yXM0QpAMBSA4VfRubaaU4RXkQvbjjkU2kxqeXfD5
 Vd/fwRPjslDm0VwdLLnbU0o8gz0NKyWBJtkQIlVgdiIRQUrTlnWwihjJKLWo0RI/e5o5Ot7df1
 vH9RM+ngHcN8PG8Z0+G0AAAA=
X-Change-ID: 20261229-kbug-v058-dbdd022ccf02
To: Hans Verkuil <hverkuil@kernel.org>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Takashi Iwai <tiwai@suse.de>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798592154; l=6689;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=oNhnqpXhNUYziaeL9sWgEPIyN88e7z8Mk/FfSO6Wbg0=;
 b=+1rLK4LgZJw7OvWuxru03VU8ghEi2e8eqUHrcIcjCdtwo8ZbZysXxJcrcSqwyZJZLjADhMstM
 aDPHom4N6l/CzHuuc6dY7pQu45To+KnXclh7KRO1HuEZ0b1/Ei4RZUK
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

parse_audio_stream_data() is installed by hw_params and copies every
audio URB into the PCM buffer, whether or not the stream is running.
w_idx is only reset on STOP, so after hw_params with a smaller buffer
the wrap path passes a negative length to memcpy(). The completion can
also run while hw_params, hw_free or close reallocates or frees the
buffer, and before frame_bits is set, causing a use-after-free write
or a division by zero.

Copy only while the stream is running, checked under the PCM stream
lock, as the PCM core does not change the buffer of a running stream.
Make close wait for a completion in progress.

Found by a formal verification tool (CN) and AI-assisted code review.

Fixes: 866b8695d67e ("Staging: add the go7007 video driver")
Cc: stable@vger.kernel.org
Cc: Takashi Iwai <tiwai@suse.de>
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/media/usb/go7007/go7007-usb.o
  drivers/media/usb/go7007/snd-go7007.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/media/usb/go7007/go7007-usb.c |  6 +++--
 drivers/media/usb/go7007/snd-go7007.c | 46 ++++++++++++++++++++---------------
 2 files changed, 31 insertions(+), 21 deletions(-)

diff --git a/drivers/media/usb/go7007/go7007-usb.c b/drivers/media/usb/go7007/go7007-usb.c
index dc5b8750a110..f6548807e932 100644
--- a/drivers/media/usb/go7007/go7007-usb.c
+++ b/drivers/media/usb/go7007/go7007-usb.c
@@ -808,6 +808,7 @@ static void go7007_usb_read_video_pipe_complete(struct urb *urb)
 static void go7007_usb_read_audio_pipe_complete(struct urb *urb)
 {
 	struct go7007 *go = (struct go7007 *)urb->context;
+	void (*audio_deliver)(struct go7007 *go, u8 *buf, int length);
 	int r, status = urb->status;
 
 	if (!vb2_is_streaming(&go->vidq))
@@ -821,8 +822,9 @@ static void go7007_usb_read_audio_pipe_complete(struct urb *urb)
 		dev_err(go->dev, "short read in audio pipe!\n");
 		return;
 	}
-	if (go->audio_deliver != NULL)
-		go->audio_deliver(go, urb->transfer_buffer, urb->actual_length);
+	audio_deliver = READ_ONCE(go->audio_deliver);
+	if (audio_deliver)
+		audio_deliver(go, urb->transfer_buffer, urb->actual_length);
 	r = usb_submit_urb(urb, GFP_ATOMIC);
 	if (r < 0)
 		dev_err(go->dev, "error in audio pipe: %d\n", r);
diff --git a/drivers/media/usb/go7007/snd-go7007.c b/drivers/media/usb/go7007/snd-go7007.c
index 01d547ad678d..5118c3886d60 100644
--- a/drivers/media/usb/go7007/snd-go7007.c
+++ b/drivers/media/usb/go7007/snd-go7007.c
@@ -40,7 +40,6 @@ struct go7007_snd {
 	int w_idx;
 	int hw_ptr;
 	int avail;
-	int capturing;
 };
 
 static const struct snd_pcm_hardware go7007_snd_capture_hw = {
@@ -64,16 +63,25 @@ static const struct snd_pcm_hardware go7007_snd_capture_hw = {
 static void parse_audio_stream_data(struct go7007 *go, u8 *buf, int length)
 {
 	struct go7007_snd *gosnd = go->snd_context;
-	struct snd_pcm_runtime *runtime = gosnd->substream->runtime;
-	int frames = bytes_to_frames(runtime, length);
+	struct snd_pcm_substream *substream;
+	struct snd_pcm_runtime *runtime;
 	unsigned long flags;
+	int frames;
 
 	spin_lock_irqsave(&gosnd->lock, flags);
+	substream = gosnd->substream;
+	if (!substream)
+		goto unlock;
+	snd_pcm_stream_lock(substream);
+	spin_unlock(&gosnd->lock);
+	if (!snd_pcm_running(substream))
+		goto unlock_stream;
+	runtime = substream->runtime;
+	frames = bytes_to_frames(runtime, length);
 	gosnd->hw_ptr += frames;
 	if (gosnd->hw_ptr >= runtime->buffer_size)
 		gosnd->hw_ptr -= runtime->buffer_size;
 	gosnd->avail += frames;
-	spin_unlock_irqrestore(&gosnd->lock, flags);
 	if (gosnd->w_idx + length > runtime->dma_bytes) {
 		int cpy = runtime->dma_bytes - gosnd->w_idx;
 
@@ -84,15 +92,15 @@ static void parse_audio_stream_data(struct go7007 *go, u8 *buf, int length)
 	}
 	memcpy(runtime->dma_area + gosnd->w_idx, buf, length);
 	gosnd->w_idx += length;
-	spin_lock_irqsave(&gosnd->lock, flags);
-	if (gosnd->avail < runtime->period_size) {
-		spin_unlock_irqrestore(&gosnd->lock, flags);
-		return;
+	if (gosnd->avail >= runtime->period_size) {
+		gosnd->avail -= runtime->period_size;
+		snd_pcm_period_elapsed_under_stream_lock(substream);
 	}
-	gosnd->avail -= runtime->period_size;
+unlock_stream:
+	snd_pcm_stream_unlock_irqrestore(substream, flags);
+	return;
+unlock:
 	spin_unlock_irqrestore(&gosnd->lock, flags);
-	if (gosnd->capturing)
-		snd_pcm_period_elapsed(gosnd->substream);
 }
 
 static int go7007_snd_hw_params(struct snd_pcm_substream *substream,
@@ -100,7 +108,7 @@ static int go7007_snd_hw_params(struct snd_pcm_substream *substream,
 {
 	struct go7007 *go = snd_pcm_substream_chip(substream);
 
-	go->audio_deliver = parse_audio_stream_data;
+	WRITE_ONCE(go->audio_deliver, parse_audio_stream_data);
 	return 0;
 }
 
@@ -108,7 +116,7 @@ static int go7007_snd_hw_free(struct snd_pcm_substream *substream)
 {
 	struct go7007 *go = snd_pcm_substream_chip(substream);
 
-	go->audio_deliver = NULL;
+	WRITE_ONCE(go->audio_deliver, NULL);
 	return 0;
 }
 
@@ -134,8 +142,14 @@ static int go7007_snd_capture_close(struct snd_pcm_substream *substream)
 {
 	struct go7007 *go = snd_pcm_substream_chip(substream);
 	struct go7007_snd *gosnd = go->snd_context;
+	unsigned long flags;
 
+	spin_lock_irqsave(&gosnd->lock, flags);
 	gosnd->substream = NULL;
+	spin_unlock_irqrestore(&gosnd->lock, flags);
+	/* Wait for a completion that still uses the substream */
+	snd_pcm_stream_lock_irq(substream);
+	snd_pcm_stream_unlock_irq(substream);
 	return 0;
 }
 
@@ -151,13 +165,8 @@ static int go7007_snd_pcm_trigger(struct snd_pcm_substream *substream, int cmd)
 
 	switch (cmd) {
 	case SNDRV_PCM_TRIGGER_START:
-		/* Just set a flag to indicate we should signal ALSA when
-		 * sound comes in */
-		gosnd->capturing = 1;
-		return 0;
 	case SNDRV_PCM_TRIGGER_STOP:
 		gosnd->hw_ptr = gosnd->w_idx = gosnd->avail = 0;
-		gosnd->capturing = 0;
 		return 0;
 	default:
 		return -EINVAL;
@@ -219,7 +228,6 @@ int go7007_snd_init(struct go7007 *go)
 		return -ENOMEM;
 	spin_lock_init(&gosnd->lock);
 	gosnd->hw_ptr = gosnd->w_idx = gosnd->avail = 0;
-	gosnd->capturing = 0;
 	ret = snd_card_new(go->dev, index[dev], id[dev], THIS_MODULE, 0,
 			   &gosnd->card);
 	if (ret < 0)

---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261229-kbug-v058-dbdd022ccf02

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

