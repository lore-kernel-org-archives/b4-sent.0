From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:28:51 +0000
Subject: [PATCH v2 3/6] power: supply: max17042_battery: Report the Age
 register as state_of_health
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-max17042-v2-3-56e1d576995b@enser.io>
References: <20261224-b4-max17042-v2-0-56e1d576995b@enser.io>
In-Reply-To: <20261224-b4-max17042-v2-0-56e1d576995b@enser.io>
To: Sebastian Reichel <sre@kernel.org>
Cc: Hans de Goede <hansg@kernel.org>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Sebastian Krzyszkowiak <sebastian.krzyszkowiak@puri.sm>, 
 Purism Kernel Team <kernel@puri.sm>, Rob Herring <robh@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Andr=C3=A9_Draszik?= <andre.draszik@linaro.org>, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082930; l=2735;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=P1yG223Rt8AAdPeAXwKKbz9rQtpF5SWOWD9jOr5FWLU=;
 b=4C9ysXKl5TA0QA1v3z9uMfxxmgMx5Wy1BZ+XDuIc8ElGnF4Q8nuPJoE3z3Yxk1e5JpAbPJT5c
 2mKJc+F9o7iCb+gawOeOCfr8ldJzm6jHS9XC/p9n/TAKKYlr2/7kAeE
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Age register (0x07) holds the gauge's estimate of cell health:
FullCapNom as a percentage of DesignCap, 1/256 % per LSB. The driver
does not expose it, and userspace cannot derive it: charge_full is
FullCAP, which is compensated for temperature and load and can exceed
the design capacity.

On a Samsung Galaxy Tab S7+ (MAX77705 gauge, handled as a MAX17047), Age
read 0x5eba (94.73 %) and FullCapNom/DesignCap was 8892/9385 mAh
(94.75 %). The vendor firmware reported 94 % health. charge_full /
charge_full_design was 101.7 %.

Report Age in whole percent as POWER_SUPPLY_PROP_STATE_OF_HEALTH,
clamped to 100: the ABI range is 0 to 100, and a new cell's learned
FullCapNom can exceed DesignCap. A gauge without current sensing runs
in voltage-only mode, where FullCapNom is not learned, so it does not
get the property: it goes at the end of the array with the two
current properties, which the no-current-sense descriptor leaves out.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/power/supply/max17042_battery.c | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/power/supply/max17042_battery.c b/drivers/power/supply/max17042_battery.c
index 9217942eb59d..6c7f53dc31fc 100644
--- a/drivers/power/supply/max17042_battery.c
+++ b/drivers/power/supply/max17042_battery.c
@@ -123,7 +123,8 @@ static enum power_supply_property max17042_battery_props[] = {
 	POWER_SUPPLY_PROP_SCOPE,
 	POWER_SUPPLY_PROP_TIME_TO_EMPTY_NOW,
 	POWER_SUPPLY_PROP_TIME_TO_FULL_NOW,
-	// these two have to be at the end on the list
+	// these three need current sensing and have to be at the end on the list
+	POWER_SUPPLY_PROP_STATE_OF_HEALTH,
 	POWER_SUPPLY_PROP_CURRENT_NOW,
 	POWER_SUPPLY_PROP_CURRENT_AVG,
 };
@@ -392,6 +393,14 @@ static int max17042_get_property(struct power_supply *psy,
 		do_div(data64, chip->r_sns);
 		val->intval = data64;
 		break;
+	case POWER_SUPPLY_PROP_STATE_OF_HEALTH:
+		/* Age is a percentage, 1/256 % per LSB. */
+		ret = regmap_read(map, MAX17042_Age, &data);
+		if (ret < 0)
+			return ret;
+
+		val->intval = min(data >> 8, 100U);
+		break;
 	case POWER_SUPPLY_PROP_CHARGE_NOW:
 		ret = regmap_read(map, MAX17042_RepCap, &data);
 		if (ret < 0)
@@ -1440,7 +1449,7 @@ static const struct power_supply_desc max17042_no_current_sense_psy_desc = {
 	.property_is_writeable	= max17042_property_is_writeable,
 	.init		= max17042_init_battery,
 	.properties	= max17042_battery_props,
-	.num_properties	= ARRAY_SIZE(max17042_battery_props) - 2,
+	.num_properties	= ARRAY_SIZE(max17042_battery_props) - 3,
 };
 
 static int max17042_probe(struct i2c_client *client, struct device *dev, int irq,

-- 
2.56.1

