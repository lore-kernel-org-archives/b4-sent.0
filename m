From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 01:05:10 +0800
Subject: [PATCH 1/4] media: cx18: keep the ALSA PCM copy inside the buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-cx18-ivtv-bounds-v1-1-8d451af5ec19@gmail.com>
References: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
In-Reply-To: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
To: Andy Walls <awalls@md.metrocast.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Hans Verkuil <hverkuil@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490309; l=2276;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=P04kckkjbn2HgzgTWpa821I6fSX6In5tJsZuWP4ZPbA=;
 b=ITNL1Fh+F0z99tV+TYDnEph+4iG2CxtHwBvznuZAx44bpuQJHdxErJkxeFyYXa3VDiKjFHNhH
 3VHxbxUZcqSCCV/TTIxGO8yJxJsS8Q68yunOC8lA5krT6srZ5io5eMM
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If an application sets an ALSA buffer smaller than one stream buffer,
cx18_alsa_announce_pcm_data() writes past the ALSA buffer and leaves
the position outside it. A second hw_params that shrinks the buffer can
also leave the position outside until prepare. The next memcpy() is
then almost 4 GiB long.

Require two stream buffers at open, as commit 648e614751db ("media:
cx231xx: Reject audio buffers smaller than two packets") does. Drop
data that does not fit. While the position is outside, drop all data.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 9972de904216 ("V4L/DVB: cx18: overhaul ALSA PCM device handling so it works")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/pci/cx18/cx18-alsa-pcm.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/media/pci/cx18/cx18-alsa-pcm.c b/drivers/media/pci/cx18/cx18-alsa-pcm.c
index bed28b4b41f7..0b7471ea5d97 100644
--- a/drivers/media/pci/cx18/cx18-alsa-pcm.c
+++ b/drivers/media/pci/cx18/cx18-alsa-pcm.c
@@ -98,6 +98,16 @@ void cx18_alsa_announce_pcm_data(struct snd_cx18_card *cxsc, u8 *pcm_data,
 	}
 
 	oldptr = cxsc->hwptr_done_capture;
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
@@ -166,6 +176,9 @@ static int snd_cx18_pcm_capture_open(struct snd_pcm_substream *substream)
 
 	runtime->hw = snd_cx18_hw_capture;
 	snd_pcm_hw_constraint_integer(runtime, SNDRV_PCM_HW_PARAM_PERIODS);
+	/* The copy wraps at most once, so require two stream buffers */
+	snd_pcm_hw_constraint_minmax(runtime, SNDRV_PCM_HW_PARAM_BUFFER_BYTES,
+				     2 * s->buf_size, UINT_MAX);
 	cxsc->capture_pcm_substream = substream;
 	runtime->private_data = cx;
 

-- 
2.34.1

