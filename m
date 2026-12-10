From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 10 Dec 2026 13:32:12 -0300
Subject: [PATCH v2 5/7] ASoC: qcom: sm8250: Pass the codec's SLIMbus
 channel map to the CPU DAI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-madera-slimbus-v2-5-dab7c9fbcab1@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920329; l=3224;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=grbHf2LS6ErbWhIi6BYiy9RCD0kABJeaeG4+Ah5l3N4=;
 b=ZQJJgdzeoqf8Xyvf8wL+NNNEirX0QjDLzge/cNdlXKGMd67fNEx8yLpJeuh9KfZb7r2mPLy2k
 bx60Ovu+y1KBBeAIfSCumDW8GRRLsd956iQU1i9xNXTgzvrLHou57hZ
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A SLIMbus AFE port is started with the channel numbers its codec uses.
Read them from the codec DAI in hw_params and set them on the CPU DAI,
as the SDM845 machine driver does, limited to the stream's channels
since the port takes its channel count from the map. The port takes one
map, so a link on which a second codec DAI has one is refused.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
v2: rebased on "ASoC: qcom: sm8250: support 32-bit MI2S slots", which
added a hw_params callback: the code is a function it calls for a port
that is not MI2S. The message says why the map is limited to the
stream's channels. No other change.
---
 sound/soc/qcom/sm8250.c | 52 ++++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 51 insertions(+), 1 deletion(-)

diff --git a/sound/soc/qcom/sm8250.c b/sound/soc/qcom/sm8250.c
index 89e5259388b9..796dc2e9e63d 100644
--- a/sound/soc/qcom/sm8250.c
+++ b/sound/soc/qcom/sm8250.c
@@ -16,6 +16,9 @@
 #include "usb_offload_utils.h"
 #include "sdw.h"
 
+#define SLIM_MAX_TX_PORTS	16
+#define SLIM_MAX_RX_PORTS	16
+
 struct sm8250_snd_data {
 	bool stream_prepared[AFE_PORT_MAX];
 	struct snd_soc_card *card;
@@ -131,6 +134,53 @@ static int sm8250_snd_startup(struct snd_pcm_substream *substream)
 	return qcom_snd_sdw_startup(substream);
 }
 
+static int sm8250_slim_hw_params(struct snd_pcm_substream *substream,
+				 struct snd_pcm_hw_params *params)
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
 static int sm8250_snd_hw_params(struct snd_pcm_substream *substream,
 				struct snd_pcm_hw_params *params)
 {
@@ -140,7 +190,7 @@ static int sm8250_snd_hw_params(struct snd_pcm_substream *substream,
 
 	clk_id = sm8250_mi2s_bclk_id(cpu_dai->id);
 	if (clk_id < 0)
-		return 0;
+		return sm8250_slim_hw_params(substream, params);
 
 	/* The DSP clocks out whole slots, so use the physical sample width */
 	bclk = snd_soc_calc_bclk(params_rate(params),

-- 
2.56.1

