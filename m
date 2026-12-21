From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:26 +0000
Subject: [PATCH 2/5] power: supply: max17042_battery: Report cycle_count in
 full cycles
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-max17042-v1-2-90ae61a26cc5@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839314; l=1577;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=CKdKw5E4tctdziWKgoiXqh0paCB7wygD/V8MAL9/e+w=;
 b=Cs8C7OTB5qu4awe6t7NrXXp+TY2iLUcbarI6FlzTECVNE7kQmi1LQXsKj+EHnJxKcDlAW3ZA9
 TqTQCYopaVXBHbuXkF9N1bBtQgGBnTdp8HW4BuGeBpfvCZ8voF/I9RV
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Cycles register (0x17) counts in percent of a full cycle: one full
charge plus one full discharge adds 100 (1 % per LSB in the MAX17042
and MAX17047 datasheets). The driver reports the raw register, but the
cycle_count ABI is in whole cycles, so userspace reads a count 100
times too high.

On a Samsung Galaxy Tab S7+ (MAX77705 gauge, handled as a MAX17047),
the register rose from 30 to 89 between 2026-11-02 and 2026-11-05, one
LSB for every 2 % the state of charge moved. Over the same time, the
gauge's own current, integrated, came to about 0.65 cycles of the
9385 mAh design capacity.

Report the register divided by 100. A pack with less than one full
cycle reads 0.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/power/supply/max17042_battery.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/power/supply/max17042_battery.c b/drivers/power/supply/max17042_battery.c
index 71f2e82833fb..3acf09b3e298 100644
--- a/drivers/power/supply/max17042_battery.c
+++ b/drivers/power/supply/max17042_battery.c
@@ -310,7 +310,8 @@ static int max17042_get_property(struct power_supply *psy,
 		if (ret < 0)
 			return ret;
 
-		val->intval = data;
+		/* Cycles counts in percent of a full cycle. */
+		val->intval = data / 100;
 		break;
 	case POWER_SUPPLY_PROP_VOLTAGE_MAX:
 		ret = regmap_read(map, MAX17042_MinMaxVolt, &data);

-- 
2.56.1

