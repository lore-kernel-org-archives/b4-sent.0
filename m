From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:22 +0900
Subject: [PATCH v36 01/16] ALSA: pcm: snapshot software parameters under
 the stream lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-1-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=5010;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=kClw12w18fVh/64lffuR/5dz8e0N7Bj07PoZ7ngqwpI=;
 b=DO07/tkR7u0HaZ9V6itwThnwLn8ezhYpgsScp7yc80dcVsnD8dy45WgaVhHeixofYpTp3Q+AJ
 VxiAxx3cczZAaP+PSAGAuk5H0rsWNdAH3bIiXY+V6mZ5c54dAIdV6ys
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reading the proc entry can mix fields from two software parameter
updates. Take the snapshot under the stream lock and format it after
unlocking. Mark the threshold stores used by lockless capture policy
readers, including the OSS path.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 sound/core/oss/pcm_oss.c |  2 +-
 sound/core/pcm.c         | 34 +++++++++++++++++++++++++---------
 sound/core/pcm_native.c  |  5 +++--
 3 files changed, 29 insertions(+), 12 deletions(-)

diff --git a/sound/core/oss/pcm_oss.c b/sound/core/oss/pcm_oss.c
index 5588d21d60922db08d8c05310864040893faaa22..b31cac4ec4776083f8c0c0dc2b9fa86b147ddc49 100644
--- a/sound/core/oss/pcm_oss.c
+++ b/sound/core/oss/pcm_oss.c
@@ -3009,7 +3009,7 @@ static int snd_pcm_oss_mmap(struct file *file, struct vm_area_struct *area)
 	       runtime->oss.mmap_bytes);
 #endif
 	/* In mmap mode we never stop */
-	runtime->stop_threshold = runtime->boundary;
+	WRITE_ONCE(runtime->stop_threshold, runtime->boundary);
 
  unlock:
 	mutex_unlock(&runtime->oss.params_lock);
diff --git a/sound/core/pcm.c b/sound/core/pcm.c
index da285358eb6550b45dc73d17242b59b2b4dc353b..41fc947508c84ba0b729caf94b663c7a46267276 100644
--- a/sound/core/pcm.c
+++ b/sound/core/pcm.c
@@ -407,6 +407,8 @@ static void snd_pcm_substream_proc_sw_params_read(struct snd_info_entry *entry,
 {
 	struct snd_pcm_substream *substream = entry->private_data;
 	struct snd_pcm_runtime *runtime;
+	struct snd_pcm_sw_params params;
+	bool open;
 
 	guard(mutex)(&substream->pcm->open_mutex);
 	runtime = substream->runtime;
@@ -414,18 +416,32 @@ static void snd_pcm_substream_proc_sw_params_read(struct snd_info_entry *entry,
 		snd_iprintf(buffer, "closed\n");
 		return;
 	}
-	if (runtime->state == SNDRV_PCM_STATE_OPEN) {
+	scoped_guard(pcm_stream_lock_irq, substream) {
+		open = runtime->state == SNDRV_PCM_STATE_OPEN;
+		if (!open) {
+			params.tstamp_mode = runtime->tstamp_mode;
+			params.period_step = runtime->period_step;
+			params.avail_min = READ_ONCE(runtime->control->avail_min);
+			params.start_threshold = runtime->start_threshold;
+			params.stop_threshold = runtime->stop_threshold;
+			params.silence_threshold = runtime->silence_threshold;
+			params.silence_size = runtime->silence_size;
+			params.boundary = runtime->boundary;
+		}
+	}
+	if (open) {
 		snd_iprintf(buffer, "no setup\n");
 		return;
 	}
-	snd_iprintf(buffer, "tstamp_mode: %s\n", snd_pcm_tstamp_mode_name(runtime->tstamp_mode));
-	snd_iprintf(buffer, "period_step: %u\n", runtime->period_step);
-	snd_iprintf(buffer, "avail_min: %lu\n", runtime->control->avail_min);
-	snd_iprintf(buffer, "start_threshold: %lu\n", runtime->start_threshold);
-	snd_iprintf(buffer, "stop_threshold: %lu\n", runtime->stop_threshold);
-	snd_iprintf(buffer, "silence_threshold: %lu\n", runtime->silence_threshold);
-	snd_iprintf(buffer, "silence_size: %lu\n", runtime->silence_size);
-	snd_iprintf(buffer, "boundary: %lu\n", runtime->boundary);
+	snd_iprintf(buffer, "tstamp_mode: %s\n", snd_pcm_tstamp_mode_name(params.tstamp_mode));
+	snd_iprintf(buffer, "period_step: %u\n", params.period_step);
+	snd_iprintf(buffer, "avail_min: %lu\n", params.avail_min);
+	snd_iprintf(buffer, "start_threshold: %lu\n", params.start_threshold);
+	snd_iprintf(buffer, "stop_threshold: %lu\n",
+		    params.stop_threshold);
+	snd_iprintf(buffer, "silence_threshold: %lu\n", params.silence_threshold);
+	snd_iprintf(buffer, "silence_size: %lu\n", params.silence_size);
+	snd_iprintf(buffer, "boundary: %lu\n", params.boundary);
 }
 
 static void snd_pcm_substream_proc_status_read(struct snd_info_entry *entry,
diff --git a/sound/core/pcm_native.c b/sound/core/pcm_native.c
index 4f7af9e2d839e22eeb10699e542aad8099653cde..e84207e7d788da61fb940c5b8ff12b556c2f0273 100644
--- a/sound/core/pcm_native.c
+++ b/sound/core/pcm_native.c
@@ -884,7 +884,7 @@ static int snd_pcm_hw_params(struct snd_pcm_substream *substream,
 	runtime->period_step = 1;
 	runtime->control->avail_min = runtime->period_size;
 	runtime->start_threshold = 1;
-	runtime->stop_threshold = runtime->buffer_size;
+	WRITE_ONCE(runtime->stop_threshold, runtime->buffer_size);
 	runtime->silence_threshold = 0;
 	runtime->silence_size = 0;
 	runtime->boundary = runtime->buffer_size;
@@ -1076,7 +1076,8 @@ static int snd_pcm_sw_params(struct snd_pcm_substream *substream,
 		runtime->period_step = params->period_step;
 		runtime->control->avail_min = params->avail_min;
 		runtime->start_threshold = params->start_threshold;
-		runtime->stop_threshold = params->stop_threshold;
+		/* Drivers may sample the stop policy from completion context. */
+		WRITE_ONCE(runtime->stop_threshold, params->stop_threshold);
 		runtime->silence_threshold = params->silence_threshold;
 		runtime->silence_size = params->silence_size;
 		params->boundary = runtime->boundary;

-- 
Git-157)

