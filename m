From: Devon Openheim <devopenm@proton.me>
Date: Thu, 10 Dec 2026 08:54:58 +0100
Subject: [PATCH 1/2] ASoC: qcom: apq8016_sbc: only set default MCLK on
 internal codec
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-apq8016-sbc-ext-codec-v1-1-99401bdd1121@proton.me>
References: <20261210-apq8016-sbc-ext-codec-v1-0-99401bdd1121@proton.me>
In-Reply-To: <20261210-apq8016-sbc-ext-codec-v1-0-99401bdd1121@proton.me>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Stephan Gerhold <stephan@gerhold.net>, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796889298; l=1794;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=esUX/GLCTyB5jI0q2evzJe+e1wvrvNuuVopmhn3OWFk=;
 b=2GLeM3fEp5epkaGIBCFCskJ9QXatsTks5aq66oYqtCRzusLPiBWuv6wIxy7Is5+jDo3oMSXQj
 /ErWLLxG/95AV2WZV0XILlLbotLwX3qAeXKwh05PLQ7UKq512uE2iv0
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

apq8016_dai_init() currently calls snd_soc_component_set_sysclk()
with DEFAULT_MCLK_RATE (9.6 MHz) on every codec DAI in the card,
which only succeeds on the internal WCD digital codec and fails
with -EINVAL when an external codec implementing .set_sysclk
(such as cirrus,cs35l35) is attached. Scope the default 9.6 MHz
MCLK configuration to "qcom,msm8916-wcd-digital-codec".

Keeping snd_soc_component_set_jack() unconditional for all codec
DAIs in the loop preserves the existing jack setup behaviour for
both internal and external codecs.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 sound/soc/qcom/apq8016_sbc.c | 14 +++++++++-----
 1 file changed, 9 insertions(+), 5 deletions(-)

diff --git a/sound/soc/qcom/apq8016_sbc.c b/sound/soc/qcom/apq8016_sbc.c
index c12b699f9..74eeb77dc 100644
--- a/sound/soc/qcom/apq8016_sbc.c
+++ b/sound/soc/qcom/apq8016_sbc.c
@@ -130,11 +130,15 @@ static int apq8016_dai_init(struct snd_soc_pcm_runtime *rtd, int mi2s)
 
 		component = codec_dai->component;
 		/* Set default mclk for internal codec */
-		rval = snd_soc_component_set_sysclk(component, 0, 0, DEFAULT_MCLK_RATE,
-				       SND_SOC_CLOCK_IN);
-		if (rval != 0 && rval != -ENOTSUPP) {
-			dev_warn(card->dev, "Failed to set mclk: %d\n", rval);
-			return rval;
+		if (of_device_is_compatible(component->dev->of_node,
+					    "qcom,msm8916-wcd-digital-codec")) {
+			rval = snd_soc_component_set_sysclk(component, 0, 0,
+							    DEFAULT_MCLK_RATE,
+							    SND_SOC_CLOCK_IN);
+			if (rval != 0 && rval != -ENOTSUPP) {
+				dev_warn(card->dev, "Failed to set mclk: %d\n", rval);
+				return rval;
+			}
 		}
 		rval = snd_soc_component_set_jack(component, &pdata->jack, NULL);
 		if (rval != 0 && rval != -ENOTSUPP) {

-- 
2.56.1

