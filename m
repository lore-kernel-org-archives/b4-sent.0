From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 19:38:14 +0100
Subject: [PATCH 3/4] ASoC: qcom: sdm845: Extract sdm845_slim_port_setup()
 helper
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-wcd-mbhc-no-jack-v1-3-40a3cda068d0@ixit.cz>
References: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
In-Reply-To: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4297; i=david@ixit.cz;
 h=from:subject:message-id; bh=4qXaDjxfaKC96zVqMfgXNIMKrJ7C7VPvxH/UYP83muU=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHuYZ6xjWBGVtNTrudSF79AiDl6qf1hvssIMyD
 6i6rtLBPiiJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax7mGQAKCRBgAj/E00kg
 cmjZD/9Gq2qEE1cceJN9EwQNHFJZxYA14qoLnWicVsg74zGBO67quz52W2pMKir7PJcvmecIwIa
 /1Lb3CdweqTAwb6AtdbFcpSDvbaIS1G6tchUhVZ5YzFCXC1e1wo8oVC+iarzn6EnA1vRG63TEEh
 3ciJfB+AyuVEyg3ilod6z2awc905Npma9QJKdwwbSZ/QlPt4PGEDoaqmsx2XgmKLaKYaBtind1W
 vUEyMxVnXbDw5a1zrGDBQOp5MPXozcrx84jikV+UDWfBryVRvbUKMJWWsKeGvCLKf0+bLVmzJ+q
 OFkBNAUHurQR2jbdNcmVn9Tk4LkyIjKgksYzzfSgAifVDDDH0ij7nhY5XIEhoK0bxS/sFPKKBOc
 xnupIBujgXZfH1zzVsAvZfxPyJr8ASSbVZKA7izP2l7aXZPjasZCYpqxeX+5XKXUV2RsJ7eCb7m
 NT8xMHh6BqdvVqjQ4DRDbEAVwhujg/2M82yVh/nDW9dhBI8vqT5GAwWe+23mXofxGCu94arMFCH
 O4GTLwfWigGM0zzkMz2UeAebayBPsJSWPBEmFLr9vFLXzrIvkCdY4socZYz9kFlQcTjQKZaGpPH
 om6vQc1zy0/+yYm1QVfGSpCSrZC3r+fMsrtOdwzGvSnXWOCVzJaXCoqvPdtMm1IKaN+7jJ3OIBJ
 qU35MmHzO0NtIxQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Extract the one-time SLIMbus channel map and sysclk setup from
sdm845_dai_init() into a dedicated sdm845_slim_port_setup() helper in
preparation for detaching SLIMbus port configuration from headset jack
attachment.

No functional change, thou this is a prerequisite for a follow-up fix.

Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 sound/soc/qcom/sdm845.c | 61 +++++++++++++++++++++++++++++++------------------
 1 file changed, 39 insertions(+), 22 deletions(-)

diff --git a/sound/soc/qcom/sdm845.c b/sound/soc/qcom/sdm845.c
index d5f417566f68f..1da049a4a9486 100644
--- a/sound/soc/qcom/sdm845.c
+++ b/sound/soc/qcom/sdm845.c
@@ -262,36 +262,63 @@ static int sdm845_jack_init(struct snd_soc_card *card,
 	snd_jack_set_key(jack, SND_JACK_BTN_1, KEY_VOICECOMMAND);
 	snd_jack_set_key(jack, SND_JACK_BTN_2, KEY_VOLUMEUP);
 	snd_jack_set_key(jack, SND_JACK_BTN_3, KEY_VOLUMEDOWN);
 	pdata->jack_setup = true;
 
 	return 0;
 }
 
-static int sdm845_dai_init(struct snd_soc_pcm_runtime *rtd)
+static int sdm845_slim_port_setup(struct snd_soc_pcm_runtime *rtd,
+				  struct sdm845_snd_data *pdata)
 {
-	struct snd_soc_component *component;
-	struct snd_soc_card *card = rtd->card;
-	struct snd_soc_dai *codec_dai = snd_soc_rtd_to_codec(rtd, 0);
-	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
-	struct sdm845_snd_data *pdata = snd_soc_card_get_drvdata(card);
-	struct snd_soc_dai_link *link = rtd->dai_link;
-	struct snd_jack *jack;
 	/*
 	 * Codec SLIMBUS configuration
 	 * RX1, RX2, RX3, RX4, RX5, RX6, RX7, RX8, RX9, RX10, RX11, RX12, RX13
 	 * TX1, TX2, TX3, TX4, TX5, TX6, TX7, TX8, TX9, TX10, TX11, TX12, TX13
 	 * TX14, TX15, TX16
 	 */
 	unsigned int rx_ch[SLIM_MAX_RX_PORTS] = {144, 145, 146, 147, 148, 149,
 					150, 151, 152, 153, 154, 155, 156};
 	unsigned int tx_ch[SLIM_MAX_TX_PORTS] = {128, 129, 130, 131, 132, 133,
 					    134, 135, 136, 137, 138, 139,
 					    140, 141, 142, 143};
+	struct snd_soc_dai *codec_dai;
+	int rval, i;
+
+	/* setting up wcd multiple times for slim port is redundant */
+	if (pdata->slim_port_setup)
+		return 0;
+
+	for_each_rtd_codec_dais(rtd, i, codec_dai) {
+		rval = snd_soc_dai_set_channel_map(codec_dai,
+						   ARRAY_SIZE(tx_ch), tx_ch,
+						   ARRAY_SIZE(rx_ch), rx_ch);
+		if (rval != 0 && rval != -ENOTSUPP)
+			return rval;
+
+		snd_soc_dai_set_sysclk(codec_dai, 0,
+				       WCD934X_DEFAULT_MCLK_RATE,
+				       SNDRV_PCM_STREAM_PLAYBACK);
+	}
+
+	pdata->slim_port_setup = true;
+
+	return 0;
+}
+
+static int sdm845_dai_init(struct snd_soc_pcm_runtime *rtd)
+{
+	struct snd_soc_component *component;
+	struct snd_soc_card *card = rtd->card;
+	struct snd_soc_dai *codec_dai = snd_soc_rtd_to_codec(rtd, 0);
+	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
+	struct sdm845_snd_data *pdata = snd_soc_card_get_drvdata(card);
+	struct snd_soc_dai_link *link = rtd->dai_link;
+	struct snd_jack *jack;
 	int rval, i;
 
 	rval = sdm845_jack_init(card, pdata);
 	if (rval)
 		return rval;
 
 	switch (cpu_dai->id) {
 	case PRIMARY_MI2S_RX:
@@ -307,39 +334,29 @@ static int sdm845_dai_init(struct snd_soc_pcm_runtime *rtd)
 			return rval;
 		}
 		break;
 	case SLIMBUS_0_RX...SLIMBUS_6_TX:
 		/* setting up wcd multiple times for slim port is redundant */
 		if (pdata->slim_port_setup || !link->no_pcm)
 			return 0;
 
-		for_each_rtd_codec_dais(rtd, i, codec_dai) {
-			rval = snd_soc_dai_set_channel_map(codec_dai,
-							  ARRAY_SIZE(tx_ch),
-							  tx_ch,
-							  ARRAY_SIZE(rx_ch),
-							  rx_ch);
-			if (rval != 0 && rval != -ENOTSUPP)
-				return rval;
-
-			snd_soc_dai_set_sysclk(codec_dai, 0,
-					       WCD934X_DEFAULT_MCLK_RATE,
-					       SNDRV_PCM_STREAM_PLAYBACK);
+		rval = sdm845_slim_port_setup(rtd, pdata);
+		if (rval)
+			return rval;
 
+		for_each_rtd_codec_dais(rtd, i, codec_dai) {
 			rval = snd_soc_component_set_jack(codec_dai->component,
 							  &pdata->jack, NULL);
 			if (rval != 0 && rval != -ENOTSUPP) {
 				dev_warn(card->dev, "Failed to set jack: %d\n", rval);
 				return rval;
 			}
 		}
 
-		pdata->slim_port_setup = true;
-
 		break;
 	default:
 		break;
 	}
 
 	return 0;
 }
 

-- 
2.55.0

