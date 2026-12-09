From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:36:35 +0000
Subject: [PATCH v4 5/5] ASoC: Intel: bytcr_wm5102: Disable jack detection
 on exit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-arizona-jack-remove-v4-5-a4873503303d@gmail.com>
References: <20261209-arizona-jack-remove-v4-0-a4873503303d@gmail.com>
In-Reply-To: <20261209-arizona-jack-remove-v4-0-a4873503303d@gmail.com>
To: broonie@kernel.org, hansg@kernel.org, lgirdwood@gmail.com
Cc: linux-kernel@vger.kernel.org, perex@perex.cz, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 peter.ujfalusi@linux.intel.com, tiwai@suse.com, 
 kai.vehmanen@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 pierre-louis.bossart@linux.dev, ckeepax@opensource.cirrus.com, 
 cezary.rojewski@intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819791; l=2223;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Kxd4ERcIodXqaVBA08qgg/YAzmTkgp7aW3gc7n0Cmd8=;
 b=ZJySRjBg5dipzVX/EM4uadnBeZM9eJpyR1gP9/qG9vmL4lNhSaz4BMmOUnhLYEyvRblOOynTm
 +S4QEMAc51WBvEzvUj0PY19JnTk263FM98kqt4p5LzNBeqTE8ErXvri
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

byt_wm5102_init() enables jack detection on the codec with
snd_soc_component_set_jack(), but nothing disables it again. The ASoC
core used to call set_jack(NULL) when removing a component, until
commit 7db53c21b1c3 ("ASoC: core: Remove invalid
snd_soc_component_set_jack call"). Since then the machine driver has to
do it.

For the arizona codecs, jack detection keeps the jack, MICDET and HPDET
interrupts of the MFD requested and reports events to priv->jack. When
the card is unbound, the snd_jack behind priv->jack is freed with it,
and when the machine driver is unbound, priv->jack itself is freed too.
A later plug or unplug event can then report to freed memory.

Add an exit callback to the dai_link that clears the jack again, like
the init callback sets it.

Fixes: 7db53c21b1c3 ("ASoC: core: Remove invalid snd_soc_component_set_jack call")
Cc: stable@vger.kernel.org
Suggested-by: Hans de Goede <hansg@kernel.org>
Reviewed-by: Hans de Goede <johannes.goede@oss.qualcomm.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 sound/soc/intel/boards/bytcr_wm5102.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/sound/soc/intel/boards/bytcr_wm5102.c b/sound/soc/intel/boards/bytcr_wm5102.c
index 9bccaccd6a7b..8a93282d2ed7 100644
--- a/sound/soc/intel/boards/bytcr_wm5102.c
+++ b/sound/soc/intel/boards/bytcr_wm5102.c
@@ -375,6 +375,13 @@ static int byt_wm5102_init(struct snd_soc_pcm_runtime *runtime)
 	return 0;
 }
 
+static void byt_wm5102_exit(struct snd_soc_pcm_runtime *runtime)
+{
+	struct snd_soc_component *component = snd_soc_rtd_to_codec(runtime, 0)->component;
+
+	snd_soc_component_set_jack(component, NULL, NULL);
+}
+
 static int byt_wm5102_codec_fixup(struct snd_soc_pcm_runtime *rtd,
 				  struct snd_pcm_hw_params *params)
 {
@@ -490,6 +497,7 @@ static struct snd_soc_dai_link byt_wm5102_dais[] = {
 						| SND_SOC_DAIFMT_CBC_CFC,
 		.be_hw_params_fixup = byt_wm5102_codec_fixup,
 		.init = byt_wm5102_init,
+		.exit = byt_wm5102_exit,
 		SND_SOC_DAILINK_REG(ssp0_port, ssp0_codec, platform),
 	},
 };

-- 
2.34.1

