From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:39:00 +0000
Subject: [PATCH v2 1/5] ASoC: Intel: bytcht_cx2072x: Disable jack detection
 on exit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-intel-jack-exit-v2-1-cb56a8ceec71@gmail.com>
References: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
In-Reply-To: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: liam.r.girdwood@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 hansg@kernel.org, linux-kernel@vger.kernel.org, cezary.rojewski@intel.com, 
 tiwai@suse.com, pierre-louis.bossart@linux.dev, 
 kai.vehmanen@linux.intel.com, linux-sound@vger.kernel.org, 
 oder_chiou@realtek.com, perex@perex.cz, peter.ujfalusi@linux.intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819940; l=2298;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=1P6YcZ8MIvJxA+Rbu6GkzyOw/Dzku/Iw0vvw0x31CH0=;
 b=PsVaVoV/o4HDeOc007V3qx9l26FgE6buKBNLV/fijvTHRS4QHMIKLimUAx0ELbQ44fNgOX/Qr
 aTWhEOFUEcBDEdrMAKelmuJOodMh8Qa21kFknc9rlX/kFDNc43HM7Ra
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

byt_cht_cx2072x_init() enables jack detection on the codec with
snd_soc_component_set_jack(), but nothing disables it again. The ASoC
core used to call set_jack(NULL) when removing a component, until
commit 7db53c21b1c3 ("ASoC: core: Remove invalid
snd_soc_component_set_jack call"). Since then the machine driver has to
do it.

The snd_jack behind byt_cht_cx2072x_headset is freed when the card is
unbound, but the codec keeps raising jack interrupts, and the jack GPIO
that cx2072x_set_jack() added keeps reporting them to the jack.

Add an exit callback to the dai_link that clears the jack again, like
the init callback sets it.

Fixes: 7db53c21b1c3 ("ASoC: core: Remove invalid snd_soc_component_set_jack call")
Cc: stable@vger.kernel.org
Suggested-by: Hans de Goede <hansg@kernel.org>
Acked-by: Cezary Rojewski <cezary.rojewski@intel.com>
Reviewed-by: Hans de Goede <johannes.goede@oss.qualcomm.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.
---
 sound/soc/intel/boards/bytcht_cx2072x.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/sound/soc/intel/boards/bytcht_cx2072x.c b/sound/soc/intel/boards/bytcht_cx2072x.c
index 0a7e6d2e37cb..ca7442fa5cfe 100644
--- a/sound/soc/intel/boards/bytcht_cx2072x.c
+++ b/sound/soc/intel/boards/bytcht_cx2072x.c
@@ -103,6 +103,13 @@ static int byt_cht_cx2072x_init(struct snd_soc_pcm_runtime *rtd)
 	return 0;
 }
 
+static void byt_cht_cx2072x_exit(struct snd_soc_pcm_runtime *rtd)
+{
+	struct snd_soc_component *codec = snd_soc_rtd_to_codec(rtd, 0)->component;
+
+	snd_soc_component_set_jack(codec, NULL, NULL);
+}
+
 static int byt_cht_cx2072x_fixup(struct snd_soc_pcm_runtime *rtd,
 				 struct snd_pcm_hw_params *params)
 {
@@ -196,6 +203,7 @@ static struct snd_soc_dai_link byt_cht_cx2072x_dais[] = {
 		.dai_fmt = SND_SOC_DAIFMT_I2S | SND_SOC_DAIFMT_NB_NF
 					      | SND_SOC_DAIFMT_CBC_CFC,
 		.init = byt_cht_cx2072x_init,
+		.exit = byt_cht_cx2072x_exit,
 		.be_hw_params_fixup = byt_cht_cx2072x_fixup,
 		SND_SOC_DAILINK_REG(ssp2, cx2072x, platform),
 	},

-- 
2.34.1

