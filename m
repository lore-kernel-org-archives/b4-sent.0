From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 17:35:48 +0100
Subject: [PATCH 3/5] power: supply: max1720x: return -ENODATA when TTE or
 TTF is unavailable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-max1720x-fixes-v1-3-8fd6760bc8dd@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2358; i=david@ixit.cz;
 h=from:subject:message-id; bh=l2whWuCEzrrOdFb313RDqKaPk53PtNc5tcXlw/TDhNU=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDHk/62fu/OwK9Q4FCw4C1VtZ+/dBKnYzU3wN
 Tx9RpHbAfKJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgx5AAKCRBgAj/E00kg
 cv8oD/43GAyEf3UKmdqYMHqIjyRN/VCy0Mxm1olJN8H30woBwQ62hMkkVwcS6HXhq/Uw5GHvtZr
 caYcAUQpG52Nc45lBkvPAi30kd21guNI0OPqdm3Djq8K5jBq+kD6YJeP+0uWpyVUdsxR/sO51QN
 monRH3CcsLYqRkRnQDVmlqB3rp79/pzw49yc7RFPBO2nUkWgoPxdUTQmAnLDOh70wDgA9rS8VPY
 yHBEUqAEN4403UrqogaEIMaPr5tfB11nGW4tuGvJNM7BzrwJDD/MM6VlYRxOr6mnlqNBMFAEPjR
 yQo1IL6l5olGxMiDgK33rfynUpUGSnKNYa1urvJWwDg3AQnEK1PhkIYLErPSZPF5BFqkEWUYHkR
 DLvzLy1KYMesebuIE3OdZvBl+m7n104ybjqStgdLUgCCRRoE6DIPVjV1Gz6DTAWNQongDXDR8eM
 JFyfc3W9pn6W6r7KDBPdEyHboAV28f0+V9OKjMIbKWeptQshzHJq0x+LHArhAp4/CU9V4/Z6i92
 KvFraLz7Yns66yHgYDUYvZqkddiIEGack99F+GuCdIB47cnkmU5+FfN0niT22f5YKi7ZMI/CkBu
 /kSD/RwWDYSsW8KxwGCHXhSu8/h5yDm7QUDCON7B2XF5uRVXQN5Lty7JYckEliH7R4MzOUmDCb7
 5XjUJMVhlgSWXYw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MAX1720x TTE (0x11) and TTF (0x20) registers report 0xFFFF when the
estimate is not applicable (e.g., TTF while discharging or TTE while
charging). Currently the driver converts 0xFFFF to 368634 seconds
(~102.4 hours).

Return -ENODATA when either register reads U16_MAX, matching other
ModelGauge m5 drivers such as max17042_battery.

Fixes: 479b6d04964b ("power: supply: add support for MAX1720x standalone fuel gauge")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 drivers/power/supply/max1720x_battery.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/power/supply/max1720x_battery.c b/drivers/power/supply/max1720x_battery.c
index 7ce6aac5e4d55..8109c73c0433a 100644
--- a/drivers/power/supply/max1720x_battery.c
+++ b/drivers/power/supply/max1720x_battery.c
@@ -4,16 +4,17 @@
  *
  * based on max1721x_battery.c
  *
  * Copyright (C) 2024 Liebherr-Electronics and Drives GmbH
  */
 
 #include <linux/bitfield.h>
 #include <linux/i2c.h>
+#include <linux/limits.h>
 #include <linux/module.h>
 #include <linux/nvmem-provider.h>
 #include <linux/power_supply.h>
 #include <linux/regmap.h>
 
 #include <linux/unaligned.h>
 
 /* SBS compliant registers */
@@ -397,20 +398,28 @@ static int max1720x_battery_get_property(struct power_supply *psy,
 		val->intval = max172xx_capacity_to_ps(reg_val, info);
 		break;
 	case POWER_SUPPLY_PROP_CHARGE_AVG:
 		ret = regmap_read(info->regmap, MAX172XX_REPCAP, &reg_val);
 		val->intval = max172xx_capacity_to_ps(reg_val, info);
 		break;
 	case POWER_SUPPLY_PROP_TIME_TO_EMPTY_AVG:
 		ret = regmap_read(info->regmap, MAX172XX_TTE, &reg_val);
+		if (ret < 0)
+			return ret;
+		if (reg_val == U16_MAX)
+			return -ENODATA;
 		val->intval = max172xx_time_to_ps(reg_val);
 		break;
 	case POWER_SUPPLY_PROP_TIME_TO_FULL_AVG:
 		ret = regmap_read(info->regmap, MAX172XX_TTF, &reg_val);
+		if (ret < 0)
+			return ret;
+		if (reg_val == U16_MAX)
+			return -ENODATA;
 		val->intval = max172xx_time_to_ps(reg_val);
 		break;
 	case POWER_SUPPLY_PROP_TEMP:
 		ret = regmap_read(info->regmap, MAX172XX_TEMP, &reg_val);
 		val->intval = max172xx_temperature_to_ps(reg_val);
 		break;
 	case POWER_SUPPLY_PROP_CURRENT_NOW:
 		ret = regmap_read(info->regmap, MAX172XX_CURRENT, &reg_val);

-- 
2.55.0

