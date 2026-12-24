From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:28:49 +0000
Subject: [PATCH v2 1/6] power: supply: max17042_battery: Treat a missing
 platform IRQ as no IRQ
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-max17042-v2-1-56e1d576995b@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082930; l=1857;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=lv1ElXry4FWpIFr5LEK1bQhBr/aSLOPEVRRiMi+v8FE=;
 b=fpNtHYgTA8Tf7q8+b1KzGVg40AUTOmGXRfiqpMJ36vycLBtcxzH5F4PJSGOrOsN7mlBW/+/pu
 zJEyolVyC1iDxVx7ppAzOLxABJz2Vx7eOaML8zV4/Npqhe52zZChwok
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

Use platform_get_irq_optional() and treat -ENXIO, which it returns
when there is no interrupt, as no interrupt. Any other error is a real
failure and fails the probe.

Fixes: 0cd4f1f77ad4 ("power: supply: max17042: add platform driver variant")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
 drivers/power/supply/max17042_battery.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/power/supply/max17042_battery.c b/drivers/power/supply/max17042_battery.c
index e965659cd49a..7104b61a53aa 100644
--- a/drivers/power/supply/max17042_battery.c
+++ b/drivers/power/supply/max17042_battery.c
@@ -1608,7 +1608,11 @@ static int max17042_platform_probe(struct platform_device *pdev)
 	device_set_of_node_from_dev(dev, dev->parent);
 
 	id = platform_get_device_id(pdev);
-	irq = platform_get_irq(pdev, 0);
+	irq = platform_get_irq_optional(pdev, 0);
+	if (irq == -ENXIO)
+		irq = 0;
+	else if (irq < 0)
+		return dev_err_probe(dev, irq, "failed to get the IRQ\n");
 
 	return max17042_probe(i2c, dev, irq, id->driver_data);
 }

-- 
2.56.1

