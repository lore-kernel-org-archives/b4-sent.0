From: Fabricio Akio <fabricioakio@gmail.com>
Date: Sun, 06 Dec 2026 17:29:30 -0300
Subject: [PATCH 7/7] ASoC: qcom: sm8250: Clock a CS47L35 on SLIMbus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-madera-slimbus-v1-7-0ac48aaacaff@gmail.com>
References: <20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com>
In-Reply-To: <20261206-madera-slimbus-v1-0-0ac48aaacaff@gmail.com>
To: Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, patches@opensource.cirrus.com, 
 David Rhodes <david.rhodes@cirrus.com>, 
 Srinivas Kandagatla <srini@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588965; l=6363;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=I69E5KKVkk6ZAw6EFs2WtSvOEJ8OMZ7CVy/hKU+RWCM=;
 b=TgcJNFuxFs4aFe8QBJU7dhY7uOK6WoEWN7NjkQmm3wIs8qmvcgsexqOGcIO/3NlcrXezAFYVo
 5F7LdYmLU0hAEvPL+hoAJqZBnNt0luEn94Kgs7w4cqgd69/ZSMZZZqk
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Run FLL1 of a CS47L35 whose audio is on SLIMbus from the 32 kHz clock
on MCLK2, and from the SLIMbus clock while the DSP's SLIMbus port of
one of the codec's links is powered, so that the codec's sample clock
follows the bus. SYSCLK is 98.304 MHz from FLL1. The FLL is stopped
when the card goes.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
 sound/soc/qcom/sm8250.c | 132 +++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 131 insertions(+), 1 deletion(-)

diff --git a/sound/soc/qcom/sm8250.c b/sound/soc/qcom/sm8250.c
index d01834766ab0..93d5676b9299 100644
--- a/sound/soc/qcom/sm8250.c
+++ b/sound/soc/qcom/sm8250.c
@@ -12,18 +12,26 @@
 #include <linux/soundwire/sdw.h>
 #include <sound/jack.h>
 #include <linux/input-event-codes.h>
+#include <linux/mfd/madera/core.h>
+#include <linux/mfd/madera/registers.h>
 #include "qdsp6/q6afe.h"
 #include "common.h"
 #include "usb_offload_utils.h"
 #include "sdw.h"
+#include "../codecs/madera.h"
 
 #define MI2S_BCLK_RATE		1536000
 #define SLIM_MAX_TX_PORTS	16
 #define SLIM_MAX_RX_PORTS	16
+#define MADERA_MCLK2_RATE	32768
+#define MADERA_SLIMCLK_RATE	1536000
+#define MADERA_SLIMCLK_GEAR	6
+#define MADERA_SYSCLK_RATE	98304000
 
 struct sm8250_snd_data {
 	bool stream_prepared[AFE_PORT_MAX];
 	struct snd_soc_card *card;
+	struct snd_soc_component *madera;
 	struct snd_soc_jack jack;
 	struct snd_soc_jack usb_offload_jack;
 	bool usb_offload_jack_setup;
@@ -31,6 +39,40 @@ struct sm8250_snd_data {
 	bool jack_setup;
 };
 
+/*
+ * The codec's FLL runs from the 32 kHz clock on MCLK2, and from the SLIMbus
+ * clock while the DSP's SLIMbus port of one of the codec's links is powered.
+ */
+static int sm8250_madera_mclk_event(struct snd_soc_dapm_widget *w,
+				    struct snd_kcontrol *kcontrol, int event)
+{
+	struct snd_soc_card *card = snd_soc_dapm_to_card(w->dapm);
+	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(card);
+
+	switch (event) {
+	case SND_SOC_DAPM_PRE_PMU:
+		return snd_soc_component_set_pll(data->madera,
+						 MADERA_FLL1_REFCLK,
+						 MADERA_FLL_SRC_SLIMCLK,
+						 MADERA_SLIMCLK_RATE,
+						 MADERA_SYSCLK_RATE);
+	case SND_SOC_DAPM_POST_PMD:
+		return snd_soc_component_set_pll(data->madera,
+						 MADERA_FLL1_REFCLK,
+						 MADERA_FLL_SRC_MCLK2,
+						 MADERA_MCLK2_RATE,
+						 MADERA_SYSCLK_RATE);
+	default:
+		return 0;
+	}
+}
+
+static const struct snd_soc_dapm_widget sm8250_madera_widgets[] = {
+	SND_SOC_DAPM_SUPPLY("CS47L35 MCLK", SND_SOC_NOPM, 0, 0,
+			    sm8250_madera_mclk_event,
+			    SND_SOC_DAPM_PRE_PMU | SND_SOC_DAPM_POST_PMD),
+};
+
 /* The SLIMbus channels of the CS47L35's two SLIMbus DAIs */
 static const unsigned int sm8250_madera_slim1_rx[] = { 144, 145 };
 static const unsigned int sm8250_madera_slim1_tx[] = { 128, 129, 130, 131 };
@@ -53,6 +95,72 @@ static int sm8250_madera_set_channel_map(struct snd_soc_dai *codec_dai)
 					   sm8250_madera_slim1_rx);
 }
 
+/*
+ * The codec's FLL takes the SLIMbus clock as its reference while the DSP's
+ * SLIMbus port of this link is powered.
+ */
+static int sm8250_madera_add_route(struct snd_soc_pcm_runtime *rtd)
+{
+	struct snd_soc_dapm_context *dapm = snd_soc_card_to_dapm(rtd->card);
+	struct snd_soc_dapm_route route = { .source = "CS47L35 MCLK" };
+	int id = snd_soc_rtd_to_cpu(rtd, 0)->id;
+	char sink[sizeof("SLIMBUS_0_RX")];
+
+	if (id < SLIMBUS_0_RX || id > SLIMBUS_6_TX)
+		return 0;
+
+	id -= SLIMBUS_0_RX;
+	snprintf(sink, sizeof(sink), "SLIMBUS_%d_%s", id / 2,
+		 id % 2 ? "TX" : "RX");
+	route.sink = sink;
+
+	return snd_soc_dapm_add_routes(dapm, &route, 1);
+}
+
+static void sm8250_madera_stop_clocks(struct sm8250_snd_data *data)
+{
+	if (!data->madera)
+		return;
+
+	snd_soc_component_set_sysclk(data->madera, MADERA_CLK_SYSCLK_1,
+				     MADERA_CLK_SRC_FLL1, 0, SND_SOC_CLOCK_IN);
+	snd_soc_component_set_pll(data->madera, MADERA_FLL1_REFCLK,
+				  MADERA_FLL_SRC_NONE, 0, 0);
+	data->madera = NULL;
+}
+
+static int sm8250_madera_start_clocks(struct snd_soc_card *card,
+				      struct snd_soc_component *component)
+{
+	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(card);
+	struct snd_soc_dapm_context *dapm = snd_soc_card_to_dapm(card);
+	int ret;
+
+	ret = snd_soc_component_write(component, MADERA_SLIMBUS_FRAMER_REF_GEAR,
+				      MADERA_SLIMCLK_GEAR);
+	if (ret)
+		return ret;
+
+	ret = snd_soc_component_set_pll(component, MADERA_FLL1_REFCLK,
+					MADERA_FLL_SRC_MCLK2,
+					MADERA_MCLK2_RATE, MADERA_SYSCLK_RATE);
+	if (ret)
+		return ret;
+
+	data->madera = component;
+
+	ret = snd_soc_component_set_sysclk(component, MADERA_CLK_SYSCLK_1,
+					   MADERA_CLK_SRC_FLL1,
+					   MADERA_SYSCLK_RATE, SND_SOC_CLOCK_IN);
+	if (!ret)
+		ret = snd_soc_dapm_new_controls(dapm, sm8250_madera_widgets,
+						ARRAY_SIZE(sm8250_madera_widgets));
+	if (ret)
+		sm8250_madera_stop_clocks(data);
+
+	return ret;
+}
+
 static struct snd_soc_dai *sm8250_madera_dai(struct snd_soc_pcm_runtime *rtd)
 {
 	struct snd_soc_dai *codec_dai;
@@ -68,7 +176,26 @@ static struct snd_soc_dai *sm8250_madera_dai(struct snd_soc_pcm_runtime *rtd)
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
+	if (!data->madera) {
+		ret = sm8250_madera_start_clocks(rtd->card,
+						 codec_dai->component);
+		if (ret)
+			return ret;
+	}
+
+	ret = sm8250_madera_add_route(rtd);
+	if (ret)
+		sm8250_madera_stop_clocks(data);
+
+	return ret;
 }
 
 static int sm8250_snd_init(struct snd_soc_pcm_runtime *rtd)
@@ -106,6 +233,9 @@ static void sm8250_snd_exit(struct snd_soc_pcm_runtime *rtd)
 	struct sm8250_snd_data *data = snd_soc_card_get_drvdata(rtd->card);
 	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
 
+	if (sm8250_madera_dai(rtd))
+		sm8250_madera_stop_clocks(data);
+
 	if (cpu_dai->id == USB_RX)
 		qcom_snd_usb_offload_jack_remove(rtd,
 						 &data->usb_offload_jack_setup);

-- 
2.56.1

