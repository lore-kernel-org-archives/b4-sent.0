From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:25:49 +0400
Subject: [PATCH 1/2] ASoC: pcm512x: Keep the no-PLL constraint in the
 private data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-lpr-asoc-v1-1-bd21e3a7a9ae@mbzuai.ac.ae>
References: <20261201-s2p-lpr-asoc-v1-0-bd21e3a7a9ae@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-lpr-asoc-v1-0-bd21e3a7a9ae@mbzuai.ac.ae>
To: Kevin Lu <kevin-lu@ti.com>, Baojun Xu <baojun.xu@ti.com>, 
 Sen Wang <sen@ti.com>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, Peter Rosin <peda@lysator.liu.se>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Sylwester Nawrocki <s.nawrocki@samsung.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Shenghao Ding <shenghao-ding@ti.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153153; l=2188;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=cmRGOd+eoqB/xv7pTsLndOPf2h8QI969yHrienUcmRg=;
 b=ksInYgQz/bm4ZxQJA87s/EJEeXxZbFVGdknfLulJn6ZBUCaBHTWz6x4UsF0wm8hjxeEKog+Ex
 SvnT7SxeM1HCHmNFAbpYf6In9paYUpk/Jn5wlx6LT3fIaSGnPh7M3+Y
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pcm512x_dai_startup_master() allocates the ratnums constraint and its
snd_ratnum with devm every time a stream is opened while the codec is
the clock provider without the PLL. Nothing frees them, so each open
adds two allocations that stay until the codec is unbound.

Embed both in struct pcm512x_priv and fill them in on startup as
before.

Fixes: 8124930713f2 ("ASoC: pcm512x: Support mastering BCLK/LRCLK without using the PLL")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/codecs/pcm512x.c | 13 +++++--------
 1 file changed, 5 insertions(+), 8 deletions(-)

diff --git a/sound/soc/codecs/pcm512x.c b/sound/soc/codecs/pcm512x.c
index f6f07de133c4..dd5ba46634b1 100644
--- a/sound/soc/codecs/pcm512x.c
+++ b/sound/soc/codecs/pcm512x.c
@@ -51,6 +51,8 @@ struct pcm512x_priv {
 	struct mutex mutex;
 	unsigned int bclk_ratio;
 	int force_pll_on;
+	struct snd_ratnum rats_no_pll;
+	struct snd_pcm_hw_constraint_ratnums constraints_no_pll;
 };
 
 /*
@@ -586,8 +588,9 @@ static int pcm512x_dai_startup_master(struct snd_pcm_substream *substream,
 	struct snd_soc_component *component = dai->component;
 	struct pcm512x_priv *pcm512x = snd_soc_component_get_drvdata(component);
 	struct device *dev = dai->dev;
-	struct snd_pcm_hw_constraint_ratnums *constraints_no_pll;
-	struct snd_ratnum *rats_no_pll;
+	struct snd_pcm_hw_constraint_ratnums *constraints_no_pll =
+		&pcm512x->constraints_no_pll;
+	struct snd_ratnum *rats_no_pll = &pcm512x->rats_no_pll;
 
 	if (IS_ERR(pcm512x->sclk)) {
 		dev_err(dev, "Need SCLK for master mode: %ld\n",
@@ -603,13 +606,7 @@ static int pcm512x_dai_startup_master(struct snd_pcm_substream *substream,
 					   SNDRV_PCM_HW_PARAM_FRAME_BITS,
 					   SNDRV_PCM_HW_PARAM_CHANNELS, -1);
 
-	constraints_no_pll = devm_kzalloc_obj(dev, *constraints_no_pll);
-	if (!constraints_no_pll)
-		return -ENOMEM;
 	constraints_no_pll->nrats = 1;
-	rats_no_pll = devm_kzalloc_obj(dev, *rats_no_pll);
-	if (!rats_no_pll)
-		return -ENOMEM;
 	constraints_no_pll->rats = rats_no_pll;
 	rats_no_pll->num = clk_get_rate(pcm512x->sclk) / 64;
 	rats_no_pll->den_min = 1;

-- 
Git-157)

