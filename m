From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:39:01 +0000
Subject: [PATCH v2 2/5] ASoC: Intel: bytcht_es8316: Disable jack detection
 on exit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-intel-jack-exit-v2-2-cb56a8ceec71@gmail.com>
References: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
In-Reply-To: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: liam.r.girdwood@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 hansg@kernel.org, linux-kernel@vger.kernel.org, cezary.rojewski@intel.com, 
 tiwai@suse.com, pierre-louis.bossart@linux.dev, 
 kai.vehmanen@linux.intel.com, linux-sound@vger.kernel.org, 
 oder_chiou@realtek.com, perex@perex.cz, peter.ujfalusi@linux.intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819940; l=2011;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=H1Es9W3TmWjqjDIjpxkfRyHv8HxBkRkUD1PzF9zyAcA=;
 b=+MxrnWr5eMeRtWmHM61H5h94iQe09yX+CuuwJUPHvNYA5eruVoL+XiH+C0zI1pvAPBOFjpXjy
 XulngkAJMSiCfPzghIgL+5GYMpRFZkwccidXyhFaWkFTLy4ag7ut+vi
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

byt_cht_es8316_init() enables jack detection on the codec with
snd_soc_component_set_jack(). The driver clears the jack again on
suspend, but not in its exit callback. The ASoC core used to call
set_jack(NULL) when removing a component, until commit 7db53c21b1c3
("ASoC: core: Remove invalid snd_soc_component_set_jack call"). Since
then the machine driver has to do it.

Without it, the es8316 keeps its jack interrupt enabled and reports to
priv->jack after the card is unbound, when the snd_jack behind it has
been freed, and after the machine driver is unbound, when priv->jack
itself has been freed.

Clear the jack in the exit callback, before MCLK is disabled.

Fixes: 7db53c21b1c3 ("ASoC: core: Remove invalid snd_soc_component_set_jack call")
Cc: stable@vger.kernel.org
Suggested-by: Hans de Goede <hansg@kernel.org>
Acked-by: Cezary Rojewski <cezary.rojewski@intel.com>
Reviewed-by: Hans de Goede <johannes.goede@oss.qualcomm.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.
---
 sound/soc/intel/boards/bytcht_es8316.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/sound/soc/intel/boards/bytcht_es8316.c b/sound/soc/intel/boards/bytcht_es8316.c
index dff8c25e5c14..9759af0b03e1 100644
--- a/sound/soc/intel/boards/bytcht_es8316.c
+++ b/sound/soc/intel/boards/bytcht_es8316.c
@@ -268,9 +268,11 @@ static int byt_cht_es8316_init(struct snd_soc_pcm_runtime *runtime)
 
 static void byt_cht_es8316_exit(struct snd_soc_pcm_runtime *runtime)
 {
+	struct snd_soc_component *codec = snd_soc_rtd_to_codec(runtime, 0)->component;
 	struct snd_soc_card *card = runtime->card;
 	struct byt_cht_es8316_private *priv = snd_soc_card_get_drvdata(card);
 
+	snd_soc_component_set_jack(codec, NULL, NULL);
 	byt_cht_es8316_disable_mclk(priv);
 }
 

-- 
2.34.1

