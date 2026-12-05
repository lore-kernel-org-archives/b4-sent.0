From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 01:05:11 +0800
Subject: [PATCH 2/4] media: ivtv: keep the ALSA PCM copy inside the buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-cx18-ivtv-bounds-v1-2-8d451af5ec19@gmail.com>
References: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
In-Reply-To: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
To: Andy Walls <awalls@md.metrocast.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Hans Verkuil <hverkuil@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490309; l=2285;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=h+5thp4M10TGoIwvOhgF9e5UzUV6Edd42yVda8Blp44=;
 b=D8g07quCvB4mcQs6lmXSM1gf3NoT6ONGsOmpbi71AX9gudG6hoeaUEMeTIwfae1T1PP2DQnmD
 7wqrPab/AxFDHRaLXh7XYcljNLNzTnRKUyD09zNgxqR08LathZo5LgX
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If an application sets an ALSA buffer smaller than one stream buffer,
ivtv_alsa_announce_pcm_data() writes past the ALSA buffer and leaves
the position outside it. A second hw_params that shrinks the buffer can
also leave the position outside until prepare. The next memcpy() is
then almost 4 GiB long.

Require two stream buffers at open, as commit 648e614751db ("media:
cx231xx: Reject audio buffers smaller than two packets") does. Drop
data that does not fit. While the position is outside, drop all data.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 269c11fbac4f ("[media] ivtv, ivtv-alsa: Add initial ivtv-alsa interface driver for ivtv")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/pci/ivtv/ivtv-alsa-pcm.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/media/pci/ivtv/ivtv-alsa-pcm.c b/drivers/media/pci/ivtv/ivtv-alsa-pcm.c
index 269a799ec046..7942a40bcc9b 100644
--- a/drivers/media/pci/ivtv/ivtv-alsa-pcm.c
+++ b/drivers/media/pci/ivtv/ivtv-alsa-pcm.c
@@ -95,6 +95,16 @@ static void ivtv_alsa_announce_pcm_data(struct snd_ivtv_card *itvsc,
 	}
 
 	oldptr = itvsc->hwptr_done_capture;
+	/*
+	 * The copy below wraps at most once. A second hw_params with a
+	 * smaller buffer can also leave the position outside the buffer
+	 * until prepare resets it.
+	 */
+	if (length > runtime->buffer_size || oldptr >= runtime->buffer_size) {
+		dprintk("data does not fit in the buffer - ignoring\n");
+		return;
+	}
+
 	if (oldptr + length >= runtime->buffer_size) {
 		unsigned int cnt =
 			runtime->buffer_size - oldptr;
@@ -168,6 +178,9 @@ static int snd_ivtv_pcm_capture_open(struct snd_pcm_substream *substream)
 
 	runtime->hw = snd_ivtv_hw_capture;
 	snd_pcm_hw_constraint_integer(runtime, SNDRV_PCM_HW_PARAM_PERIODS);
+	/* The copy wraps at most once, so require two stream buffers */
+	snd_pcm_hw_constraint_minmax(runtime, SNDRV_PCM_HW_PARAM_BUFFER_BYTES,
+				     2 * s->buf_size, UINT_MAX);
 	itvsc->capture_pcm_substream = substream;
 	runtime->private_data = itv;
 

-- 
2.34.1

