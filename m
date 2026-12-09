From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:36:31 +0000
Subject: [PATCH v4 1/5] ASoC: arizona-jack: Finish HPDET and reset state
 when disabling jack detection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-arizona-jack-remove-v4-1-a4873503303d@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819791; l=4075;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=M3CF5WxWy9wyo1vKZT++/tqFgsY5GIu1Qn7RVJjiQdA=;
 b=wnxuC7Wh5GtXRPp4gT0mptsaU9NT4Mw4eKQFAuilC0m+9xQAQAUj4ZwtwFjS7Znt55NrCTcj4
 nMoHZGOIucXBIVLGOpxrOSikhSceJacWY1gj15bGMnVBjWOR3O6CZo/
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

Free the HPDET interrupt last, after the other interrupts are freed and
the works are cancelled, so that no new measurement can start. Then wait
for a running measurement and undo its setup, as the jack removal path
in arizona_jackdet() also waits for it. The measurement completes while
the interrupt is masked, so also clear the HPDET status bit, otherwise
it can fire as soon as the interrupt is requested again. Finally reset the
detection state to what arizona_jack_codec_dev_probe() sets up.

Fixes: ffcc84b9e814 ("ASoC: arizona-jack: convert into a helper library for codec drivers")
Cc: stable@vger.kernel.org
Reviewed-by: Hans de Goede <johannes.goede@oss.qualcomm.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Older trees still have hpdet_id_gpio, which a516c1f40ea4 ("ASoC: arizona:
drop unused HPDET accessory ID support") removed. A backport there
should also clear it after the measurement, as arizona_hpdet_irq() does:

	if (info->hpdet_id_gpio)
		gpiod_set_value_cansleep(info->hpdet_id_gpio, 0);
---
 sound/soc/codecs/arizona-jack.c | 28 +++++++++++++++++++++++++++-
 1 file changed, 27 insertions(+), 1 deletion(-)

diff --git a/sound/soc/codecs/arizona-jack.c b/sound/soc/codecs/arizona-jack.c
index 6f2286eb7cbe..e549d2eb2897 100644
--- a/sound/soc/codecs/arizona-jack.c
+++ b/sound/soc/codecs/arizona-jack.c
@@ -1409,13 +1409,32 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
 
 	arizona_set_irq_wake(arizona, jack_irq_rise, 0);
 	arizona_set_irq_wake(arizona, jack_irq_fall, 0);
-	arizona_free_irq(arizona, ARIZONA_IRQ_HPDET, info);
 	arizona_free_irq(arizona, ARIZONA_IRQ_MICDET, info);
 	arizona_free_irq(arizona, jack_irq_rise, info);
 	arizona_free_irq(arizona, jack_irq_fall, info);
 	cancel_delayed_work_sync(&info->micd_detect_work);
 	cancel_delayed_work_sync(&info->micd_timeout_work);
 
+	/*
+	 * Nothing can start a headphone measurement any more, so the HPDET
+	 * IRQ goes last. A measurement that is still running can't be
+	 * aborted and nothing will finish it now, so wait for it and undo
+	 * its setup here.
+	 */
+	arizona_free_irq(arizona, ARIZONA_IRQ_HPDET, info);
+	if (info->hpdet_active) {
+		arizona_hpdet_wait(info);
+		/* The IRQ is masked, clear the status bit it latched */
+		regmap_write(arizona->regmap, ARIZONA_INTERRUPT_STATUS_3,
+			     ARIZONA_HPDET_EINT1);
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
@@ -1434,6 +1453,13 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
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

