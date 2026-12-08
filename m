From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 08 Dec 2026 22:02:39 +0100
Subject: [PATCH] ASoC: hdmi-codec: restart a running stream when the sink
 is plugged again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-upstream-hdmi-codec-replug-v1-1-a3d92316e4c1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrDvUBCraq5QuJnHUlBplJhZBv
 HuTdvk/Ht8ByhJY4V4dIPwJGpaYw1wq8BPFkTH0ucHWtjG2bnFbNQnTjFM/B/RLzx6F1/c2Ymc
 sdWRuTTt4yMAqPIT9hz+e/9bNvdinIpaHI2V0QtFPZYq8p+tMmljgPL81mZOJnAAAAA==
X-Change-ID: 20261208-upstream-hdmi-codec-replug-912a9a1568fc
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Srinivas Kandagatla <srini@kernel.org>, 
 linux-arm-msm@vger.kernel.org, Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796763778; l=5224;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=LH74HCA5wN0TWMV2QawhdFe+OBt1M6J7/ezt5TW/Beg=;
 b=jIW4baeUhmavTwuQ34s44851sZBX+kKOl4Q0oTXhNj/eHE5ndiYhx+xYOtBHxQY3J1uukXTLe
 zwQHOAux3cDA5WmLSI9jduedoaYXGiCVI25B0gc+3GATi2WyU0voCMA
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A playback stream can keep running while the sink behind the codec is
gone: the display was disabled and enabled again for a mode change
while a sound server kept the PCM running, or the system suspended in
the middle of playback, so that userspace could not react to the jack
event before the link went down. On Qualcomm SoCs, where the DSP feeds
the DisplayPort controller, such a stream does not recover by itself
once the link is back: the PCM stays in the running state but the
hardware pointer no longer moves, and the player hangs until it closes
and reopens the device.

Remember the open playback substream and report an xrun on it when the
sink is plugged again, so that userspace prepares and starts it again
for the sink that is now there. On a DPCM card the codec sits on a back
end, whose substream userspace does not see, so report the xrun on its
front ends. Take the DPCM lock before the codec's own lock, as the
stream close path does.

Tested on the Xiaomi 13 Ultra (SM8550, DisplayPort over USB-C through
the q6apm DSP) with next-20261207 and out-of-tree board support, with
a tone playing on the monitor through PipeWire: without this change the
stream stays frozen after a 15 s suspend and after a monitor mode
change; with it, playback continues after both.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
Found while fixing DisplayPort audio on an SM8550 phone. This patch
covers streams that keep running while the sink is gone (suspend, a
sound server that keeps the PCM running across a mode change). On msm
DP, DPMS off/on additionally needs a DP driver change, sent separately
to the msm list as "drm/msm/dp: stop audio before the link goes idle".
Test matrix on next-20261207, tone on the monitor through
PipeWire, without / with this patch (and with the msm DP change as well):

                            none      this     +msm DP
  15 s suspend              frozen    ok       ok
  monitor mode change       frozen    ok       ok
  DPMS off/on               -         fails    ok
  mode change, login screen frozen    -        ok

(the DPMS case without any change was not measured on its own)

The xrun goes to the DPCM front ends; for a codec on a plain link it
goes to the codec's own substream. I could only test the DPCM case.
---
 sound/soc/codecs/hdmi-codec.c | 38 ++++++++++++++++++++++++++++++++++++++
 1 file changed, 38 insertions(+)

diff --git a/sound/soc/codecs/hdmi-codec.c b/sound/soc/codecs/hdmi-codec.c
index d3bbca231729..62938d889992 100644
--- a/sound/soc/codecs/hdmi-codec.c
+++ b/sound/soc/codecs/hdmi-codec.c
@@ -12,6 +12,7 @@
 #include <sound/pcm.h>
 #include <sound/pcm_params.h>
 #include <sound/soc.h>
+#include <sound/soc-dpcm.h>
 #include <sound/tlv.h>
 #include <sound/pcm_drm_eld.h>
 #include <sound/hdmi-codec.h>
@@ -287,6 +288,7 @@ struct hdmi_codec_priv {
 	unsigned int chmap_idx;
 	struct mutex lock;
 	bool busy;
+	struct snd_pcm_substream *playback;
 	struct snd_soc_jack *jack;
 	unsigned int jack_status;
 	u8 iec_status[AES_IEC958_STATUS_SIZE];
@@ -492,6 +494,8 @@ static int hdmi_codec_startup(struct snd_pcm_substream *substream,
 	}
 
 	hcp->busy = true;
+	if (tx)
+		hcp->playback = substream;
 
 	return ret;
 }
@@ -511,6 +515,7 @@ static void hdmi_codec_shutdown(struct snd_pcm_substream *substream,
 	hcp->hcd.ops->audio_shutdown(dai->dev->parent, hcp->hcd.data);
 
 	guard(mutex)(&hcp->lock);
+	hcp->playback = NULL;
 	hcp->busy = false;
 }
 
@@ -956,6 +961,38 @@ static void hdmi_codec_jack_report(struct hdmi_codec_priv *hcp,
 	}
 }
 
+/* restart a stream that kept running while the sink was gone */
+static void hdmi_codec_restart_playback(struct hdmi_codec_priv *hcp)
+{
+	struct snd_soc_pcm_runtime *rtd;
+	struct snd_pcm_substream *fe;
+	struct snd_soc_card *card;
+	struct snd_soc_dpcm *dpcm;
+
+	scoped_guard(mutex, &hcp->lock) {
+		if (!hcp->playback)
+			return;
+		card = snd_soc_substream_to_rtd(hcp->playback)->card;
+	}
+
+	/* same lock order as a stream closing: DPCM first, then ours */
+	snd_soc_dpcm_mutex_lock(card);
+	scoped_guard(mutex, &hcp->lock) {
+		if (!hcp->playback)
+			break;
+		rtd = snd_soc_substream_to_rtd(hcp->playback);
+		if (!rtd->dai_link->no_pcm) {
+			snd_pcm_stop_xrun(hcp->playback);
+			break;
+		}
+		for_each_dpcm_fe(rtd, SNDRV_PCM_STREAM_PLAYBACK, dpcm) {
+			fe = snd_soc_dpcm_get_substream(dpcm->fe, SNDRV_PCM_STREAM_PLAYBACK);
+			snd_pcm_stop_xrun(fe);
+		}
+	}
+	snd_soc_dpcm_mutex_unlock(card);
+}
+
 static void plugged_cb(struct device *dev, bool plugged)
 {
 	struct hdmi_codec_priv *hcp = dev_get_drvdata(dev);
@@ -974,6 +1011,7 @@ static void plugged_cb(struct device *dev, bool plugged)
 				snd_show_eld(dev, &hcp->eld_parsed);
 		}
 		hdmi_codec_jack_report(hcp, SND_JACK_AVOUT);
+		hdmi_codec_restart_playback(hcp);
 	} else {
 		scoped_guard(mutex, &hcp->lock) {
 			memset(hcp->eld, 0, sizeof(hcp->eld));

---
base-commit: 065bc586f60ad077f3887e9d1ebf3b8b9600aecf
change-id: 20261208-upstream-hdmi-codec-replug-912a9a1568fc

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

