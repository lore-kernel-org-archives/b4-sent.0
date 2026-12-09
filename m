From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:39:02 +0000
Subject: [PATCH v2 3/5] ASoC: Intel: bytcr_rt5640: Disable jack detection
 on exit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-intel-jack-exit-v2-3-cb56a8ceec71@gmail.com>
References: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
In-Reply-To: <20261209-intel-jack-exit-v2-0-cb56a8ceec71@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: liam.r.girdwood@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 hansg@kernel.org, linux-kernel@vger.kernel.org, cezary.rojewski@intel.com, 
 tiwai@suse.com, pierre-louis.bossart@linux.dev, 
 kai.vehmanen@linux.intel.com, linux-sound@vger.kernel.org, 
 oder_chiou@realtek.com, perex@perex.cz, peter.ujfalusi@linux.intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819940; l=2392;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=DsRW5tkZ6diRrwXjD7idk+LJtFj52wR2CBdnJw45x6o=;
 b=H0bLVgNZSsPFLLrZ1ZDhlx6fOPy7hcrK/J5BBwSNbtH1fhTTYqOkTHi/YMIY7aSj5HdWAyB+Y
 ozYeM1IZwHrBzsuakdi1PhAOfaNf18+MhvTtBcFRLs+W4kQJQ5AxMUU
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

When a jack-detect source is configured, byt_rt5640_init() enables jack
detection on the codec with snd_soc_component_set_jack(). The driver
clears the jack again on suspend, but not in its exit callback. The ASoC
core used to call set_jack(NULL) when removing a component, until
commit 7db53c21b1c3 ("ASoC: core: Remove invalid
snd_soc_component_set_jack call"). Since then the machine driver has to
do it.

Without it, the rt5640 keeps its jack interrupt and work running and
reports to priv->jack after the card is unbound, when the snd_jack
behind it has been freed, and after the machine driver is unbound, when
priv->jack and priv->jack_data have been freed.

Clear the jack in the exit callback, under the same condition as in
byt_rt5640_init(), after freeing the jack GPIOs, in the reverse order
of init.

Fixes: 7db53c21b1c3 ("ASoC: core: Remove invalid snd_soc_component_set_jack call")
Cc: stable@vger.kernel.org
Suggested-by: Hans de Goede <hansg@kernel.org>
Acked-by: Cezary Rojewski <cezary.rojewski@intel.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.
---
 sound/soc/intel/boards/bytcr_rt5640.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/sound/soc/intel/boards/bytcr_rt5640.c b/sound/soc/intel/boards/bytcr_rt5640.c
index 623d98f382ae..679959bb910b 100644
--- a/sound/soc/intel/boards/bytcr_rt5640.c
+++ b/sound/soc/intel/boards/bytcr_rt5640.c
@@ -1502,6 +1502,7 @@ static int byt_rt5640_init(struct snd_soc_pcm_runtime *runtime)
 
 static void byt_rt5640_exit(struct snd_soc_pcm_runtime *runtime)
 {
+	struct snd_soc_component *component = snd_soc_rtd_to_codec(runtime, 0)->component;
 	struct snd_soc_card *card = runtime->card;
 	struct byt_rt5640_private *priv = snd_soc_card_get_drvdata(card);
 
@@ -1509,6 +1510,9 @@ static void byt_rt5640_exit(struct snd_soc_pcm_runtime *runtime)
 		snd_soc_jack_free_gpios(&priv->jack2, 1, &rt5640_jack2_gpio);
 		snd_soc_jack_free_gpios(&priv->jack, 1, &rt5640_jack_gpio);
 	}
+
+	if (BYT_RT5640_JDSRC(byt_rt5640_quirk))
+		snd_soc_component_set_jack(component, NULL, NULL);
 }
 
 static int byt_rt5640_codec_fixup(struct snd_soc_pcm_runtime *rtd,

-- 
2.34.1

