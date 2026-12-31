From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 31 Dec 2026 20:23:10 +0100
Subject: [PATCH v3 05/14] video: rockchip: dw_mipi_dsi: add a
 UCLASS_DISPLAY adapter for rk_vop
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-pinephone-pro-defconfig-v3-5-6695bcd44f80@protonmail.com>
References: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
In-Reply-To: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Simon Glass <sjg@chromium.org>, 
 Philipp Tomsich <philipp.tomsich@vrull.eu>, 
 Kever Yang <kever.yang@rock-chips.com>, 
 Quentin Schulz <quentin.schulz@cherry.de>, 
 Peter Robinson <pbrobinson@gmail.com>, Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, Ondrej Jirman <megi@xff.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 David Heidelberg <david@ixit.cz>, Rudraksha Gupta <guptarud@gmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798744990; l=3146;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=SInD2z2HwPFdGtPmeA6zOg/UW9O1NoYHS5kEejfTviY=;
 b=IKZjU9XaRjjiAYRV5YuQIYoV636MYmXcQjChw9+hAknlQQZik2xhSiBXlSX/sEhu/LBPr4KgV
 A457JZSce+ACDSV9+Q+8+2DN/VF8behRPAIUzvA8IquM0DJUf/EUwNS
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rk_vop.c only looks for its encoder in UCLASS_DISPLAY and knows
nothing about UCLASS_VIDEO_BRIDGE. Bind a thin display device on the
DSI node that forwards read_timing to the panel and enable to the
bridge. Enable goes through video_bridge_set_backlight() so that
dsi_host_enable() also runs and the controller leaves command mode.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/video/rockchip/dw_mipi_dsi_rockchip.c | 67 +++++++++++++++++++++++++++
 1 file changed, 67 insertions(+)

diff --git a/drivers/video/rockchip/dw_mipi_dsi_rockchip.c b/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
index 49835587aaf..9d0dda86726 100644
--- a/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
+++ b/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
@@ -10,6 +10,7 @@
 #define LOG_CATEGORY UCLASS_VIDEO_BRIDGE
 
 #include <clk.h>
+#include <display.h>
 #include <dm.h>
 #include <div64.h>
 #include <dsi_host.h>
@@ -798,6 +799,18 @@ static int dw_mipi_dsi_rockchip_bind(struct udevice *dev)
 		return ret;
 	}
 
+	/*
+	 * Bind a thin UCLASS_DISPLAY adapter at the same node so legacy
+	 * rk_vop.c can drive this bridge without either side needing to
+	 * know about the other's op table.
+	 */
+	ret = device_bind_driver_to_node(dev, "dw-mipi-dsi-rockchip-display",
+					 "display", dev_ofnode(dev), NULL);
+	if (ret) {
+		dev_err(dev, "failed to bind display shim to node\n");
+		return ret;
+	}
+
 	return dm_scan_fdt_dev(dev);
 }
 
@@ -997,3 +1010,57 @@ U_BOOT_DRIVER(dw_mipi_dsi_rockchip) = {
 	.ops			= &dw_mipi_dsi_rockchip_ops,
 	.priv_auto		= sizeof(struct dw_rockchip_dsi_priv),
 };
+
+/*
+ * Forwards the two ops rk_vop.c actually calls (read_timing, enable) onto
+ * the real UCLASS_VIDEO_BRIDGE bridge and its UCLASS_PANEL child, which is
+ * where this hardware's own panel.c-based driver (e.g. himax-hx8394.c)
+ * already does the real work
+ */
+static int dw_mipi_dsi_rockchip_display_read_timing(struct udevice *dev,
+						    struct display_timing *timing)
+{
+	struct udevice *panel;
+	int ret;
+
+	ret = uclass_first_device_err(UCLASS_PANEL, &panel);
+	if (ret)
+		return ret;
+
+	ret = panel_get_display_timing(panel, timing);
+	if (ret)
+		ret = ofnode_decode_display_timing(dev_ofnode(panel), 0, timing);
+
+	return ret;
+}
+
+static int dw_mipi_dsi_rockchip_display_enable(struct udevice *dev,
+					       int panel_bpp,
+					       const struct display_timing *timing)
+{
+	struct udevice *bridge;
+	int ret;
+
+	ret = uclass_first_device_err(UCLASS_VIDEO_BRIDGE, &bridge);
+	if (ret)
+		return ret;
+
+	ret = video_bridge_attach(bridge);
+	if (ret)
+		return ret;
+
+	ret = video_bridge_set_backlight(bridge, 100);
+
+	return ret;
+}
+
+static const struct dm_display_ops dw_mipi_dsi_rockchip_display_ops = {
+	.read_timing	= dw_mipi_dsi_rockchip_display_read_timing,
+	.enable		= dw_mipi_dsi_rockchip_display_enable,
+};
+
+U_BOOT_DRIVER(dw_mipi_dsi_rockchip_display) = {
+	.name			= "dw-mipi-dsi-rockchip-display",
+	.id			= UCLASS_DISPLAY,
+	.ops			= &dw_mipi_dsi_rockchip_display_ops,
+};

-- 
2.56.1

