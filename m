From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 17:35:46 +0100
Subject: [PATCH 1/5] power: supply: core: report simple-battery
 temperatures in 0.1 deg C
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261208-max1720x-fixes-v1-1-8fd6760bc8dd@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2710; i=david@ixit.cz;
 h=from:subject:message-id; bh=tSKhqzVD3KeAEDT7Yb57upMl+6/288IqLMqy8/jJe6E=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDHkV/yPVvmRWRXhBuzM/0xv1bPGkpQRacv+i
 2MT7u2eSGmJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgx5AAKCRBgAj/E00kg
 ciJDD/0VEhuAV+bDbrKwqyA8y2sHyxEIiKk81sKUe4vM7FbC0V4QqDCYfVHzOMEuyZVflV766/6
 S6vEa8ZD3HcnSQ5EEJyaoQHI4AWrtj8iEOgd7cDYukKUrgjnC1pwt8yV4jLm5PR1pgRp7GOG8F4
 8Hzbl+2KqfvSLgCxcvDxAxJkvTJibA/tVWjVPfx7hv2DGO8n3XZBdsLR19Pn8NKsSITAFgkWVnL
 f53My4u9I036YWYd1DP2qQbd9J/64Ch3upWp2OAB1tghuzWv2ApaFCi858olGacsfgdWXPPKV1c
 dr243VhDcIs62Fi+J9mdzN+DBd8UP+e/VsPlO8sxbSzH+BWzf9FNVrkHf865w1VCV/shF/mpwPH
 U1BhREIgkis8ydLxdYqedZZZq5XxWtBSmw5XrRzMTZpZTRp94AkJoCyrqUNmUg9EzMH9mVX4cmu
 +9O0nS137dVcd1AkMWi/mqQEez6maaz6xzv59HOzypcM7gpgdl4xSL1wlk7fHtJQ0ejKh1Ek76k
 NCpeX0qxXyYkYM8jtQNn0wSimbeYVSAwbB0GvG7iX0ZM71VdE174SOa5smjQWLmRLUrAsZj0/yV
 y0n7s5fR9UtAENlsHBxS5H5ACtaY/UdF9OZQGt2gIR/Lr1WFlnKo5BSUoZc+TpSF/xZMMeylUbi
 IL5GVfGQkKiPDiQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

struct power_supply_battery_info stores the temperature limits parsed
from simple-battery ("alert-celsius", "ambient-celsius" and
"operating-range-celsius") in degrees Celsius.
The power supply class ABI, however, defines all POWER_SUPPLY_PROP_TEMP*
properties in tenths of a degree Celsius.

The core serves these properties directly from the battery info when a
driver does not implement them itself (e.g. max1720x for TEMP_MAX or
TEMP_ALERT_MAX). The values are passed through unconverted, so with:

  operating-range-celsius = <0 55>;

userspace reads temp_max = 55, i.e. 5.5 °C, instead of 550.

Convert from 1 °C to 0.1 °C in power_supply_battery_info_get_prop() for
all six temperature properties. struct power_supply_battery_info keeps
using degrees Celsius, so drivers consuming the fields directly are
unaffected.

Fixes: 27a2195efa8d ("power: supply: core: auto-exposure of simple-battery data")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 drivers/power/supply/power_supply_core.c | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/drivers/power/supply/power_supply_core.c b/drivers/power/supply/power_supply_core.c
index 4e8657f06bd03..5f454ec6fbba3 100644
--- a/drivers/power/supply/power_supply_core.c
+++ b/drivers/power/supply/power_supply_core.c
@@ -1103,32 +1103,32 @@ int power_supply_battery_info_get_prop(struct power_supply_battery_info *info,
 		return 0;
 	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_CURRENT_MAX:
 		val->intval = info->constant_charge_current_max_ua;
 		return 0;
 	case POWER_SUPPLY_PROP_CONSTANT_CHARGE_VOLTAGE_MAX:
 		val->intval = info->constant_charge_voltage_max_uv;
 		return 0;
 	case POWER_SUPPLY_PROP_TEMP_AMBIENT_ALERT_MIN:
-		val->intval = info->temp_ambient_alert_min;
+		val->intval = info->temp_ambient_alert_min * 10;
 		return 0;
 	case POWER_SUPPLY_PROP_TEMP_AMBIENT_ALERT_MAX:
-		val->intval = info->temp_ambient_alert_max;
+		val->intval = info->temp_ambient_alert_max * 10;
 		return 0;
 	case POWER_SUPPLY_PROP_TEMP_ALERT_MIN:
-		val->intval = info->temp_alert_min;
+		val->intval = info->temp_alert_min * 10;
 		return 0;
 	case POWER_SUPPLY_PROP_TEMP_ALERT_MAX:
-		val->intval = info->temp_alert_max;
+		val->intval = info->temp_alert_max * 10;
 		return 0;
 	case POWER_SUPPLY_PROP_TEMP_MIN:
-		val->intval = info->temp_min;
+		val->intval = info->temp_min * 10;
 		return 0;
 	case POWER_SUPPLY_PROP_TEMP_MAX:
-		val->intval = info->temp_max;
+		val->intval = info->temp_max * 10;
 		return 0;
 	default:
 		return -EINVAL;
 	}
 }
 EXPORT_SYMBOL_GPL(power_supply_battery_info_get_prop);
 
 /**

-- 
2.55.0

