From: Alexander Sowarka <alexander.sowarka@linaro.org>
Date: Thu, 10 Dec 2026 12:57:49 -0300
Subject: [PATCH 2/2] usb: misc: onboard_usb_dev: Add JMicron JMS581 bridge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-add-jms581-dev-v1-2-26c6d085c2b0@linaro.org>
References: <20261210-add-jms581-dev-v1-0-26c6d085c2b0@linaro.org>
In-Reply-To: <20261210-add-jms581-dev-v1-0-26c6d085c2b0@linaro.org>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Matthias Kaehlcke <mka@chromium.org>
Cc: linux-usb@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Alexander Sowarka <alexander.sowarka@linaro.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796918289; l=3111;
 i=alexander.sowarka@linaro.org; s=20261210; h=from:subject:message-id;
 bh=L3a/G7VE43DwnE4FrqfjEuIdoU8D31r82vw8aHWo2hU=;
 b=Y1rBtxdiRdZPXW3SHqK7pwFkK6+4sPzZlO+XtzVxm1+cEZjlMSURA01+9MsX+cfclPEAhQq1n
 AuNV94GpSAMBiEFkWLMP4C1xTbkER0qodyMqCRg5QKEu/T8m39nlH8y
X-Developer-Key: i=alexander.sowarka@linaro.org; a=ed25519;
 pk=oSYh11wid4qEzMbs6O8yuMq1qKM1+nALtONn8UHAEbA=
X-Endpoint-Received: by B4 Relay for alexander.sowarka@linaro.org/20261210 with auth_id=1826
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for the JMicron JMS581 USB 3.2 Gen2x1 to SD /SD Express /
SDUC bridge (VID 0x152d, PID 0x0581).

On boards where the bridge's reset line is controlled by a SoC GPIO,
releasing reset before the upstream USB host/hub is running causes
intermittent late enumeration and READ failures (ILLEGAL REQUEST / LBA
OUT OF RANGE). Managing the device with onboard_usb_dev ensures reset
is released only after the upstream hub is probed.

No public datasheet specifies the reset pulse width, but 10 ms has been
tested reliably at both boot and runtime reset.

Signed-off-by: Alexander Sowarka <alexander.sowarka@linaro.org>
---
 drivers/usb/misc/onboard_usb_dev.c | 2 ++
 drivers/usb/misc/onboard_usb_dev.h | 8 ++++++++
 2 files changed, 10 insertions(+)

diff --git a/drivers/usb/misc/onboard_usb_dev.c b/drivers/usb/misc/onboard_usb_dev.c
index c39b9c7de78d..a848cff4c8b2 100644
--- a/drivers/usb/misc/onboard_usb_dev.c
+++ b/drivers/usb/misc/onboard_usb_dev.c
@@ -583,6 +583,7 @@ static struct platform_driver onboard_dev_driver = {
 #define VENDOR_ID_CORECHIPS	0x3431
 #define VENDOR_ID_CYPRESS	0x04b4
 #define VENDOR_ID_GENESYS	0x05e3
+#define VENDOR_ID_JMICRON	0x152d
 #define VENDOR_ID_MICROCHIP	0x0424
 #define VENDOR_ID_PARADE	0x1da0
 #define VENDOR_ID_PROLIFIC	0x067b
@@ -687,6 +688,7 @@ static const struct usb_device_id onboard_dev_id_table[] = {
 	{ USB_DEVICE(VENDOR_ID_GENESYS, 0x0625) }, /* Genesys Logic GL3590 USB 3.2 HUB */
 	{ USB_DEVICE(VENDOR_ID_GENESYS, 0x0629) }, /* Genesys Logic GL3525 USB 3.2 HUB */
 	{ USB_DEVICE(VENDOR_ID_GENESYS, 0x0630) }, /* Genesys Logic GL3525 USB 2.0 HUB */
+	{ USB_DEVICE(VENDOR_ID_JMICRON, 0x0581) }, /* JMicron JMS581 USB storage bridge */
 	{ USB_DEVICE(VENDOR_ID_MICROCHIP, 0x2412) }, /* USB2412 USB 2.0 HUB */
 	{ USB_DEVICE(VENDOR_ID_MICROCHIP, 0x2422) }, /* USB2422 USB 2.0 HUB */
 	{ USB_DEVICE(VENDOR_ID_MICROCHIP, 0x2514) }, /* USB2514B USB 2.0 HUB */
diff --git a/drivers/usb/misc/onboard_usb_dev.h b/drivers/usb/misc/onboard_usb_dev.h
index ab99bf28649e..d08f1778647f 100644
--- a/drivers/usb/misc/onboard_usb_dev.h
+++ b/drivers/usb/misc/onboard_usb_dev.h
@@ -142,6 +142,13 @@ static const struct onboard_dev_pdata usb_a_conn_data = {
 	.supply_names = { "vbus" },
 };
 
+static const struct onboard_dev_pdata jmicron_jms581_data = {
+	.reset_us = 10000,
+	.num_supplies = 1,
+	.supply_names = { "vdd" },
+	.is_hub = false,
+};
+
 static const struct onboard_dev_pdata vialab_vl817_data = {
 	.reset_us = 10,
 	.num_supplies = 1,
@@ -208,6 +215,7 @@ static const struct of_device_id onboard_dev_match[] = {
 	{ .compatible = "usbbda,5411", .data = &realtek_rts5411_data, },
 	{ .compatible = "usbbda,414", .data = &realtek_rts5411_data, },
 	{ .compatible = "usbbda,5414", .data = &realtek_rts5411_data, },
+	{ .compatible = "usb152d,581", .data = &jmicron_jms581_data, },
 	{ .compatible = "usb1a40,0101", .data = &vialab_vl817_data, },
 	{ .compatible = "usb1a86,8091", .data = &wch_ch334_data, },
 	{ .compatible = "usb1da0,5511", .data = &parade_ps5511_data, },

-- 
2.56.1

