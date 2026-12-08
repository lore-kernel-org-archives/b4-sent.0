From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 17:35:47 +0100
Subject: [PATCH 2/5] power: supply: max1720x: fix clearing health alert
 flags
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-max1720x-fixes-v1-2-8fd6760bc8dd@ixit.cz>
References: <20261208-max1720x-fixes-v1-0-8fd6760bc8dd@ixit.cz>
In-Reply-To: <20261208-max1720x-fixes-v1-0-8fd6760bc8dd@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, 
 Dimitri Fedrau <dimitri.fedrau@liebherr.com>, 
 Dimitri Fedrau <dima.fedrau@gmail.com>, 
 Thomas Antoine <t.antoine@uclouvain.be>, 
 Matti Vaittinen <mazziesaccount@gmail.com>, 
 Linus Walleij <linusw@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, stable@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2490; i=david@ixit.cz;
 h=from:subject:message-id; bh=a+1C/eXrpxx88U427tU+JHEM7Kaz9B5PaTj1S9Fw8Rw=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDHkSuHlUW5OQF06WcxZzodsIu6NrzTwi2+ih
 0Jlz8ejQ7qJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgx5AAKCRBgAj/E00kg
 cvX+D/wIZ2SS0cZ0OyqtlwHJL3K2OWyqjQg5Kzk7TJaKQ/T/hTumPAB4Zi5bw0HVwWe/LVkSoEU
 1Iqil2ehmP9qSpbb+z5qvjcDLnXbF/qT8y591Iz4X+6w6/ymbYNcOivdmI2U1C6DxcC1nWurawa
 D0qBr3upeTCobNh2NJbNvTbxPrs8hk15nowewSzIhdouEmygiJeIPUgJR2vmyioasZHU9HnEPrd
 WQEix0i5USqTy3Q6G4brkssuXfKkXClXHCHKIh2tg+2BjMDoygwCd0L0EweNOEChb33S+YhUVWB
 4GirmunODbnDXIKCyxlxG1INGicxpvKZrIXGJypf1S+VYdg2uDmHdjFc7YW253O+VztNv6GnCn3
 14QWbWrEvaCQ7FiMzwxrSjcg5zcco3EZBGto1C3xa0viiufxMrLZzbcVwhhqA6LX25vtIsjVLsw
 qUa7UjhH6x23ww4mmyRV2PPzHIH3hPIXt1EieZdMenOnZiFoOrMhA4yKhr8tuUd5yiawCE9W5js
 ukRapPPgAdO2S/nqEgiU9Q5qDUva/QkAJ8j7lWDSBrgGxKlTvO5zzPvpbZvNOTBzUPFExO8wie0
 WHy2iRssPFWp7CS4GyuFLKBTN999kJY4yayAYK+WMHnzNJWYq4mxYmIPaFMnlGHuy+VtZUjXIOX
 728iMBMphQAI6CA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Alert flags in the MAX1720x Status register (0x00) are cleared by
writing 0. max172xx_battery_health() mistakenly called regmap_set_bits(),
which writes 1s to VMN, VMX, TMN and TMX whenever any non-IMX status bit
(such as POR or dSOCi) is set, permanently latching VMN and causing
POWER_SUPPLY_PROP_HEALTH to report Dead.

Use regmap_clear_bits() instead, and only write to the status register
when at least one of those non-self-clearing health alert bits is
actually set.

Fixes: 4ad5c726706f ("power: supply: max1720x: add health property")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 drivers/power/supply/max1720x_battery.c | 13 ++++++-------
 1 file changed, 6 insertions(+), 7 deletions(-)

diff --git a/drivers/power/supply/max1720x_battery.c b/drivers/power/supply/max1720x_battery.c
index 4686b871be680..7ce6aac5e4d55 100644
--- a/drivers/power/supply/max1720x_battery.c
+++ b/drivers/power/supply/max1720x_battery.c
@@ -319,17 +319,17 @@ static int max172xx_current_to_voltage(unsigned int reg)
 	int val = (int16_t)reg;
 
 	return val * 156252;
 }
 
 static int max172xx_battery_health(struct max1720x_device_info *info,
 				   unsigned int *health)
 {
-	unsigned int status;
+	unsigned int status, clear_mask;
 	int ret;
 
 	ret = regmap_read(info->regmap, MAX172XX_STATUS, &status);
 	if (ret < 0)
 		return ret;
 
 	if (status & MAX172XX_STATUS_VMN)
 		*health = POWER_SUPPLY_HEALTH_DEAD;
@@ -340,22 +340,21 @@ static int max172xx_battery_health(struct max1720x_device_info *info,
 	else if (status & MAX172XX_STATUS_TMX)
 		*health = POWER_SUPPLY_HEALTH_OVERHEAT;
 	else if (status & MAX172XX_STATUS_IMX)
 		*health = POWER_SUPPLY_HEALTH_OVERCURRENT;
 	else
 		*health = POWER_SUPPLY_HEALTH_GOOD;
 
 	/* Clear events which are not self-clearing to detect next events */
-	if (status > 0 && status != MAX172XX_STATUS_IMX) {
-		ret = regmap_set_bits(info->regmap, MAX172XX_STATUS,
-				      MAX172XX_STATUS_VMN |
-				      MAX172XX_STATUS_VMX |
-				      MAX172XX_STATUS_TMN |
-				      MAX172XX_STATUS_TMX);
+	clear_mask = status & (MAX172XX_STATUS_VMN | MAX172XX_STATUS_VMX |
+			       MAX172XX_STATUS_TMN | MAX172XX_STATUS_TMX);
+	if (clear_mask) {
+		ret = regmap_clear_bits(info->regmap, MAX172XX_STATUS,
+					clear_mask);
 		if (ret < 0)
 			return ret;
 	}
 
 	return 0;
 }
 
 static int max1720x_battery_get_property(struct power_supply *psy,

-- 
2.55.0

