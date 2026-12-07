From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
Date: Mon, 07 Dec 2026 13:39:30 +0100
Subject: [PATCH v8 10/10] mfd: axp20x: Add the AXP192 power key cell
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-axp192-v8-10-26fc6a4890b4@gmail.com>
References: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
In-Reply-To: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, Andy Shevchenko <andy@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Lee Jones <lee@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, linux-input@vger.kernel.org, mfd@lists.linux.dev, 
 Aidan MacDonald <aidanmacdonald.0x0@gmail.com>, 
 Alex Bee <knaerzche@gmail.com>, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796647162; l=1490;
 i=r4nd3l8888@gmail.com; s=20261206; h=from:subject:message-id;
 bh=NZefMWe4d2AUW9bBG0f5XrUcyOJeMcgTQF/liKfZ/TA=;
 b=3/LUi6XmdSfT/nqocHZptOXm/XRQUSias6Dte96qvNnXA1kzJUFuxRmI/ImYoeOfqOOE9UaOV
 qsk2dX8NJk8DZ8bkwTJ9S1gL6KNoIfygUXAIUfyMhOp/5eDvT9ApmD9
X-Developer-Key: i=r4nd3l8888@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for r4nd3l8888@gmail.com/20261206 with auth_id=1775
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Register the power key for the AXP192. It only has short and long press
interrupts, which are passed to the axp192-pek variant of the
axp20x-pek driver under the usual PEK_DBF/PEK_DBR names.

Signed-off-by: Molnár Máté <r4nd3l8888@gmail.com>
---
 drivers/mfd/axp20x.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/mfd/axp20x.c b/drivers/mfd/axp20x.c
index 4d770e718..f9bf06ddb 100644
--- a/drivers/mfd/axp20x.c
+++ b/drivers/mfd/axp20x.c
@@ -363,6 +363,12 @@ static const struct resource axp288_fuel_gauge_resources[] = {
 	DEFINE_RES_IRQ(AXP288_IRQ_WL1),
 };
 
+/* The AXP192 has no PEK edge interrupts, only short and long press events */
+static const struct resource axp192_pek_resources[] = {
+	DEFINE_RES_IRQ_NAMED(AXP192_IRQ_PEK_LONG, "PEK_DBR"),
+	DEFINE_RES_IRQ_NAMED(AXP192_IRQ_PEK_SHORT, "PEK_DBF"),
+};
+
 static const struct resource axp313a_pek_resources[] = {
 	DEFINE_RES_IRQ_NAMED(AXP313A_IRQ_PEK_RIS_EDGE, "PEK_DBR"),
 	DEFINE_RES_IRQ_NAMED(AXP313A_IRQ_PEK_FAL_EDGE, "PEK_DBF"),
@@ -956,6 +962,10 @@ static const struct mfd_cell axp192_cells[] = {
 		.of_compatible	= "x-powers,axp192-usb-power-supply",
 		.num_resources	= ARRAY_SIZE(axp192_usb_power_supply_resources),
 		.resources	= axp192_usb_power_supply_resources,
+	}, {
+		.name		= "axp192-pek",
+		.num_resources	= ARRAY_SIZE(axp192_pek_resources),
+		.resources	= axp192_pek_resources,
 	},
 	{	.name		= "axp20x-regulator" },
 };

-- 
2.43.0

