From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:39:04 +0000
Subject: [PATCH v2 5/5] ASoC: Intel: bytcr_rt5651: Disable jack detection
 on exit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-intel-jack-exit-v2-5-cb56a8ceec71@gmail.com>
References: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
In-Reply-To: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: liam.r.girdwood@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 hansg@kernel.org, linux-kernel@vger.kernel.org, cezary.rojewski@intel.com, 
 tiwai@suse.com, pierre-louis.bossart@linux.dev, 
 kai.vehmanen@linux.intel.com, linux-sound@vger.kernel.org, 
 oder_chiou@realtek.com, perex@perex.cz, peter.ujfalusi@linux.intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819940; l=2841;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Y0PAFUbLLlfHFVQqikmrLHPRB/vixgKi8G5i/fxSyIg=;
 b=T7kHsVf5tAkuaSorX1mHvhI30UQ7QiRTUmBywoFgCQm6tKJE1RAYyhyz9+FzENIgZ/PY7nugV
 +Y5yplPuknCAoh60cKxpiXXaULW69XpQajkYZRjmzudjZsAdc3RKMk7
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

byt_rt5651_init() enables jack detection on the codec with
snd_soc_component_set_jack() when a jack-detect source is configured or
an hp-detect GPIO is present. The driver clears the jack again on
suspend in the jack-detect source case, but the dai_link has no exit
callback. The ASoC core used to call set_jack(NULL) when removing a
component, until commit 7db53c21b1c3 ("ASoC: core: Remove invalid
snd_soc_component_set_jack call"). Since then the machine driver has to
do it.

Without it, the rt5651 keeps its jack interrupt and work running and
reports to priv->jack after the card is unbound, when the snd_jack
behind it has been freed, and after the machine driver is unbound, when
priv->jack and the hp-detect GPIO, which is devm-managed on the machine
device, have been freed.

Add an exit callback that clears the jack, under the same condition as
in byt_rt5651_init(), so the codec is only touched if jack detection
was set up. If the card goes away after a suspend, before the deferred
resume has re-enabled jack detection, this is a second set_jack(NULL),
which the previous patch makes harmless.

Fixes: 7db53c21b1c3 ("ASoC: core: Remove invalid snd_soc_component_set_jack call")
Cc: stable@vger.kernel.org
Acked-by: Cezary Rojewski <cezary.rojewski@intel.com>
Reviewed-by: Hans de Goede <johannes.goede@oss.qualcomm.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.
---
 sound/soc/intel/boards/bytcr_rt5651.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/sound/soc/intel/boards/bytcr_rt5651.c b/sound/soc/intel/boards/bytcr_rt5651.c
index a307053fcfac..91534febd332 100644
--- a/sound/soc/intel/boards/bytcr_rt5651.c
+++ b/sound/soc/intel/boards/bytcr_rt5651.c
@@ -709,6 +709,15 @@ static int byt_rt5651_init(struct snd_soc_pcm_runtime *runtime)
 	return 0;
 }
 
+static void byt_rt5651_exit(struct snd_soc_pcm_runtime *runtime)
+{
+	struct snd_soc_component *codec = snd_soc_rtd_to_codec(runtime, 0)->component;
+	struct byt_rt5651_private *priv = snd_soc_card_get_drvdata(runtime->card);
+
+	if (BYT_RT5651_JDSRC(byt_rt5651_quirk) || priv->hp_detect)
+		snd_soc_component_set_jack(codec, NULL, NULL);
+}
+
 static int byt_rt5651_codec_fixup(struct snd_soc_pcm_runtime *rtd,
 			    struct snd_pcm_hw_params *params)
 {
@@ -827,6 +836,7 @@ static struct snd_soc_dai_link byt_rt5651_dais[] = {
 						| SND_SOC_DAIFMT_CBC_CFC,
 		.be_hw_params_fixup = byt_rt5651_codec_fixup,
 		.init = byt_rt5651_init,
+		.exit = byt_rt5651_exit,
 		.ops = &byt_rt5651_be_ssp2_ops,
 		SND_SOC_DAILINK_REG(ssp2_port, ssp2_codec, platform),
 	},

-- 
2.34.1

