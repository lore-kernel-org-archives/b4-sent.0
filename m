From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 12:36:32 +0000
Subject: [PATCH v4 2/5] ASoC: arizona-jack: Keep the device resumed while
 disabling jack detection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-arizona-jack-remove-v4-2-a4873503303d@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819791; l=2393;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=de4XPcpwLn9P2KlFkWjuI8M6iL/3+R/vvstlfklESzY=;
 b=ic3aFwAL371+zzR5gmkr/n0UifVPvuIJUJK8LFPm/IXgk/sjfHhHeRMypivM1yysICNPF1TZ8
 xxe9Gcpjv18A51gIRzYy+14mXOdzj5M9qUdHwjyu+mLcCPIFgc8YHZa
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

arizona_jack_enable_jack_detect() holds a runtime PM reference on
arizona->dev while it sets up jack detection, but
arizona_jack_disable_jack_detect() takes none. When jack detection is
disabled while the chip is idle, arizona->dev is runtime suspended and
its regmap is cache-only, so clearing the IRQ wakes, masking the freed
interrupts and clearing ARIZONA_JD1_ENA and the MICD clamp only update
the register cache. Jack detection and the AoD wake-ups stay enabled in
the hardware, and the MICD reference is also dropped before the last
writes.

Take a runtime PM reference for the whole function, as the enable path
does. If runtime PM is already disabled because the MFD is going away,
pm_runtime_get_sync() fails without resuming and the reference is still
balanced by pm_runtime_put(). arizona_dev_exit() powers the chip down in
that case anyway.

Sashiko pointed this out while reviewing v2.

Fixes: ffcc84b9e814 ("ASoC: arizona-jack: convert into a helper library for codec drivers")
Cc: stable@vger.kernel.org
Reviewed-by: Charles Keepax <ckeepax@opensource.cirrus.com>
Reviewed-by: Hans de Goede <johannes.goede@oss.qualcomm.com>
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 sound/soc/codecs/arizona-jack.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/sound/soc/codecs/arizona-jack.c b/sound/soc/codecs/arizona-jack.c
index e549d2eb2897..5e888c40c6e4 100644
--- a/sound/soc/codecs/arizona-jack.c
+++ b/sound/soc/codecs/arizona-jack.c
@@ -1407,6 +1407,9 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
 		jack_irq_fall = ARIZONA_IRQ_JD_FALL;
 	}
 
+	/* Make sure the writes below reach the hardware, not just the cache */
+	pm_runtime_get_sync(arizona->dev);
+
 	arizona_set_irq_wake(arizona, jack_irq_rise, 0);
 	arizona_set_irq_wake(arizona, jack_irq_fall, 0);
 	arizona_free_irq(arizona, ARIZONA_IRQ_MICDET, info);
@@ -1451,6 +1454,9 @@ static int arizona_jack_disable_jack_detect(struct arizona_priv *info)
 	regmap_update_bits(arizona->regmap, ARIZONA_JACK_DETECT_ANALOGUE,
 			   ARIZONA_JD1_ENA, 0);
 	arizona_clk32k_disable(arizona);
+
+	pm_runtime_put(arizona->dev);
+
 	info->jack = NULL;
 
 	/* Start from scratch if jack detection is enabled again */

-- 
2.34.1

