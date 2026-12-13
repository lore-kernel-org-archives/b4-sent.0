From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 19:38:15 +0100
Subject: [PATCH 4/4] ASoC: qcom: sdm845: Only attach headset jack on RX DAI
 links
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-wcd-mbhc-no-jack-v1-4-40a3cda068d0@ixit.cz>
References: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
In-Reply-To: <20261213-wcd-mbhc-no-jack-v1-0-40a3cda068d0@ixit.cz>
To: Srinivas Kandagatla <srini@kernel.org>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3511; i=david@ixit.cz;
 h=from:subject:message-id; bh=QlLFfAuKWn++DPwZ6xFvDXy4KevEkHh3ibX+pF5J+sM=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHuYZLHKEKDR5PrLrFDljy3KsYbNyyF15f1LHI
 D6470r9VumJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax7mGQAKCRBgAj/E00kg
 cq8dEACYAH7wEFRw3dH+X11YhpvBI9jW4yYnYhvqTAsaxHfSQ/9MhDF7IxSmgtdgEhCTH2hl7mv
 7KXorB5oAY1+zgU3fQI2Bv7nqhpdmYUejauWzG+GzC5kwczm9JPrjlYZcNNX6299mjxl4Pcf27c
 oaynMaidQaSUx+dnZPOSIzuxgR8t/nBhArtGVSPjRzpO1cTL8RZouvtS7kjvz8xB8oUNsl9n+4m
 AcIiZbU1MloeTW9xs7xa7Q/GgDkWPwSx1sALcg4MXrf3Z65ZhXq6EWejSD+A9JKZ5WHdrTJRRE+
 C13uO7iQnltwB+bSyf3PEOvTGBFSj8yeeuk+cvfkPR1ncX7VMC0zkWbszNQJKfpfSNDn3SkFehX
 cWzWGt4shSWAyIVQWDq6lWbBDrmF+F2xiFPgEELSVN9NJWGh82H7D3Sp0JjfQ5pF8HqRdfW200z
 VEurlEBdDHfSbS3nTKNDFNSZLe9gTfvXgWqDwPW5N4uhVRTUtCQc/owj+2AdQOfQzZE1/DDBaKj
 opuVrGJbbMnPUSWGxxjoKQ8fkMc9J+FSXh+M2cy48sf2mOt3lKfAcPj3jV4jDzzxCmcY6C/nYfr
 wIRbmhlML4gqZ5d4GvaMBPDyJc1Ug/Hv1LRkMPKFCbG4TbCTiCP37649bLIzZFeOsoY5ABqh9ms
 1YR+5xl+Cmi76vg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The "Headset Jack" is currently created unconditionally and
snd_soc_component_set_jack() is invoked on any SLIMBUS_[0-6]_[RX|TX]
backend link, including capture-only TX links.

On boards without a 3.5mm headset jack that wire WCD934x only for DMIC
capture (such as Google Pixel 3 using only SLIMBUS_0_TX), attaching the
jack starts WCD934x MBHC on unconnected headphone/MBHC pins, causing
impedance detection errors, false MONO plug detection, and spurious
button press interrupts.

Create the "Headset Jack" lazily and attach it only on playback RX links
(PRIMARY_MI2S_RX and SLIMBUS_{0..6}_RX), while keeping SLIMbus channel
map and sysclk configuration independent of jack setup so boards listing
a SLIMBUS TX link before a SLIMBUS RX link (such as SHIFT6mq) still
initialize both properly.

Fixes: c15d4b72098c ("ASoC: qcom: sdm845: add jack support for WCD934x")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 sound/soc/qcom/sdm845.c | 42 ++++++++++++++++++++++++++++++------------
 1 file changed, 30 insertions(+), 12 deletions(-)

diff --git a/sound/soc/qcom/sdm845.c b/sound/soc/qcom/sdm845.c
index 1da049a4a9486..49cea9085f85e 100644
--- a/sound/soc/qcom/sdm845.c
+++ b/sound/soc/qcom/sdm845.c
@@ -311,50 +311,68 @@ static int sdm845_dai_init(struct snd_soc_pcm_runtime *rtd)
 	struct snd_soc_card *card = rtd->card;
 	struct snd_soc_dai *codec_dai = snd_soc_rtd_to_codec(rtd, 0);
 	struct snd_soc_dai *cpu_dai = snd_soc_rtd_to_cpu(rtd, 0);
 	struct sdm845_snd_data *pdata = snd_soc_card_get_drvdata(card);
 	struct snd_soc_dai_link *link = rtd->dai_link;
 	struct snd_jack *jack;
 	int rval, i;
 
-	rval = sdm845_jack_init(card, pdata);
-	if (rval)
-		return rval;
-
 	switch (cpu_dai->id) {
 	case PRIMARY_MI2S_RX:
-		jack  = pdata->jack.jack;
+		rval = sdm845_jack_init(card, pdata);
+		if (rval)
+			return rval;
+
+		jack = pdata->jack.jack;
 		component = codec_dai->component;
 
 		jack->private_data = component;
 		jack->private_free = sdm845_jack_free;
 		rval = snd_soc_component_set_jack(component,
 						  &pdata->jack, NULL);
 		if (rval != 0 && rval != -ENOTSUPP) {
 			dev_warn(card->dev, "Failed to set jack: %d\n", rval);
 			return rval;
 		}
 		break;
 	case SLIMBUS_0_RX...SLIMBUS_6_TX:
-		/* setting up wcd multiple times for slim port is redundant */
-		if (pdata->slim_port_setup || !link->no_pcm)
+		if (!link->no_pcm)
 			return 0;
 
 		rval = sdm845_slim_port_setup(rtd, pdata);
 		if (rval)
 			return rval;
 
-		for_each_rtd_codec_dais(rtd, i, codec_dai) {
-			rval = snd_soc_component_set_jack(codec_dai->component,
-							  &pdata->jack, NULL);
-			if (rval != 0 && rval != -ENOTSUPP) {
-				dev_warn(card->dev, "Failed to set jack: %d\n", rval);
+		switch (cpu_dai->id) {
+		case SLIMBUS_0_RX:
+		case SLIMBUS_1_RX:
+		case SLIMBUS_2_RX:
+		case SLIMBUS_3_RX:
+		case SLIMBUS_4_RX:
+		case SLIMBUS_5_RX:
+		case SLIMBUS_6_RX:
+			if (pdata->jack_setup)
+				break;
+
+			rval = sdm845_jack_init(card, pdata);
+			if (rval)
 				return rval;
+
+			for_each_rtd_codec_dais(rtd, i, codec_dai) {
+				rval = snd_soc_component_set_jack(codec_dai->component,
+								  &pdata->jack, NULL);
+				if (rval != 0 && rval != -ENOTSUPP) {
+					dev_warn(card->dev, "Failed to set jack: %d\n", rval);
+					return rval;
+				}
 			}
+			break;
+		default:
+			break;
 		}
 
 		break;
 	default:
 		break;
 	}
 
 	return 0;

-- 
2.55.0

