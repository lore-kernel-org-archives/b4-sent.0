From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 07 Dec 2026 13:54:28 +0000
Subject: [PATCH v2 1/2] ASoC: arizona-jack: Finish HPDET and reset state
 when disabling jack detection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-arizona-jack-remove-v2-1-1b6e02205b07@gmail.com>
References: <20261207-arizona-jack-remove-v2-0-1b6e02205b07@gmail.com>
In-Reply-To: <20261207-arizona-jack-remove-v2-0-1b6e02205b07@gmail.com>
To: lgirdwood@gmail.com, broonie@kernel.org
Cc: ckeepax@opensource.cirrus.com, perex@perex.cz, 
 patches@opensource.cirrus.com, linux-kernel@vger.kernel.org, 
 linux-sound@vger.kernel.org, hansg@kernel.org, tiwai@suse.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796651668; l=2926;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=TS+47Zb/AJsPIHPqi5Xco3R2kUPk4U6UxN40Ez4cmXU=;
 b=Ww0yNT4Rmw2p51FGMqI/10T/9t5Xi14HcU3/zgDiMDzg3ds0jm5BOc+gY20PVkt+kA0SO2byc
 6y43gPFzKwqC0vGy5YAA/qAIl7OyIAQ1HFdUZMqQt1hwN6QH9LenlU5
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

arizona_jack_disable_jack_detect() frees the jack interrupts and cancels
the detection works, but leaves two things behind.

If a headphone measurement is running, arizona_hpdet_irq() would end it:
it clears the HP clamp and drops the runtime PM reference taken by
arizona_identify_headphone(). With the HPDET interrupt freed, neither
happens, so the clamp stays set and the PM reference is leaked.

The detection state is also kept. If jack detection is enabled again,
for example when the card is bound again, last_jackdet still holds the
old jack state, so arizona_jackdet() suppresses the first event as a
duplicate and an inserted jack is not reported. hpdet_done is still set,
so headphone detection is skipped.

Wait for a running measurement and undo its setup, as the jack removal
path in arizona_jackdet() also waits for it, and reset the detection
state to what arizona_jack_codec_dev_probe() sets up.

Sashiko pointed these out while reviewing v1 of the next patch.

Fixes: ffcc84b9e814 ("ASoC: arizona-jack: convert into a helper library for codec drivers")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on x86_64 (W=1, no new warnings). I don't have hardware
with these codecs.
---
 sound/soc/codecs/arizona-jack.c | 21 +++++++++++++++++++++
 1 file changed, 21 insertions(+)

diff --git a/sound/soc/codecs/arizona-jack.c b/sound/soc/codecs/arizona-jack.c
index 6f2286eb7cbe..b06202a413a5 100644
--- a/sound/soc/codecs/arizona-jack.c
+++ b/sound/soc/codecs/arizona-jack.c
@@ -1416,6 +1416,20 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
 	cancel_delayed_work_sync(&info->micd_detect_work);
 	cancel_delayed_work_sync(&info->micd_timeout_work);
 
+	/*
+	 * A headphone measurement can't be aborted, and the HPDET IRQ that
+	 * would finish it is gone now. Wait for it and undo its setup here.
+	 */
+	if (info->hpdet_active) {
+		arizona_hpdet_wait(info);
+		regmap_update_bits(arizona->regmap, ARIZONA_HEADPHONE_DETECT_1,
+				   ARIZONA_HP_IMPEDANCE_RANGE_MASK |
+				   ARIZONA_HP_POLL, 0);
+		arizona_extcon_hp_clamp(info, false);
+		pm_runtime_put_autosuspend(arizona->dev);
+		info->hpdet_active = false;
+	}
+
 	ret = regmap_update_bits_check(arizona->regmap, ARIZONA_MIC_DETECT_1,
 				       ARIZONA_MICD_ENA, 0,
 				       &change);
@@ -1434,6 +1448,13 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
 	arizona_clk32k_disable(arizona);
 	info->jack = NULL;
 
+	/* Start from scratch if jack detection is enabled again */
+	info->last_jackdet = ~(ARIZONA_MICD_CLAMP_STS | ARIZONA_JD1_STS);
+	info->detecting = false;
+	info->mic = false;
+	info->jack_flips = 0;
+	info->hpdet_done = false;
+
 	return 0;
 }
 

-- 
2.34.1

