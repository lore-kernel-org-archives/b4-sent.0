From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:25 +0000
Subject: [PATCH 1/5] power: supply: max17042_battery: Treat a missing
 platform IRQ as no IRQ
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-max17042-v1-1-90ae61a26cc5@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839314; l=1877;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=hddf7EaffwGTxYthczzneX+ZnT3vBSJa7XgoCImgyq4=;
 b=BwyAg3byaFN8U3faAvdSRfBVrNakqU1pOen3yO+7USKl0fs/G4uqxS6peuxcSbzjWAy1VWqjy
 3WC3MIq9OtFBZkZIReHIgWiBRRry+FaywsJN6Uw3v45aPAoMijNoYll
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The platform driver serves gauges that a multi-function device registers
as a cell, such as the MAX77705's. Such a cell may have no interrupt,
and max17042_probe() supports that: irq 0 means "no ALRT interrupt".
But max17042_platform_probe() uses platform_get_irq(), which logs an
error and returns -ENXIO when there is no interrupt, and
max17042_probe() then passes that negative number to
devm_request_threaded_irq():

  max17042 max77705-battery.0.auto: error -ENXIO: IRQ index 0 not found
  max17042 max77705-battery.0.auto: Failed to get IRQ

This happens on a Samsung Galaxy Tab S7+, whose MAX77705 gauge is
registered by simple-mfd-i2c without an interrupt. The gauge then works
without alerts, as it should, after two misleading errors.

Use platform_get_irq_optional(). Pass a probe deferral on, and treat any
other error as no interrupt, as the I2C probe path does for a client
without one.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/power/supply/max17042_battery.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/power/supply/max17042_battery.c b/drivers/power/supply/max17042_battery.c
index e965659cd49a..71f2e82833fb 100644
--- a/drivers/power/supply/max17042_battery.c
+++ b/drivers/power/supply/max17042_battery.c
@@ -1608,7 +1608,11 @@ static int max17042_platform_probe(struct platform_device *pdev)
 	device_set_of_node_from_dev(dev, dev->parent);
 
 	id = platform_get_device_id(pdev);
-	irq = platform_get_irq(pdev, 0);
+	irq = platform_get_irq_optional(pdev, 0);
+	if (irq == -EPROBE_DEFER)
+		return irq;
+	if (irq < 0)
+		irq = 0;
 
 	return max17042_probe(i2c, dev, irq, id->driver_data);
 }

-- 
2.56.1

