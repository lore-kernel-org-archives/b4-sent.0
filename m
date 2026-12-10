From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 10 Dec 2026 13:32:14 -0300
Subject: [PATCH v2 7/7] ASoC: qcom: sm8250: Clock a CS47L35 on SLIMbus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-madera-slimbus-v2-7-dab7c9fbcab1@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=5439;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=gnNd3TNw05folewsjGWzBv4NKjX+r/NA23IYSCGutSM=;
 b=sa/CcNjaIyfZdXB5GqfjJOmX5z9iYIqMLM2L9AVPCvIeG9tiC7j9JjbsdTnk+3frqGNcKh3lD
 INXSxMnvgGEDJeCEwt7UUMSNgjQllGx/5jDVIWL/ysc2vVNZjeV84Ny
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Run SYSCLK of a CS47L35 whose audio is on SLIMbus at 98.304 MHz from
FLL1, as the vendor kernel does. Start FLL1 from the 32.768 kHz clock on
MCLK2 when the codec's bias level leaves standby and stop it when it
returns, as bells does for an Arizona codec, so that the codec runtime
suspends while idle. The codec's driver gives the FLL the SLIMbus clock
while a stream is enabled.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
v2: FLL1 is started and stopped with the codec's bias level, where v1
started it at the card's setup and left it running, so the codec could
not runtime suspend. The reference's switch to the SLIMbus clock and the
framer gear moved to patch 4. The link's exit stops the clocks.
---
 sound/soc/qcom/sm8250.c | 90 ++++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 89 insertions(+), 1 deletion(-)

diff --git a/sound/soc/qcom/sm8250.c b/sound/soc/qcom/sm8250.c
index 5dc7d180ef21..c1634668d3f4 100644
--- a/sound/soc/qcom/sm8250.c
+++ b/sound/soc/qcom/sm8250.c
@@ -12,17 +12,22 @@
 #include <linux/soundwire/sdw.h>
 #include <sound/jack.h>
 #include <linux/input-event-codes.h>
+#include <linux/mfd/madera/core.h>
 #include "qdsp6/q6afe.h"
 #include "common.h"
 #include "usb_offload_utils.h"
 #include "sdw.h"
+#include "../codecs/madera.h"
 
 #define SLIM_MAX_TX_PORTS	16
 #define SLIM_MAX_RX_PORTS	16
+#define MADERA_MCLK2_RATE	32768
+#define MADERA_SYSCLK_RATE	98304000
 
 struct sm8250_snd_data {
 	bool stream_prepared[AFE_PORT_MAX];
 	struct snd_soc_card *card;
+	struct snd_soc_component *madera;
 	struct snd_soc_jack jack;
 	struct snd_soc_jack usb_offload_jack;
 	bool usb_offload_jack_setup;
@@ -57,6 +62,64 @@ static int sm8250_madera_set_channel_map(struct snd_soc_dai *codec_dai)
 	return ret == -ENOTSUPP ? 0 : ret;
 }
 
+/*
+ * The codec's FLL runs from the 32 kHz clock on MCLK2 while the codec is in
+ * use. The codec's driver gives it the SLIMbus clock while a stream runs.
+ */
+static int sm8250_madera_set_bias_level(struct snd_soc_card *card,
+					struct snd_soc_dapm_context *dapm,
+					enum snd_soc_bias_level level)
+{
+	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(card);
+
+	if (!data->madera || snd_soc_dapm_to_dev(dapm) != data->madera->dev)
+		return 0;
+
+	if (level != SND_SOC_BIAS_PREPARE ||
+	    snd_soc_dapm_get_bias_level(dapm) != SND_SOC_BIAS_STANDBY)
+		return 0;
+
+	return snd_soc_component_set_pll(data->madera, MADERA_FLL1_REFCLK,
+					 MADERA_FLL_SRC_MCLK2,
+					 MADERA_MCLK2_RATE, MADERA_SYSCLK_RATE);
+}
+
+static int sm8250_madera_set_bias_level_post(struct snd_soc_card *card,
+					     struct snd_soc_dapm_context *dapm,
+					     enum snd_soc_bias_level level)
+{
+	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(card);
+
+	if (!data->madera || snd_soc_dapm_to_dev(dapm) != data->madera->dev)
+		return 0;
+
+	if (level != SND_SOC_BIAS_STANDBY)
+		return 0;
+
+	return snd_soc_component_set_pll(data->madera, MADERA_FLL1_REFCLK,
+					 MADERA_FLL_SRC_MCLK2,
+					 MADERA_MCLK2_RATE, 0);
+}
+
+static void sm8250_madera_stop_clocks(struct snd_soc_card *card)
+{
+	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(card);
+
+	/* The bias level callbacks read data->madera under this lock */
+	snd_soc_dapm_mutex_lock(card);
+
+	if (data->madera) {
+		snd_soc_component_set_sysclk(data->madera, MADERA_CLK_SYSCLK_1,
+					     MADERA_CLK_SRC_FLL1, 0,
+					     SND_SOC_CLOCK_IN);
+		snd_soc_component_set_pll(data->madera, MADERA_FLL1_REFCLK,
+					  MADERA_FLL_SRC_NONE, 0, 0);
+		data->madera = NULL;
+	}
+
+	snd_soc_dapm_mutex_unlock(card);
+}
+
 static struct snd_soc_dai *sm8250_madera_dai(struct snd_soc_pcm_runtime *rtd)
 {
 	struct snd_soc_dai *codec_dai;
@@ -72,7 +135,27 @@ static struct snd_soc_dai *sm8250_madera_dai(struct snd_soc_pcm_runtime *rtd)
 static int sm8250_madera_init(struct snd_soc_pcm_runtime *rtd,
 			      struct snd_soc_dai *codec_dai)
 {
-	return sm8250_madera_set_channel_map(codec_dai);
+	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(rtd->card);
+	int ret;
+
+	ret = sm8250_madera_set_channel_map(codec_dai);
+	if (ret)
+		return ret;
+
+	/* Once for the codec, whichever of its links comes first */
+	if (data->madera)
+		return 0;
+
+	ret = snd_soc_component_set_sysclk(codec_dai->component,
+					   MADERA_CLK_SYSCLK_1,
+					   MADERA_CLK_SRC_FLL1,
+					   MADERA_SYSCLK_RATE, SND_SOC_CLOCK_IN);
+	if (ret)
+		return ret;
+
+	data->madera = codec_dai->component;
+
+	return 0;
 }
 
 static int sm8250_snd_init(struct snd_soc_pcm_runtime *rtd)
@@ -110,6 +193,9 @@ static void sm8250_snd_exit(struct snd_soc_pcm_runtime *rtd)
 	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(rtd->card);
 	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
 
+	if (sm8250_madera_dai(rtd))
+		sm8250_madera_stop_clocks(rtd->card);
+
 	if (cpu_dai->id == USB_RX)
 		qcom_snd_usb_offload_jack_remove(rtd,
 						 &data->usb_offload_jack_setup);
@@ -317,6 +403,8 @@ static int sm8250_platform_probe(struct platform_device *pdev)
 
 	card->driver_name = of_device_get_match_data(dev);
 	sm8250_add_be_ops(card);
+	card->set_bias_level = sm8250_madera_set_bias_level;
+	card->set_bias_level_post = sm8250_madera_set_bias_level_post;
 	return devm_snd_soc_register_card(dev, card);
 }
 

-- 
2.56.1

