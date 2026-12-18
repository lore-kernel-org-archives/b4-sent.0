From: Devon Openheim <devopenm@proton.me>
Date: Fri, 18 Dec 2026 08:02:01 +0100
Subject: [PATCH] ASoC: cs35l35: Replace static rate constraint with
 SNDRV_PCM_RATE_* mask
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-cs35l35-static-rates-v1-1-ea7192ad91aa@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMAxFf2Xk2cDaOpn+iviQZtFVtEpSRRj7d
 1t9PJd7zgImmsTg0C2g8k6WHrmC23TAM+WLYJoqg+/9znk3YtwiWxhuYUArVBKjUhFDL+z2HKa
 ReoJqP1XO6fMrH09/tle8CpeWa49IJhiVMs9tupMVUVjXL+tLOBGUAAAA
X-Change-ID: 20261218-b4-cs35l35-static-rates-2ec19c3d8a0a
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797577320; l=4708;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=c4xGbEZ/yq1q0o13rr+0HdrgSqrpDLk8NGBT/+6qLgA=;
 b=soDm7EPutqcK6bH7oxqRLfhJBr7AI/eEuSlMUR+xtEXVx2eUNCJbtAyc9NDyXX79t7G7j/OLB
 eDM71fudcyNCAT1G9pd6tN2Tpu75nPF0TTybCvOT9Gft8WOxyNx/5cL
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The cs35l35 driver declares SNDRV_PCM_RATE_KNOT on its DAI streams and
registers static snd_pcm_hw_constraint_list rate tables in
cs35l35_pcm_startup() and cs35l35_pdm_startup(). Neither rate list is
ever modified at runtime.

In DPCM setups where the backend runs at a fixed rate via
be_hw_params_fixup (such as 48 kHz) while a frontend (such as an 8 kHz
voice call DAI) has dpcm_merged_rate == 0, calling
snd_pcm_hw_constraint_list() in the backend's startup() callback
mutates the shared fe_substream->runtime and rejects the frontend's
8 kHz rate.

Replace SNDRV_PCM_RATE_KNOT and the startup() hw_constraint_list calls
with static CS35L35_RATES and CS35L35_PDM_RATES SNDRV_PCM_RATE_*
bitmasks on cs35l35_dai[]. Non-DPCM links and DPCM links with
dpcm_merged_rate == 1 still enforce the exact same rate masks via
snd_soc_runtime_calc_hw() / dpcm_runtime_setup_be_rate().

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 sound/soc/codecs/cs35l35.c | 37 +++----------------------------------
 sound/soc/codecs/cs35l35.h |  4 ++++
 2 files changed, 7 insertions(+), 34 deletions(-)

diff --git a/sound/soc/codecs/cs35l35.c b/sound/soc/codecs/cs35l35.c
index 33b6bca40..d79edb7f3 100644
--- a/sound/soc/codecs/cs35l35.c
+++ b/sound/soc/codecs/cs35l35.c
@@ -588,27 +588,12 @@ static int cs35l35_hw_params(struct snd_pcm_substream *substream,
 	return ret;
 }
 
-static const unsigned int cs35l35_src_rates[] = {
-	44100, 48000, 88200, 96000, 176400, 192000
-};
-
-static const struct snd_pcm_hw_constraint_list cs35l35_constraints = {
-	.count  = ARRAY_SIZE(cs35l35_src_rates),
-	.list   = cs35l35_src_rates,
-};
-
 static int cs35l35_pcm_startup(struct snd_pcm_substream *substream,
 			       struct snd_soc_dai *dai)
 {
 	struct snd_soc_component *component = dai->component;
 	struct cs35l35_private *cs35l35 = snd_soc_component_get_drvdata(component);
 
-	if (!substream->runtime)
-		return 0;
-
-	snd_pcm_hw_constraint_list(substream->runtime, 0,
-				SNDRV_PCM_HW_PARAM_RATE, &cs35l35_constraints);
-
 	regmap_update_bits(cs35l35->regmap, CS35L35_AMP_INP_DRV_CTL,
 					CS35L35_PDM_MODE_MASK,
 					0 << CS35L35_PDM_MODE_SHIFT);
@@ -616,28 +601,12 @@ static int cs35l35_pcm_startup(struct snd_pcm_substream *substream,
 	return 0;
 }
 
-static const unsigned int cs35l35_pdm_rates[] = {
-	44100, 48000, 88200, 96000
-};
-
-static const struct snd_pcm_hw_constraint_list cs35l35_pdm_constraints = {
-	.count  = ARRAY_SIZE(cs35l35_pdm_rates),
-	.list   = cs35l35_pdm_rates,
-};
-
 static int cs35l35_pdm_startup(struct snd_pcm_substream *substream,
 			       struct snd_soc_dai *dai)
 {
 	struct snd_soc_component *component = dai->component;
 	struct cs35l35_private *cs35l35 = snd_soc_component_get_drvdata(component);
 
-	if (!substream->runtime)
-		return 0;
-
-	snd_pcm_hw_constraint_list(substream->runtime, 0,
-				SNDRV_PCM_HW_PARAM_RATE,
-				&cs35l35_pdm_constraints);
-
 	regmap_update_bits(cs35l35->regmap, CS35L35_AMP_INP_DRV_CTL,
 					CS35L35_PDM_MODE_MASK,
 					1 << CS35L35_PDM_MODE_SHIFT);
@@ -685,14 +654,14 @@ static struct snd_soc_dai_driver cs35l35_dai[] = {
 			.stream_name = "AMP Playback",
 			.channels_min = 1,
 			.channels_max = 8,
-			.rates = SNDRV_PCM_RATE_KNOT,
+			.rates = CS35L35_RATES,
 			.formats = CS35L35_FORMATS,
 		},
 		.capture = {
 			.stream_name = "AMP Capture",
 			.channels_min = 1,
 			.channels_max = 8,
-			.rates = SNDRV_PCM_RATE_KNOT,
+			.rates = CS35L35_RATES,
 			.formats = CS35L35_FORMATS,
 		},
 		.ops = &cs35l35_ops,
@@ -705,7 +674,7 @@ static struct snd_soc_dai_driver cs35l35_dai[] = {
 			.stream_name = "PDM Playback",
 			.channels_min = 1,
 			.channels_max = 2,
-			.rates = SNDRV_PCM_RATE_KNOT,
+			.rates = CS35L35_PDM_RATES,
 			.formats = CS35L35_FORMATS,
 		},
 		.ops = &cs35l35_pdm_ops,
diff --git a/sound/soc/codecs/cs35l35.h b/sound/soc/codecs/cs35l35.h
index 5e4509f41..20719914f 100644
--- a/sound/soc/codecs/cs35l35.h
+++ b/sound/soc/codecs/cs35l35.h
@@ -270,6 +270,10 @@
 #define CS35L35_VMON_OVFL		0x08
 #define CS35L35_IMON_OVFL		0x04
 
+#define CS35L35_PDM_RATES (SNDRV_PCM_RATE_44100 | SNDRV_PCM_RATE_48000 | \
+			   SNDRV_PCM_RATE_88200 | SNDRV_PCM_RATE_96000)
+#define CS35L35_RATES (CS35L35_PDM_RATES | SNDRV_PCM_RATE_176400 | \
+		       SNDRV_PCM_RATE_192000)
 #define CS35L35_FORMATS (SNDRV_PCM_FMTBIT_U8 | SNDRV_PCM_FMTBIT_S16_LE | \
 			SNDRV_PCM_FMTBIT_S24_LE | SNDRV_PCM_FMTBIT_S32_LE)
 

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261218-b4-cs35l35-static-rates-2ec19c3d8a0a

Best regards,
--  
Devon Openheim <devopenm@proton.me>

