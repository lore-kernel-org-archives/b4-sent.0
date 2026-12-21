From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:27 +0000
Subject: [PATCH 3/5] power: supply: max17042_battery: Report the Age
 register as state_of_health
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-max17042-v1-3-90ae61a26cc5@enser.io>
References: <20261221-b4-max17042-v1-0-90ae61a26cc5@enser.io>
In-Reply-To: <20261221-b4-max17042-v1-0-90ae61a26cc5@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839314; l=2083;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=EIq5UQvzaPKsv3HgjEpOAqTWbkMO9YLFevva1Pct6Z4=;
 b=Y5/nvvI9KHqIEoXTeQFIeyQ1uCwlHfvBPgADBVH5k50/XEKk5XWAAR9hsPQAp05hGRzdmcUsy
 SJVnDjavUFnAldtDDnbfdo1xwbWAlPBUrwcqK5KeVH8oX03wakC4EDB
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

Report Age in whole percent as POWER_SUPPLY_PROP_STATE_OF_HEALTH. List
it before the current properties, which must stay last in the array for
gauges without current sensing.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/power/supply/max17042_battery.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/power/supply/max17042_battery.c b/drivers/power/supply/max17042_battery.c
index 3acf09b3e298..fd67fcd2b6e2 100644
--- a/drivers/power/supply/max17042_battery.c
+++ b/drivers/power/supply/max17042_battery.c
@@ -111,6 +111,7 @@ static enum power_supply_property max17042_battery_props[] = {
 	POWER_SUPPLY_PROP_CAPACITY,
 	POWER_SUPPLY_PROP_CHARGE_FULL_DESIGN,
 	POWER_SUPPLY_PROP_CHARGE_FULL,
+	POWER_SUPPLY_PROP_STATE_OF_HEALTH,
 	POWER_SUPPLY_PROP_CHARGE_NOW,
 	POWER_SUPPLY_PROP_CHARGE_COUNTER,
 	POWER_SUPPLY_PROP_CHARGE_TERM_CURRENT,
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
+		val->intval = data >> 8;
+		break;
 	case POWER_SUPPLY_PROP_CHARGE_NOW:
 		ret = regmap_read(map, MAX17042_RepCap, &data);
 		if (ret < 0)

-- 
2.56.1

