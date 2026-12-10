From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 10 Dec 2026 13:32:13 -0300
Subject: [PATCH v2 6/7] ASoC: qcom: sm8250: Set the SLIMbus channel map of
 a CS47L35
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-madera-slimbus-v2-6-dab7c9fbcab1@gmail.com>
References: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
In-Reply-To: <20261210-madera-slimbus-v2-0-dab7c9fbcab1@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 Lee Jones <lee@kernel.org>, David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=3219;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=3b+vu83bqTFKP88g4FrCnhwU7QnSO0JGGH5lL6x+KaU=;
 b=M7sRPuxJXlY31DHwvq2PC9uz5qx3fkvQ59zUcUa2c51+b1z5sbS7L6Md2Cw2OuuQWCU9bC8wr
 vKP8/duf6tNBAPlBmB5rZC/fTvaXb9oTqxb1dvEC3BgVY15q9PtOinN
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CS47L35's two SLIMbus DAIs carry no channel numbers of their own.
Give them the numbers the DSP's SLIMbus ports are then given, the vendor
kernel's: receive 144 and 145 and transmit 128 to 131 for the first DAI,
receive 146 and 147 and transmit 132 and 133 for the second.

The codec's driver built without SLIMbus takes no channel map, which is
not an error for the card.

A link with the codec gets no headset jack from the card: the codec's
driver does not take one.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
v2: -ENOTSUPP from the codec's set_channel_map is ignored, so the card
registers with SLIMbus off. The message spells out the channel numbers
and says the link gets no headset jack.
---
 sound/soc/qcom/sm8250.c | 50 +++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 50 insertions(+)

diff --git a/sound/soc/qcom/sm8250.c b/sound/soc/qcom/sm8250.c
index 796dc2e9e63d..5dc7d180ef21 100644
--- a/sound/soc/qcom/sm8250.c
+++ b/sound/soc/qcom/sm8250.c
@@ -4,6 +4,7 @@
 #include <dt-bindings/sound/qcom,q6afe.h>
 #include <linux/module.h>
 #include <linux/platform_device.h>
+#include <linux/string.h>
 #include <sound/soc.h>
 #include <sound/soc-dapm.h>
 #include <sound/pcm.h>
@@ -29,10 +30,59 @@ struct sm8250_snd_data {
 	bool jack_setup;
 };
 
+/* The SLIMbus channels of the CS47L35's two SLIMbus DAIs */
+static const unsigned int sm8250_madera_slim1_rx[] = { 144, 145 };
+static const unsigned int sm8250_madera_slim1_tx[] = { 128, 129, 130, 131 };
+static const unsigned int sm8250_madera_slim2_rx[] = { 146, 147 };
+static const unsigned int sm8250_madera_slim2_tx[] = { 132, 133 };
+
+static int sm8250_madera_set_channel_map(struct snd_soc_dai *codec_dai)
+{
+	int ret;
+
+	if (!strcmp(codec_dai->name, "cs47l35-slim2"))
+		ret = snd_soc_dai_set_channel_map(codec_dai,
+						  ARRAY_SIZE(sm8250_madera_slim2_tx),
+						  sm8250_madera_slim2_tx,
+						  ARRAY_SIZE(sm8250_madera_slim2_rx),
+						  sm8250_madera_slim2_rx);
+	else
+		ret = snd_soc_dai_set_channel_map(codec_dai,
+						  ARRAY_SIZE(sm8250_madera_slim1_tx),
+						  sm8250_madera_slim1_tx,
+						  ARRAY_SIZE(sm8250_madera_slim1_rx),
+						  sm8250_madera_slim1_rx);
+
+	/* The codec's driver built without SLIMbus has no channel map */
+	return ret == -ENOTSUPP ? 0 : ret;
+}
+
+static struct snd_soc_dai *sm8250_madera_dai(struct snd_soc_pcm_runtime *rtd)
+{
+	struct snd_soc_dai *codec_dai;
+	int i;
+
+	for_each_rtd_codec_dais(rtd, i, codec_dai)
+		if (str_has_prefix(codec_dai->name, "cs47l35-slim"))
+			return codec_dai;
+
+	return NULL;
+}
+
+static int sm8250_madera_init(struct snd_soc_pcm_runtime *rtd,
+			      struct snd_soc_dai *codec_dai)
+{
+	return sm8250_madera_set_channel_map(codec_dai);
+}
+
 static int sm8250_snd_init(struct snd_soc_pcm_runtime *rtd)
 {
 	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(rtd->card);
 	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
+	struct snd_soc_dai *madera_dai = sm8250_madera_dai(rtd);
+
+	if (madera_dai)
+		return sm8250_madera_init(rtd, madera_dai);
 
 	switch (cpu_dai->id) {
 	case DISPLAY_PORT_RX:

-- 
2.56.1

