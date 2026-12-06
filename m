From: Fabricio Akio <fabricioakio@gmail.com>
Date: Sun, 06 Dec 2026 17:29:28 -0300
Subject: [PATCH 5/7] ASoC: qcom: sm8250: Pass the codec's SLIMbus channel
 map to the CPU DAI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-madera-slimbus-v1-5-0ac48aaacaff@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796588965; l=2641;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=maqea6USssY0LpBy6xRl96iM9N+Gh8feV8F/j5eMX2M=;
 b=x25eQZrABqCMSWwQv2kDpzxGChC5KRoQxoUUiuOtLrO/9fqomkK3F+6J8l8ceVXfL/6PUnK21
 rMS04CUKQlDCaLcHdoU6Nboz5G0XLUatBZ9vizhE/1MtlmHomDhUUor
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A SLIMbus AFE port is started with the channel numbers its codec uses.
Read them from the codec DAI in hw_params and set them on the CPU DAI,
as the SDM845 machine driver does. The port takes one map, so a link
on which a second codec DAI has one is refused.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
 sound/soc/qcom/sm8250.c | 50 +++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 50 insertions(+)

diff --git a/sound/soc/qcom/sm8250.c b/sound/soc/qcom/sm8250.c
index ba0aaf4282ad..4941166914f0 100644
--- a/sound/soc/qcom/sm8250.c
+++ b/sound/soc/qcom/sm8250.c
@@ -17,6 +17,8 @@
 #include "sdw.h"
 
 #define MI2S_BCLK_RATE		1536000
+#define SLIM_MAX_TX_PORTS	16
+#define SLIM_MAX_RX_PORTS	16
 
 struct sm8250_snd_data {
 	bool stream_prepared[AFE_PORT_MAX];
@@ -171,8 +173,56 @@ static int sm8250_snd_hw_free(struct snd_pcm_substream *substream)
 	return qcom_snd_sdw_hw_free(substream, &data->stream_prepared[cpu_dai->id]);
 }
 
+static int sm8250_snd_hw_params(struct snd_pcm_substream *substream,
+				struct snd_pcm_hw_params *params)
+{
+	struct snd_soc_pcm_runtime *rtd = snd_soc_substream_to_rtd(substream);
+	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
+	u32 rx_ch[SLIM_MAX_RX_PORTS], tx_ch[SLIM_MAX_TX_PORTS];
+	u32 rx_ch_cnt = 0, tx_ch_cnt = 0;
+	struct snd_soc_dai *codec_dai;
+	bool mapped = false;
+	int ret, i;
+
+	if (cpu_dai->id < SLIMBUS_0_RX || cpu_dai->id > SLIMBUS_6_TX)
+		return 0;
+
+	for_each_rtd_codec_dais(rtd, i, codec_dai) {
+		ret = snd_soc_dai_get_channel_map(codec_dai, &tx_ch_cnt, tx_ch,
+						  &rx_ch_cnt, rx_ch);
+		if (ret == -ENOTSUPP)
+			continue;
+		if (ret)
+			return ret;
+
+		/* The AFE port takes one map */
+		if (mapped) {
+			dev_err(rtd->dev,
+				"More than one codec with a SLIMbus channel map\n");
+			return -EINVAL;
+		}
+		mapped = true;
+
+		/* The AFE port takes its channel count from the map */
+		rx_ch_cnt = min(rx_ch_cnt, params_channels(params));
+		tx_ch_cnt = min(tx_ch_cnt, params_channels(params));
+
+		if (substream->stream == SNDRV_PCM_STREAM_PLAYBACK)
+			ret = snd_soc_dai_set_channel_map(cpu_dai, 0, NULL,
+							  rx_ch_cnt, rx_ch);
+		else
+			ret = snd_soc_dai_set_channel_map(cpu_dai, tx_ch_cnt,
+							  tx_ch, 0, NULL);
+		if (ret && ret != -ENOTSUPP)
+			return ret;
+	}
+
+	return 0;
+}
+
 static const struct snd_soc_ops sm8250_be_ops = {
 	.startup = sm8250_snd_startup,
+	.hw_params = sm8250_snd_hw_params,
 	.shutdown = qcom_snd_sdw_shutdown,
 	.hw_free = sm8250_snd_hw_free,
 	.prepare = sm8250_snd_prepare,

-- 
2.56.1

