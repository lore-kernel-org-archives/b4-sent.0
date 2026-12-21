From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:26 +0900
Subject: [PATCH v36 05/16] ALSA: pcm: handle a rejected playback START
 during drain
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-5-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=4079;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=MrNtSRWmATJFJscpb4TZQ6Nn22LqNp972rKeq65cOKo=;
 b=Slc//ogEkqcD4nUxmzJHWkoCp9cpbPAPs9UPo9LFUl38OduvgyDUgpRwnGt7jlhj7JZzQKvn4
 oisad5zezmVC2X4xdWOJrQzS9KituXdIVxEYcyS3CWLauNZ0oB5OMz6
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A prepared stream with buffered samples needs START before drain.
Propagate a failed START and undo earlier software transitions in the
group. Stop members started by this drain and restore previously
running members where possible. A hardware drain already submitted
cannot be withdrawn.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 include/sound/pcm.h     |  1 +
 sound/core/pcm_native.c | 39 +++++++++++++++++++++++++++++++++++----
 2 files changed, 36 insertions(+), 4 deletions(-)

diff --git a/include/sound/pcm.h b/include/sound/pcm.h
index 68324a7dbbd5d0b350d92943ff79a2a16f6615a0..65ed8e6d39dd527ab1b37e390986737aaeeef461 100644
--- a/include/sound/pcm.h
+++ b/include/sound/pcm.h
@@ -363,6 +363,7 @@ struct snd_pcm_runtime {
 	snd_pcm_state_t state;		/* stream state */
 	snd_pcm_state_t suspended_state; /* suspended stream state */
 	struct snd_pcm_substream *trigger_master;
+	snd_pcm_state_t drain_initial_state;
 	struct timespec64 trigger_tstamp;	/* trigger timestamp */
 	bool trigger_tstamp_latched;     /* trigger timestamp latched in low-level driver/hardware */
 	int overrange;
diff --git a/sound/core/pcm_native.c b/sound/core/pcm_native.c
index 1236408e7c131077e1f4e8b9e812afa6914eb4bb..bf3fbbff6f01df1f6f4adf1e5c89df319c2c645e 100644
--- a/sound/core/pcm_native.c
+++ b/sound/core/pcm_native.c
@@ -2205,10 +2205,32 @@ static int snd_pcm_pre_drain_init(struct snd_pcm_substream *substream,
 	case SNDRV_PCM_STATE_SUSPENDED:
 		return -EBADFD;
 	}
+	runtime->drain_initial_state = runtime->state;
 	runtime->trigger_master = substream;
 	return 0;
 }
 
+static void snd_pcm_undo_drain_init(struct snd_pcm_substream *substream,
+				    snd_pcm_state_t state)
+{
+	struct snd_pcm_runtime *runtime = substream->runtime;
+
+	if (substream->stream != SNDRV_PCM_STREAM_PLAYBACK ||
+	    runtime->state != SNDRV_PCM_STATE_DRAINING)
+		return;
+
+	/* A submitted hardware drain cannot be withdrawn. */
+	if (runtime->drain_initial_state == SNDRV_PCM_STATE_RUNNING &&
+	    !(runtime->hw.info & SNDRV_PCM_INFO_DRAIN_TRIGGER)) {
+		__snd_pcm_set_state(runtime, SNDRV_PCM_STATE_RUNNING);
+		return;
+	}
+	if (runtime->drain_initial_state == SNDRV_PCM_STATE_PREPARED) {
+		snd_pcm_do_stop(substream, SNDRV_PCM_STATE_SETUP);
+		snd_pcm_post_stop(substream, SNDRV_PCM_STATE_SETUP);
+	}
+}
+
 static int snd_pcm_do_drain_init(struct snd_pcm_substream *substream,
 				 snd_pcm_state_t state)
 {
@@ -2218,7 +2240,10 @@ static int snd_pcm_do_drain_init(struct snd_pcm_substream *substream,
 		case SNDRV_PCM_STATE_PREPARED:
 			/* start playback stream if possible */
 			if (! snd_pcm_playback_empty(substream)) {
-				snd_pcm_do_start(substream, SNDRV_PCM_STATE_DRAINING);
+				int err = snd_pcm_do_start(substream, SNDRV_PCM_STATE_DRAINING);
+
+				if (err < 0)
+					return err;
 				snd_pcm_post_start(substream, SNDRV_PCM_STATE_DRAINING);
 			} else {
 				__snd_pcm_set_state(runtime, SNDRV_PCM_STATE_SETUP);
@@ -2247,9 +2272,14 @@ static int snd_pcm_do_drain_init(struct snd_pcm_substream *substream,
 
 	if (runtime->state == SNDRV_PCM_STATE_DRAINING &&
 	    runtime->trigger_master == substream &&
-	    (runtime->hw.info & SNDRV_PCM_INFO_DRAIN_TRIGGER))
-		return substream->ops->trigger(substream,
-					       SNDRV_PCM_TRIGGER_DRAIN);
+	    (runtime->hw.info & SNDRV_PCM_INFO_DRAIN_TRIGGER)) {
+		int err = substream->ops->trigger(substream, SNDRV_PCM_TRIGGER_DRAIN);
+
+		/* Group rollback only visits members preceding this one. */
+		if (err < 0)
+			snd_pcm_undo_drain_init(substream, state);
+		return err;
+	}
 
 	return 0;
 }
@@ -2262,6 +2292,7 @@ static void snd_pcm_post_drain_init(struct snd_pcm_substream *substream,
 static const struct action_ops snd_pcm_action_drain_init = {
 	.pre_action = snd_pcm_pre_drain_init,
 	.do_action = snd_pcm_do_drain_init,
+	.undo_action = snd_pcm_undo_drain_init,
 	.post_action = snd_pcm_post_drain_init
 };
 

-- 
Git-157)

