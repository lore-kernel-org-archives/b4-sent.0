From: Devon Openheim <devopenm@proton.me>
Date: Thu, 10 Dec 2026 08:54:59 +0100
Subject: [PATCH 2/2] ASoC: qcom: apq8016_sbc: configure codec DAI format
 and BCLK on QDSP6
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-apq8016-sbc-ext-codec-v1-2-99401bdd1121@proton.me>
References: <20261210-apq8016-sbc-ext-codec-v1-0-99401bdd1121@proton.me>
In-Reply-To: <20261210-apq8016-sbc-ext-codec-v1-0-99401bdd1121@proton.me>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Stephan Gerhold <stephan@gerhold.net>, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796889298; l=1728;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=3xHvfWKzByEwF28Nd75oHhiaBT0A3Ky5M/k8n2r3jz0=;
 b=anwjT7u2XYHUJPI7qGK78+jtM6dggwR4Fp1hXaswJ7SMh2A7iNnTLqDc6aIvqftTzDqPRzeXc
 gz0ib9I6nOEDGNpJrrp0R0ayry15TV4pmpkiCjYPsR9uONbMv8B3l12
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

msm8916_qdsp6_dai_init() configures the QDSP6 MI2S CPU DAI as
SND_SOC_DAIFMT_BP_FP and drives LPAIF_BIT_CLK at MI2S_BCLK_RATE
(1.536 MHz), but never configures the corresponding codec DAIs.
Set SND_SOC_DAIFMT_CBC_CFC | SND_SOC_DAIFMT_NB_NF | SND_SOC_DAIFMT_I2S and
MI2S_BCLK_RATE on each codec DAI, ignoring -ENOTSUPP for codecs
that do not implement these callbacks.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 sound/soc/qcom/apq8016_sbc.c | 21 +++++++++++++++++++++
 1 file changed, 21 insertions(+)

diff --git a/sound/soc/qcom/apq8016_sbc.c b/sound/soc/qcom/apq8016_sbc.c
index 74eeb77dc..611493214 100644
--- a/sound/soc/qcom/apq8016_sbc.c
+++ b/sound/soc/qcom/apq8016_sbc.c
@@ -189,8 +189,29 @@ static int qdsp6_dai_get_lpass_id(struct snd_soc_dai *cpu_dai)
 static int msm8916_qdsp6_dai_init(struct snd_soc_pcm_runtime *rtd)
 {
 	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
+	struct snd_soc_dai *codec_dai;
+	struct snd_soc_card *card = rtd->card;
+	int i, rval;
 
 	snd_soc_dai_set_fmt(cpu_dai, SND_SOC_DAIFMT_BP_FP);
+
+	for_each_rtd_codec_dais(rtd, i, codec_dai) {
+		rval = snd_soc_dai_set_fmt(codec_dai,
+					   SND_SOC_DAIFMT_CBC_CFC |
+					   SND_SOC_DAIFMT_NB_NF | SND_SOC_DAIFMT_I2S);
+		if (rval != 0 && rval != -ENOTSUPP) {
+			dev_warn(card->dev, "Failed to set codec dai fmt: %d\n", rval);
+			return rval;
+		}
+
+		rval = snd_soc_dai_set_sysclk(codec_dai, 0, MI2S_BCLK_RATE,
+					      SND_SOC_CLOCK_IN);
+		if (rval != 0 && rval != -ENOTSUPP) {
+			dev_warn(card->dev, "Failed to set codec dai sysclk: %d\n", rval);
+			return rval;
+		}
+	}
+
 	return apq8016_dai_init(rtd, qdsp6_dai_get_lpass_id(cpu_dai));
 }
 

-- 
2.56.1

