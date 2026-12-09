From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:36:33 +0000
Subject: [PATCH v4 3/5] ASoC: arizona-jack: Use arizona_stop_mic() when
 disabling jack detection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-arizona-jack-remove-v4-3-a4873503303d@gmail.com>
References: <20261209-arizona-jack-remove-v4-0-a4873503303d@gmail.com>
In-Reply-To: <20261209-arizona-jack-remove-v4-0-a4873503303d@gmail.com>
To: broonie@kernel.org, hansg@kernel.org, lgirdwood@gmail.com
Cc: linux-kernel@vger.kernel.org, perex@perex.cz, 
 patches@opensource.cirrus.com, linux-sound@vger.kernel.org, 
 peter.ujfalusi@linux.intel.com, tiwai@suse.com, 
 kai.vehmanen@linux.intel.com, yung-chuan.liao@linux.intel.com, 
 pierre-louis.bossart@linux.dev, ckeepax@opensource.cirrus.com, 
 cezary.rojewski@intel.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819791; l=2224;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=WU75e1Qbx6taQINCllAW+YDexRw/h0/u89881MW79Xw=;
 b=CcROjjVJA1taA3OdH6LkqFXTiavHUtMHaYnWWhZQLDlzkNLjpbbg7ZUymfOQOnSka4K/pbv3v
 7m6tyX9ESBhCwnxeyxgvqPKVfME5JOXuRfT8OWmlF+U1qPj+W61Yng0
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

When jack detection is disabled while MICD is running, for example with
a headset plugged in, arizona_jack_disable_jack_detect() clears
ARIZONA_MICD_ENA and drops the MICVDD and runtime PM references itself.
That is only part of what arizona_stop_mic() does. It leaves 0x294 at
0x0 on wm5102 rev A, leaves MICVDD out of bypass, and leaves the MICBIAS
pin enabled if micd-force-micbias is set.

Call arizona_stop_mic() instead. If MICD is already off, all it does is
restore the bypass and the rev A register, which is harmless.

The open-coded version came from commit 00053de52231 ("extcon: arizona:
Disable mic detect if running when driver is removed") in the old
extcon driver and was moved here unchanged.

Charles suggested not duplicating the rev A sequence, and Sashiko pointed
out the rest while reviewing v2 and v3.

Fixes: 00053de52231 ("extcon: arizona: Disable mic detect if running when driver is removed")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 sound/soc/codecs/arizona-jack.c | 12 +-----------
 1 file changed, 1 insertion(+), 11 deletions(-)

diff --git a/sound/soc/codecs/arizona-jack.c b/sound/soc/codecs/arizona-jack.c
index 5e888c40c6e4..ef235edc4d20 100644
--- a/sound/soc/codecs/arizona-jack.c
+++ b/sound/soc/codecs/arizona-jack.c
@@ -1393,8 +1393,6 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
 {
 	struct arizona *arizona = info->arizona;
 	int jack_irq_rise, jack_irq_fall;
-	bool change;
-	int ret;
 
 	if (!info->jack)
 		return 0;
@@ -1438,15 +1436,7 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
 		info->hpdet_active = false;
 	}
 
-	ret = regmap_update_bits_check(arizona->regmap, ARIZONA_MIC_DETECT_1,
-				       ARIZONA_MICD_ENA, 0,
-				       &change);
-	if (ret < 0) {
-		dev_err(arizona->dev, "Failed to disable micd on remove: %d\n", ret);
-	} else if (change) {
-		regulator_disable(info->micvdd);
-		pm_runtime_put(arizona->dev);
-	}
+	arizona_stop_mic(info);
 
 	regmap_update_bits(arizona->regmap,
 			   ARIZONA_MICD_CLAMP_CONTROL,

-- 
2.34.1

