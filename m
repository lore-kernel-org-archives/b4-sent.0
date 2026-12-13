From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 19:38:13 +0100
Subject: [PATCH 2/4] ASoC: qcom: sdm845: Extract sdm845_jack_init() helper
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-wcd-mbhc-no-jack-v1-2-40a3cda068d0@ixit.cz>
References: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
In-Reply-To: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3638; i=david@ixit.cz;
 h=from:subject:message-id; bh=TkJdEh7OVuGYj2TO1Q0nb+ymoSpx/n6ZQja297xdfgk=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHuYZ7oNE5NhYmKvg8xlaoCT8PB26QmJRW9SFz
 FnGOvjopTyJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax7mGQAKCRBgAj/E00kg
 cpulD/0ZQLC1vh7LSWrzpiptP9vMTIcOlyJm2RlZ/LmGCtBhT3eOXmyxVO/ir1grVhAxKc4MdB9
 llrxNvK98BjePiyNAaAPLuLsEq9k3t4ffXomjAYgTsoQZiD1DIMrEyGZ5b99CqAIUYFVz6KZewy
 13u1ecODLZELAWRdduye7dljOL9LAachjgDha9cKrhZbWUGvHxW2pQR+Ex8egjSt1KAdO834U1M
 Vl0LrNa7hs5HCCM3nUkOvpIn95lQdGH2sFAPlnhM2pycVAcaltHX6xzuY/Q1VDoLESAKaVjSn5m
 Q4X0c6EBqtt5tLla2cPDIlpgyV45xwJ4m1S1wCFJEjRn27wfwNXi1CUQsX5e5x2CXbEQk+s2s5l
 oK4EKF3XrFZT+c2i8oYqIcf6kbUKKskXzRhGqKyuoa7A6E2wcUMk8aXjXLPAIl4q6WjY+EOfTkp
 XbFR6krL4FUpbILer+DM3jt3UJmEY4n7l2ercVOafmuEYrZU54y0VxXet4lwixA/V/dme8r13rA
 +2wm45tBVTycLJq9wdjlH+9yHzHLbYA+6GzI1pnsCFijVUjkAB1qrebvnLPrw10H8KhKKKVt0QU
 roaIXJG2pe3a3LagJVDhCC2pnazwfltMJ4Ddp+da2SW7PuW/0PQcMcblsbZVnFsvc/OWHoFGYON
 C4TeJEwC50PwQhg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Extract the one-time "Headset Jack" creation and key setup from
sdm845_dai_init() into a dedicated sdm845_jack_init() helper in
preparation for initializing the headset jack only on RX DAI links.

No functional change, thou this is a prerequisite for a follow-up fix.

Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 sound/soc/qcom/sdm845.c | 60 +++++++++++++++++++++++++++++--------------------
 1 file changed, 36 insertions(+), 24 deletions(-)

diff --git a/sound/soc/qcom/sdm845.c b/sound/soc/qcom/sdm845.c
index 0fa2fa6201e2b..d5f417566f68f 100644
--- a/sound/soc/qcom/sdm845.c
+++ b/sound/soc/qcom/sdm845.c
@@ -229,16 +229,49 @@ static int sdm845_snd_hw_params(struct snd_pcm_substream *substream,
 
 static void sdm845_jack_free(struct snd_jack *jack)
 {
 	struct snd_soc_component *component = jack->private_data;
 
 	snd_soc_component_set_jack(component, NULL, NULL);
 }
 
+static int sdm845_jack_init(struct snd_soc_card *card,
+			    struct sdm845_snd_data *pdata)
+{
+	struct snd_jack *jack;
+	int rval;
+
+	if (pdata->jack_setup)
+		return 0;
+
+	rval = snd_soc_card_jack_new_pins(card, "Headset Jack",
+					  SND_JACK_HEADSET |
+					  SND_JACK_HEADPHONE |
+					  SND_JACK_BTN_0 | SND_JACK_BTN_1 |
+					  SND_JACK_BTN_2 | SND_JACK_BTN_3,
+					  &pdata->jack,
+					  sdm845_jack_pins,
+					  ARRAY_SIZE(sdm845_jack_pins));
+	if (rval < 0) {
+		dev_err(card->dev, "Unable to add Headphone Jack\n");
+		return rval;
+	}
+
+	jack = pdata->jack.jack;
+
+	snd_jack_set_key(jack, SND_JACK_BTN_0, KEY_PLAYPAUSE);
+	snd_jack_set_key(jack, SND_JACK_BTN_1, KEY_VOICECOMMAND);
+	snd_jack_set_key(jack, SND_JACK_BTN_2, KEY_VOLUMEUP);
+	snd_jack_set_key(jack, SND_JACK_BTN_3, KEY_VOLUMEDOWN);
+	pdata->jack_setup = true;
+
+	return 0;
+}
+
 static int sdm845_dai_init(struct snd_soc_pcm_runtime *rtd)
 {
 	struct snd_soc_component *component;
 	struct snd_soc_card *card = rtd->card;
 	struct snd_soc_dai *codec_dai = snd_soc_rtd_to_codec(rtd, 0);
 	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
 	struct sdm845_snd_data *pdata = snd_soc_card_get_drvdata(card);
 	struct snd_soc_dai_link *link = rtd->dai_link;
@@ -251,40 +284,19 @@ static int sdm845_dai_init(struct snd_soc_pcm_runtime *rtd)
 	 */
 	unsigned int rx_ch[SLIM_MAX_RX_PORTS] = {144, 145, 146, 147, 148, 149,
 					150, 151, 152, 153, 154, 155, 156};
 	unsigned int tx_ch[SLIM_MAX_TX_PORTS] = {128, 129, 130, 131, 132, 133,
 					    134, 135, 136, 137, 138, 139,
 					    140, 141, 142, 143};
 	int rval, i;
 
-
-	if (!pdata->jack_setup) {
-		rval = snd_soc_card_jack_new_pins(card, "Headset Jack",
-						  SND_JACK_HEADSET |
-						  SND_JACK_HEADPHONE |
-						  SND_JACK_BTN_0 | SND_JACK_BTN_1 |
-						  SND_JACK_BTN_2 | SND_JACK_BTN_3,
-						  &pdata->jack,
-						  sdm845_jack_pins,
-						  ARRAY_SIZE(sdm845_jack_pins));
-
-		if (rval < 0) {
-			dev_err(card->dev, "Unable to add Headphone Jack\n");
-			return rval;
-		}
-
-		jack = pdata->jack.jack;
-
-		snd_jack_set_key(jack, SND_JACK_BTN_0, KEY_PLAYPAUSE);
-		snd_jack_set_key(jack, SND_JACK_BTN_1, KEY_VOICECOMMAND);
-		snd_jack_set_key(jack, SND_JACK_BTN_2, KEY_VOLUMEUP);
-		snd_jack_set_key(jack, SND_JACK_BTN_3, KEY_VOLUMEDOWN);
-		pdata->jack_setup = true;
-	}
+	rval = sdm845_jack_init(card, pdata);
+	if (rval)
+		return rval;
 
 	switch (cpu_dai->id) {
 	case PRIMARY_MI2S_RX:
 		jack  = pdata->jack.jack;
 		component = codec_dai->component;
 
 		jack->private_data = component;
 		jack->private_free = sdm845_jack_free;

-- 
2.55.0

