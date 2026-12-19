From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sat, 19 Dec 2026 17:45:27 +0700
Subject: [PATCH 2/2] usb: misc: onboard_usb_dev: Add the NVIDIA SHIELD
 Portable controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-shield-portable-controller-v1-2-3cd2ef619009@gmail.com>
References: <20261219-shield-portable-controller-v1-0-3cd2ef619009@gmail.com>
In-Reply-To: <20261219-shield-portable-controller-v1-0-3cd2ef619009@gmail.com>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>, 
 Matthias Kaehlcke <mka@chromium.org>
Cc: linux-tegra@vger.kernel.org, linux-usb@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797677125; l=2708;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=tPe783q2D0CJbCe+j6G6StlyzfSELTaiwg8OpJ226bY=;
 b=lwXS6T7cJeI0MMt7m/5+L6iBu27ndt9Qi7bhYOT5w12/CCvptdKg2yLqWP1ySOViRsqgpeKCw
 Jo1tud2vrArCOl5bTPRJSQNc/F3ocGHF9a020A4OXWi26yk10SgmNQw
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The controller of the NVIDIA SHIELD Portable (0955:7203) can lock up and
then stays off the bus across reboots, as nothing ever toggles its reset
line. Add it with the 310 us reset pulse the downstream kernel uses. It
has no supply to switch.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 drivers/usb/misc/onboard_usb_dev.c | 2 ++
 drivers/usb/misc/onboard_usb_dev.h | 7 +++++++
 2 files changed, 9 insertions(+)

diff --git a/drivers/usb/misc/onboard_usb_dev.c b/drivers/usb/misc/onboard_usb_dev.c
index 20ae3fbbf6f9..7e142e9486ed 100644
--- a/drivers/usb/misc/onboard_usb_dev.c
+++ b/drivers/usb/misc/onboard_usb_dev.c
@@ -585,6 +585,7 @@ static struct platform_driver onboard_dev_driver = {
 #define VENDOR_ID_GENESYS	0x05e3
 #define VENDOR_ID_JMICRON	0x152d
 #define VENDOR_ID_MICROCHIP	0x0424
+#define VENDOR_ID_NVIDIA	0x0955
 #define VENDOR_ID_PARADE	0x1da0
 #define VENDOR_ID_PROLIFIC	0x067b
 #define VENDOR_ID_REALTEK	0x0bda
@@ -697,6 +698,7 @@ static const struct usb_device_id onboard_dev_id_table[] = {
 	{ USB_DEVICE(VENDOR_ID_MICROCHIP, 0x2744) }, /* USB5744 USB 2.0 HUB */
 	{ USB_DEVICE(VENDOR_ID_MICROCHIP, 0x4604) }, /* USB4604 HSIC HUB */
 	{ USB_DEVICE(VENDOR_ID_MICROCHIP, 0x5744) }, /* USB5744 USB 3.0 HUB */
+	{ USB_DEVICE(VENDOR_ID_NVIDIA, 0x7203) }, /* NVIDIA SHIELD Portable Controller */
 	{ USB_DEVICE(VENDOR_ID_PARADE, 0x5511) }, /* PS5511 USB 3.2 */
 	{ USB_DEVICE(VENDOR_ID_PARADE, 0x55a1) }, /* PS5511 USB 2.0 */
 	{ USB_DEVICE(VENDOR_ID_PROLIFIC, 0x2775) }, /* PL2775 USB 3.0 SATA bridge */
diff --git a/drivers/usb/misc/onboard_usb_dev.h b/drivers/usb/misc/onboard_usb_dev.h
index d08f1778647f..cab5a569bcb2 100644
--- a/drivers/usb/misc/onboard_usb_dev.h
+++ b/drivers/usb/misc/onboard_usb_dev.h
@@ -137,6 +137,12 @@ static const struct onboard_dev_pdata genesys_gl3590_data = {
 	.is_hub = true,
 };
 
+static const struct onboard_dev_pdata nvidia_usb7203_data = {
+	.reset_us = 310,
+	.num_supplies = 0,
+	.is_hub = false,
+};
+
 static const struct onboard_dev_pdata usb_a_conn_data = {
 	.num_supplies = 1,
 	.supply_names = { "vbus" },
@@ -209,6 +215,7 @@ static const struct of_device_id onboard_dev_match[] = {
 	{ .compatible = "usb5e3,629", .data = &genesys_gl852g_data, },
 	{ .compatible = "usb5e3,630", .data = &genesys_gl852g_data, },
 	{ .compatible = "usb67b,2775", .data = &prolific_pl2775_data, },
+	{ .compatible = "usb955,7203", .data = &nvidia_usb7203_data, },
 	{ .compatible = "usbb95,1790", .data = &asix_ax88179_data, },
 	{ .compatible = "usbbda,179", .data = &realtek_rtl8188etv_data, },
 	{ .compatible = "usbbda,411", .data = &realtek_rts5411_data, },

-- 
2.56.1

