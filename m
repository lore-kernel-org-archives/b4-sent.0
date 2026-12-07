From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
Date: Mon, 07 Dec 2026 13:39:29 +0100
Subject: [PATCH v8 09/10] Input: axp20x-pek: Add AXP192 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-axp192-v8-9-26fc6a4890b4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796647162; l=3591;
 i=r4nd3l8888@gmail.com; s=20261206; h=from:subject:message-id;
 bh=izcHx37Gw+1LAUKwsshqNIu1t+ixc9AHz+Xuk5CWeV0=;
 b=FNGQ4GmJuR+bm6GzSWUINkyNJoK3aqj/b86e5ZNoK2k1P53McbZyE7JFuadgXbufItHVy1TVe
 B0x8iZpjPd0B9tQQ7YK9kSKSzpnAkecQcbvDZb892FlnCGadh/dpamd
X-Developer-Key: i=r4nd3l8888@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for r4nd3l8888@gmail.com/20261206 with auth_id=1775
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AXP192 has no rising/falling edge interrupts for the power key.
It only raises short-press and long-press events, after the key has
been released. Add an axp192-pek variant that reports each of those as
a complete press, so userspace sees a normal KEY_POWER press/release.

The AXP192 also encodes the power-on time differently: 128, 512, 1000
and 2000 ms, so give it its own startup time table.

Set the variant info before the input device is registered, as the
interrupt handler now uses it.

Signed-off-by: Molnár Máté <r4nd3l8888@gmail.com>
---
 drivers/input/misc/axp20x-pek.c | 36 ++++++++++++++++++++++++++++++++++--
 1 file changed, 34 insertions(+), 2 deletions(-)

diff --git a/drivers/input/misc/axp20x-pek.c b/drivers/input/misc/axp20x-pek.c
index a02cdabcf..0a53d4ce8 100644
--- a/drivers/input/misc/axp20x-pek.c
+++ b/drivers/input/misc/axp20x-pek.c
@@ -35,6 +35,11 @@ struct axp20x_info {
 	unsigned int startup_mask;
 	const struct axp20x_time *shutdown_time;
 	unsigned int shutdown_mask;
+	/*
+	 * The PMIC only reports short and long presses after the button is
+	 * released, not the edges, so each event is a complete press.
+	 */
+	bool press_events_only;
 };
 
 struct axp20x_pek {
@@ -57,6 +62,13 @@ static const struct axp20x_time startup_time[] = {
 	{ .time = 2000, .idx = 3 },
 };
 
+static const struct axp20x_time axp192_startup_time[] = {
+	{ .time = 128,  .idx = 0 },
+	{ .time = 512,  .idx = 1 },
+	{ .time = 1000, .idx = 2 },
+	{ .time = 2000, .idx = 3 },
+};
+
 static const struct axp20x_time axp221_startup_time[] = {
 	{ .time = 128,  .idx = 0 },
 	{ .time = 1000, .idx = 1 },
@@ -78,6 +90,14 @@ static const struct axp20x_info axp20x_info = {
 	.shutdown_mask = AXP20X_PEK_SHUTDOWN_MASK,
 };
 
+static const struct axp20x_info axp192_info = {
+	.startup_time = axp192_startup_time,
+	.startup_mask = AXP20X_PEK_STARTUP_MASK,
+	.shutdown_time = shutdown_time,
+	.shutdown_mask = AXP20X_PEK_SHUTDOWN_MASK,
+	.press_events_only = true,
+};
+
 static const struct axp20x_info axp221_info = {
 	.startup_time = axp221_startup_time,
 	.startup_mask = AXP20X_PEK_STARTUP_MASK,
@@ -200,6 +220,15 @@ static irqreturn_t axp20x_pek_irq(int irq, void *pwr)
 	struct input_dev *idev = pwr;
 	struct axp20x_pek *axp20x_pek = input_get_drvdata(idev);
 
+	if (axp20x_pek->info->press_events_only) {
+		input_report_key(idev, KEY_POWER, true);
+		input_sync(idev);
+		input_report_key(idev, KEY_POWER, false);
+		input_sync(idev);
+
+		return IRQ_HANDLED;
+	}
+
 	/*
 	 * The power-button is connected to ground so a falling edge (dbf)
 	 * means it is pressed.
@@ -311,6 +340,7 @@ static int axp20x_pek_probe(struct platform_device *pdev)
 		return -ENOMEM;
 
 	axp20x_pek->axp20x = dev_get_drvdata(pdev->dev.parent);
+	axp20x_pek->info = (struct axp20x_info *)match->driver_data;
 
 	if (axp20x_pek_should_register_input(axp20x_pek)) {
 		error = axp20x_pek_probe_input_device(axp20x_pek, pdev);
@@ -318,8 +348,6 @@ static int axp20x_pek_probe(struct platform_device *pdev)
 			return error;
 	}
 
-	axp20x_pek->info = (struct axp20x_info *)match->driver_data;
-
 	platform_set_drvdata(pdev, axp20x_pek);
 
 	return 0;
@@ -393,6 +421,10 @@ static const struct platform_device_id axp_pek_id_match[] = {
 		.name = "axp20x-pek",
 		.driver_data = (kernel_ulong_t)&axp20x_info,
 	},
+	{
+		.name = "axp192-pek",
+		.driver_data = (kernel_ulong_t)&axp192_info,
+	},
 	{
 		.name = "axp221-pek",
 		.driver_data = (kernel_ulong_t)&axp221_info,

-- 
2.43.0

