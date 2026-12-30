From: Lewis Lakerink <lewis@retsim.com>
Date: Wed, 30 Dec 2026 11:53:20 +1100
Subject: [PATCH] ASoC: mediatek: mt8196-nau8825: drop unused
 Ext_Speaker_Amp switch
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-upstream-mt8196-nau8825-ext-spk-amp-v1-1-e807617363b8@retsim.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNQQ7CIBBA0as0s3YSoLGlXsV0gXTU0YCEAdOk6
 d1FXb7N/xsIZSaBU7dBpjcLv2KDPnTg7y7eCHlpBqPMoE2vsCYpmVzAUKyeBoyuWmuOSGtBSU9
 0IaHtHSk7jhP5BVopZbry+ruc57+lXh7kyzcN+/4BEQe9NIcAAAA=
X-Change-ID: 20261230-upstream-mt8196-nau8825-ext-spk-amp-83ae08779ecd
To: Mark Brown <broonie@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: Darren Ye <darren.ye@mediatek.com>, 
 Cyril Chao <Cyril.Chao@mediatek.com>, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Lewis Lakerink <lewis@retsim.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798592031; l=2753;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=snJxED3P9N2FCu98dTSPY+pwniHEaDvIpNcq6gBlEcE=;
 b=pIbJr5/Lz0y6jN5wxW48oTR5/QFPvd987uoilhm9gC0bKluBUrWycr1OdGZGK1Vqg0uLc4rIt
 4027HDYRmyjDVGdR5pEovf3uYyO+T3Vf0gORBk5wHHDbd0dB6yAtQoC
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The card adds a DAPM pin switch for "Ext_Speaker_Amp", but nothing
creates a widget with that name, so writing to the switch fails with
-EINVAL. This shows up at boot when alsactl restores the saved mixer
state:

  mt8196-nau8825 mt8196-sound: ASoC: DAPM unknown pin Ext_Speaker_Amp

Drop the switch, since it can't do anything without the widget.

Fixes: de764b0d1838 ("ASoC: mediatek: mt8196: add machine driver with nau8825")
Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
I ran into this on a Lenovo Chromebook Plus 14 (google,navi-sku5,
MT8196) running v7.4 with the cabochon/linux rauru-7.3 patches. The
error was logged on each boot, and it went away once I dropped the
switch as part of a larger local change to this driver. There's no
MT8196 device tree in mainline yet, so I've only compile-tested this
exact patch on plain v7.4.

I used an AI coding assistant to find the unused switch, write the patch
and draft the commit message and these notes (see
Documentation/process/generated-content.rst). I've reviewed it myself.
---
 sound/soc/mediatek/mt8196/mt8196-nau8825.c | 8 --------
 1 file changed, 8 deletions(-)

diff --git a/sound/soc/mediatek/mt8196/mt8196-nau8825.c b/sound/soc/mediatek/mt8196/mt8196-nau8825.c
index dae62d684f..0b43c49b3b 100644
--- a/sound/soc/mediatek/mt8196/mt8196-nau8825.c
+++ b/sound/soc/mediatek/mt8196/mt8196-nau8825.c
@@ -102,8 +102,6 @@ static const struct snd_kcontrol_new mt8196_nau8825_controls[] = {
 	SOC_DAPM_PIN_SWITCH("Headset Mic"),
 };
 
-#define EXT_SPK_AMP_W_NAME "Ext_Speaker_Amp"
-
 static const struct snd_soc_dapm_widget mt8196_nau8825_card_widgets[] = {
 	/* SOF Uplink */
 	SND_SOC_DAPM_MIXER("SOF_DMA_UL0", SND_SOC_NOPM, 0, 0, NULL, 0),
@@ -130,10 +128,6 @@ static const struct snd_soc_dapm_route mt8196_nau8825_card_routes[] = {
 	{"SOF_DMA_UL2", NULL, "UL2_CH2"},
 };
 
-static const struct snd_kcontrol_new mt8196_nau8825_card_controls[] = {
-	SOC_DAPM_PIN_SWITCH(EXT_SPK_AMP_W_NAME),
-};
-
 /*
  * define mtk_spk_i2s_mck node in dts when need mclk,
  * BE i2s need assign snd_soc_ops = mt8196_nau8825_i2s_ops
@@ -805,8 +799,6 @@ static struct snd_soc_card mt8196_nau8825_soc_card = {
 	.num_dapm_widgets = ARRAY_SIZE(mt8196_nau8825_card_widgets),
 	.dapm_routes = mt8196_nau8825_card_routes,
 	.num_dapm_routes = ARRAY_SIZE(mt8196_nau8825_card_routes),
-	.controls = mt8196_nau8825_card_controls,
-	.num_controls = ARRAY_SIZE(mt8196_nau8825_card_controls),
 };
 
 static const struct mtk_soundcard_pdata mt8196_nau8825_card = {

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261230-upstream-mt8196-nau8825-ext-spk-amp-83ae08779ecd

Best regards,
--  
Lewis Lakerink <lewis@retsim.com>

