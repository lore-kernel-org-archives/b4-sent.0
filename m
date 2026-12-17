From: Bin Luo <luob87709@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v4 1/2] ALSA: pcm: Add snd_pcm_stop_single()
Date: Thu, 17 Dec 2026 16:18:39 +0800
Message-ID: <20261217081838.453-2-luob87709@gmail.com>
In-Reply-To: <20261217081838.453-1-luob87709@gmail.com>
References: <20261217081838.453-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797495518; l=2911;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=eYNY2nB8B+y3uhTyZ/0Zwc8c3l1n15OGBWarKWWA9tA=;
 b=d6c9NqoLaR3g96T2cLCuk1X/HSfuC/tAWqvxy0VeLCb2jxtZPSOAXRwjeMuOAEthnj/sJ6VfM
 AsU9WkARfOyCMZn/C53LYsiXCKMc+mOlPj5ZUldFgYtOC15ednakm4q
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

snd_pcm_stop() executes snd_pcm_action(&snd_pcm_action_stop, ...), which
acquires the linked group lock (potentially dropping and reacquiring the
substream lock under contention) and stops every substream linked via
SNDRV_PCM_IOCTL_LINK.

When a driver such as snd-aloop needs to stop only a single mismatched
capture substream without disturbing a linked playback peer or dropping
the substream lock, snd_pcm_action_single() is needed, matching what
snd_pcm_drain_done() already does for SNDRV_PCM_STATE_SETUP.

Export snd_pcm_stop_single() for callers that already hold the substream
lock and want to stop only that substream into a target state, and have
snd_pcm_drain_done() delegate to it.

Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 include/sound/pcm.h     |  2 ++
 sound/core/pcm_native.c | 21 +++++++++++++++++++--
 2 files changed, 21 insertions(+), 2 deletions(-)

diff --git a/include/sound/pcm.h b/include/sound/pcm.h
index 1cf511f..fb4ef1c 100644
--- a/include/sound/pcm.h
+++ b/include/sound/pcm.h
@@ -588,6 +588,8 @@ int snd_pcm_status64(struct snd_pcm_substream *substream,
 		     struct snd_pcm_status64 *status);
 int snd_pcm_start(struct snd_pcm_substream *substream);
 int snd_pcm_stop(struct snd_pcm_substream *substream, snd_pcm_state_t status);
+int snd_pcm_stop_single(struct snd_pcm_substream *substream,
+			snd_pcm_state_t state);
 int snd_pcm_drain_done(struct snd_pcm_substream *substream);
 int snd_pcm_stop_xrun(struct snd_pcm_substream *substream);
 #ifdef CONFIG_PM
diff --git a/sound/core/pcm_native.c b/sound/core/pcm_native.c
index 5d80b56..69ef4f4 100644
--- a/sound/core/pcm_native.c
+++ b/sound/core/pcm_native.c
@@ -1649,6 +1649,24 @@ int snd_pcm_stop(struct snd_pcm_substream *substream, snd_pcm_state_t state)
 }
 EXPORT_SYMBOL(snd_pcm_stop);
 
+/**
+ * snd_pcm_stop_single - try to stop only the given substream
+ * @substream: the PCM substream instance
+ * @state: PCM state after stopping the stream
+ *
+ * Unlike snd_pcm_stop(), this affects only the given substream without
+ * propagating to linked group peers or reacquiring the group lock.
+ * The caller must hold the substream lock.
+ *
+ * Return: Zero if successful, or a negative error code.
+ */
+int snd_pcm_stop_single(struct snd_pcm_substream *substream,
+			snd_pcm_state_t state)
+{
+	return snd_pcm_action_single(&snd_pcm_action_stop, substream, state);
+}
+EXPORT_SYMBOL(snd_pcm_stop_single);
+
 /**
  * snd_pcm_drain_done - stop the DMA only when the given stream is playback
  * @substream: the PCM substream
@@ -1660,8 +1678,7 @@ EXPORT_SYMBOL(snd_pcm_stop);
  */
 int snd_pcm_drain_done(struct snd_pcm_substream *substream)
 {
-	return snd_pcm_action_single(&snd_pcm_action_stop, substream,
-				     SNDRV_PCM_STATE_SETUP);
+	return snd_pcm_stop_single(substream, SNDRV_PCM_STATE_SETUP);
 }
 
 /**
-- 
2.43.0


