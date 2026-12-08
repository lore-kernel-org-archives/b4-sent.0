From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 17:35:50 +0100
Subject: [PATCH 5/5] power: supply: max1720x: use FullCapRep register for
 CHARGE_FULL
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-max1720x-fixes-v1-5-8fd6760bc8dd@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2771; i=david@ixit.cz;
 h=from:subject:message-id; bh=Smo1RZnLZch2Y7ncV3qgtsWqo9hxD1MLK8f7lRQN8Pg=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDHkflb+AQdloIwP4EVsFGnjgcIJFMBGiuA/7
 2/nVmLdSmOJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgx5AAKCRBgAj/E00kg
 cnWlD/44w15Qs22ELvZF9ivterV8v5rJwmR+K7fApEGoLFhaZB/1Vf78o0S7D1vZjspvg5q9p4B
 dNt8xbyBX8z72CVo74eHF2kXv+LAXIeoRZLdLqeuY4b39TJMEStVtJ0YufEJCQb0nHyd1xj56f7
 jpBg3jVmBMnh/gIrtF1TkkCG1mh6XcTqrf6YUbxzk2VN3AMyFfxTGmYaQS11IEKFCb94ZByWlFU
 d3aPIJUvWVZe1+AWKKI4upex+P/dPNFQ8XpZPbU86b8NYmQ9nmKT6TzlaDs4u6lJj89IAe9mlhj
 A9mCJiQWw4LwepNT3yTxNTdJG99njrMfAt0MgPVpiMHFQDdpxc3HML6IqZWtZIjma1EQZkHheQZ
 hY0O3GjdnsfU0dbSbe2/tsFdVJ3kjPj3VI//026bUOjM8rvW/z1qxrrs7W4lmILCljVL2IvEdnd
 +aUVxrxLCnaGLJpfnn59e9IIOjtUUlmiU84vfPAf5IyQasBocKNgD1LCztUSvm/PViwbThV9Wsi
 MfnFXK6n6GWjor2jU8aSD+Ms6VsOMTILB839dga/5r8RKF9gCncf4snJNNY7F5rRGRKawervtLR
 GTp9lrGsHPofhMxFT9U9VoeZsS5LPl4q9mN0iXqRiJV77fHIuuUR06g1GszhkCOmjRWufLvm4BJ
 XpQKQeBwW42QQgA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver reports remaining capacity from RepCap (0x05) and state of
charge from RepSOC (0x06), but currently reads CHARGE_FULL from
FullCap (0x10).

Per the MAX17201/MAX17205 datasheet, FullCap (0x10) holds the
instantaneous empty-compensated full capacity, whereas FullCapRep
(0x35) is the reported full capacity paired with RepCap and RepSOC
(RepSOC = RepCap / FullCapRep * 100%). Reading FullCap (0x10) allows
CHARGE_AVG (RepCap) to exceed CHARGE_FULL under varying load or
temperature.

Read FullCapRep (0x35) for POWER_SUPPLY_PROP_CHARGE_FULL so reported
remaining capacity, full capacity, and SOC remain consistent.

Fixes: dc90aa3a72e6 ("power: supply: max1720x: add charge full property")
Cc: stable@vger.kernel.org
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 drivers/power/supply/max1720x_battery.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/power/supply/max1720x_battery.c b/drivers/power/supply/max1720x_battery.c
index 0e4bb44de1039..a76c6642f5291 100644
--- a/drivers/power/supply/max1720x_battery.c
+++ b/drivers/power/supply/max1720x_battery.c
@@ -48,16 +48,17 @@
 #define MAX172XX_DESIGN_CAP		0x18	/* Design capacity */
 #define MAX172XX_AVG_VCELL		0x19
 #define MAX172XX_TTF			0x20	/* Time to full */
 #define MAX172XX_DEV_NAME		0x21	/* Device name */
 #define MAX172XX_DEV_NAME_TYPE_MASK	GENMASK(3, 0)
 #define MAX172XX_DEV_NAME_TYPE_MAX17201	BIT(0)
 #define MAX172XX_DEV_NAME_TYPE_MAX17205	(BIT(0) | BIT(2))
 #define MAX172XX_QR_TABLE10		0x22
+#define MAX172XX_FULL_CAP_REP		0x35	/* Reported full capacity */
 #define MAX172XX_BATT			0xDA	/* Battery voltage */
 #define MAX172XX_ATAVCAP		0xDF
 
 static const char *const max1720x_manufacturer = "Maxim Integrated";
 static const char *const max17201_model = "MAX17201";
 static const char *const max17205_model = "MAX17205";
 
 struct max1720x_device_info {
@@ -427,17 +428,19 @@ static int max1720x_battery_get_property(struct power_supply *psy,
 		break;
 	case POWER_SUPPLY_PROP_CURRENT_AVG:
 		ret = regmap_read(info->regmap, MAX172XX_AVG_CURRENT, &reg_val);
 		if (ret < 0)
 			return ret;
 		val->intval = max172xx_current_to_ps(reg_val, info);
 		break;
 	case POWER_SUPPLY_PROP_CHARGE_FULL:
-		ret = regmap_read(info->regmap, MAX172XX_FULL_CAP, &reg_val);
+		ret = regmap_read(info->regmap, MAX172XX_FULL_CAP_REP, &reg_val);
+		if (ret < 0)
+			return ret;
 		val->intval = max172xx_capacity_to_ps(reg_val, info);
 		break;
 	case POWER_SUPPLY_PROP_MODEL_NAME:
 		ret = regmap_read(info->regmap, MAX172XX_DEV_NAME, &reg_val);
 		if (ret)
 			return ret;
 		reg_val = FIELD_GET(MAX172XX_DEV_NAME_TYPE_MASK, reg_val);
 		if (reg_val == MAX172XX_DEV_NAME_TYPE_MAX17201)

-- 
2.55.0

