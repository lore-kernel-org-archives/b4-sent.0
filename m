From: Samuel Fritz <samuel@sfritz.at>
Date: Tue, 29 Dec 2026 10:20:23 +0100
Subject: [PATCH v2] leds: mlxreg: Return LED_ON from brightness get
 callback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-mlxreg-max-brightness-v2-1-aa88d3cb534b@sfritz.at>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MUQrCMAwG4KuE/3mBNerAXkV8qC52AVclESmM3
 V3wO8C3IdRNA5k2uH4t7NWQSQbCfSmtKtuMTJBRpiRy4vXZXSuvpfPNrS6fphGcpkM56jymc0k
 YCG/Xh/X/e7nu+w9lLCY8ZwAAAA==
X-Change-ID: 20261225-mlxreg-max-brightness-163a4ed019a1
To: Vadim Pasternak <vadimp@nvidia.com>, Lee Jones <lee@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Griffin Kroah-Hartman <griffin@kroah.com>, 
 Jacek Anaszewski <jacek.anaszewski@gmail.com>
Cc: linux-leds@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Samuel Fritz <samuel@sfritz.at>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798536050; l=1531;
 i=samuel@sfritz.at; s=20261228; h=from:subject:message-id;
 bh=Uu7v56dj8ya5iEsKt1m8vXo0T+WreM253FDe6WLNo+E=;
 b=r9sPGlRc6yJdxuxVFla4WSB7QOuy7HYCahDJu7VXCz1nhRBo7wL28zjZwUBjDrDDMBvxC9e4J
 0bvQboolFYYCRgm05itlIMYQHcqbagtqEXM4+Wz2MqiswYGwjNR7M5J
X-Developer-Key: i=samuel@sfritz.at; a=ed25519;
 pk=Epozph06g9TvQJcra/Mt8uDDwDO8QQ3UJCM2psJ4ons=
X-Endpoint-Received: by B4 Relay for samuel@sfritz.at/20261228 with auth_id=2035
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver sets max_brightness to LED_ON, but mlxreg_led_get_hw()
returns LED_FULL when the LED is lit. Reading the brightness therefore
reports 255, which exceeds max_brightness.

Return LED_ON instead.

Fixes: 386570d76f2f ("leds: add driver for support Mellanox regmap LEDs for BMC and x86 platform")
Signed-off-by: Samuel Fritz <samuel@sfritz.at>
---
Tested in a VM with a test module providing a fake platform device
(register kept in RAM): without the patch brightness reads back 255
while max_brightness is 1, with the patch it reads 1.

v2: v1 was meant as a test mail to myself but reached the lists by
mistake, and it was mangled by my mail setup. Please ignore v1.
Link to v1: https://lore.kernel.org/r/20261228-mlxreg-max-brightness-v1-1-57da77cc886d@sfritz.at
---
 drivers/leds/leds-mlxreg.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/leds/leds-mlxreg.c b/drivers/leds/leds-mlxreg.c
index e428531f4ac5..665f11e3deb8 100644
--- a/drivers/leds/leds-mlxreg.c
+++ b/drivers/leds/leds-mlxreg.c
@@ -125,7 +125,7 @@ mlxreg_led_get_hw(struct mlxreg_led_data *led_data)
 		 data->bit) : ror32(regval, data->bit + 4);
 	if (regval >= led_data->base_color &&
 	    regval <= (led_data->base_color + MLXREG_LED_OFFSET_BLINK_6HZ))
-		return LED_FULL;
+		return LED_ON;
 
 	return LED_OFF;
 }

---
base-commit: 811324a0480318c72c662f66b2f895998ded4be7
change-id: 20261225-mlxreg-max-brightness-163a4ed019a1

Best regards,
-- 
Samuel Fritz <samuel@sfritz.at>

