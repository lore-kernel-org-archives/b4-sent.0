From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:12 -0800
Subject: [PATCH 06/10] video: rockchip: rk_vop: Support UCLASS_VIDEO_BRIDGE
 encoders
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-6-5752d3cc0ed1@gmail.com>
References: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
In-Reply-To: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Lukasz Majewski <lukma@nabladev.com>, Quentin Schulz <u-boot@0leil.net>, 
 Tom Rini <trini@konsulko.com>, Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Johan Jonker <jbx6244@gmail.com>, 
 Alper Nebi Yasak <alpernebiyasak@gmail.com>, 
 =?utf-8?q?J=C3=A9r=C3=A9mie_Dautheribes_=28Schneider_Electric=29?= <jeremie.dautheribes@bootlin.com>, 
 Marek Vasut <marex@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Peter Robinson <pbrobinson@gmail.com>, Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=6007;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=oq0UVHXoXoWFrtHccVze84ZlYeji0ppH8ugUsKPTRcY=;
 b=Y5/G6iNaSePpQ5xKGOO8mWwvh/iPm+u22lRT7pGlaQIl/JJUZ+0c+oChF1q8h0Z9MiQRAGjG2
 fMWNm/HQrBTDioep4Xr2GDRDEJGCPn6l+oNvcv7xw8JW+ooGaEwkYSA
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rk_vop only drives UCLASS_DISPLAY encoders. The RK3399 MIPI DSI driver,
dw_mipi_dsi_rockchip, is a UCLASS_VIDEO_BRIDGE device, so it cannot be
used.

If no display device matches the remote endpoint, look for a video
bridge instead, and:

- probe and attach it, then read the panel timings from it
- enable it with video_bridge_set_backlight(), as stm32_ltdc does
- skip it if it is already active, since both VOPs have an endpoint to
  each encoder

The RK3399 GRF selects which VOP feeds each DSI controller and defaults
to VOPB, so add dw_mipi_dsi_rockchip_select_vop() and call it for MIPI
bridges.

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 drivers/video/rockchip/dw_mipi_dsi_rockchip.c | 11 ++++
 drivers/video/rockchip/rk_vop.c               | 73 ++++++++++++++++++++-------
 drivers/video/rockchip/rk_vop.h               |  8 +++
 3 files changed, 73 insertions(+), 19 deletions(-)

diff --git a/drivers/video/rockchip/dw_mipi_dsi_rockchip.c b/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
index 32fc5617b0b..f7ad21215c5 100644
--- a/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
+++ b/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
@@ -33,6 +33,8 @@
 #include <asm/arch-rockchip/clock.h>
 #include <asm/arch-rockchip/hardware.h>
 
+#include "rk_vop.h"
+
 /*
  * DSI wrapper registers & bit definitions
  * Note: registers are named as in the Reference Manual
@@ -793,6 +795,15 @@ static int dw_mipi_dsi_rockchip_get_display_timing(struct udevice *dev,
 	return ret;
 }
 
+void dw_mipi_dsi_rockchip_select_vop(struct udevice *dev, int vop_id)
+{
+	struct dw_rockchip_dsi_priv *dsi = dev_get_priv(dev);
+
+	if (dsi->cdata->lcdsel_grf_reg)
+		writel(vop_id ? dsi->cdata->lcdsel_lit : dsi->cdata->lcdsel_big,
+		       dsi->grf + dsi->cdata->lcdsel_grf_reg);
+}
+
 static void dw_mipi_dsi_rockchip_config(struct dw_rockchip_dsi_priv *dsi)
 {
 	if (dsi->cdata->lanecfg1_grf_reg)
diff --git a/drivers/video/rockchip/rk_vop.c b/drivers/video/rockchip/rk_vop.c
index 17dfe62c9da..c7211f49e6a 100644
--- a/drivers/video/rockchip/rk_vop.c
+++ b/drivers/video/rockchip/rk_vop.c
@@ -14,6 +14,7 @@
 #include <reset.h>
 #include <syscon.h>
 #include <video.h>
+#include <video_bridge.h>
 #include <asm/global_data.h>
 #include <asm/gpio.h>
 #include <asm/io.h>
@@ -249,6 +250,7 @@ static int rk_display_init(struct udevice *dev, ulong fbbase, ofnode ep_node)
 	int vop_id, remote_vop_id;
 	struct display_timing timing;
 	struct udevice *disp;
+	struct udevice *bridge = NULL;
 	int ret;
 	u32 remote_phandle;
 	struct display_plat *disp_uc_plat;
@@ -301,6 +303,12 @@ static int rk_display_init(struct udevice *dev, ulong fbbase, ofnode ep_node)
 		uclass_find_device_by_ofnode(UCLASS_DISPLAY, remote, &disp);
 		if (disp)
 			break;
+		if (IS_ENABLED(CONFIG_VIDEO_BRIDGE)) {
+			uclass_find_device_by_ofnode(UCLASS_VIDEO_BRIDGE,
+						     remote, &bridge);
+			if (bridge)
+				break;
+		}
 	};
 	compat = ofnode_get_property(remote, "compatible", NULL);
 	if (!compat) {
@@ -326,27 +334,51 @@ static int rk_display_init(struct udevice *dev, ulong fbbase, ofnode ep_node)
 	}
 	debug("vop_id=%d\n", vop_id);
 
-	disp_uc_plat = dev_get_uclass_plat(disp);
-	debug("Found device '%s', disp_uc_priv=%p\n", disp->name, disp_uc_plat);
-	if (display_in_use(disp)) {
-		debug("   - device in use\n");
-		return -EBUSY;
-	}
+	if (disp) {
+		disp_uc_plat = dev_get_uclass_plat(disp);
+		debug("Found device '%s', disp_uc_priv=%p\n", disp->name,
+		      disp_uc_plat);
+		if (display_in_use(disp)) {
+			debug("   - device in use\n");
+			return -EBUSY;
+		}
 
-	disp_uc_plat->source_id = remote_vop_id;
-	disp_uc_plat->src_dev = dev;
+		disp_uc_plat->source_id = remote_vop_id;
+		disp_uc_plat->src_dev = dev;
 
-	ret = device_probe(disp);
-	if (ret) {
-		debug("%s: device '%s' display won't probe (ret=%d)\n",
-		      __func__, dev->name, ret);
-		return ret;
-	}
+		ret = device_probe(disp);
+		if (ret) {
+			debug("%s: device '%s' display won't probe (ret=%d)\n",
+			      __func__, dev->name, ret);
+			return ret;
+		}
 
-	ret = display_read_timing(disp, &timing);
-	if (ret) {
-		debug("%s: Failed to read timings\n", __func__);
-		return ret;
+		ret = display_read_timing(disp, &timing);
+		if (ret) {
+			debug("%s: Failed to read timings\n", __func__);
+			return ret;
+		}
+	} else {
+		if (device_active(bridge)) {
+			debug("   - bridge in use\n");
+			return -EBUSY;
+		}
+
+		ret = device_probe(bridge);
+		if (ret)
+			return ret;
+
+		if (IS_ENABLED(CONFIG_DISPLAY_ROCKCHIP_DW_MIPI) &&
+		    vop_id == VOP_MODE_MIPI)
+			dw_mipi_dsi_rockchip_select_vop(bridge, remote_vop_id);
+
+		ret = video_bridge_attach(bridge);
+		if (ret)
+			return ret;
+
+		ret = video_bridge_get_display_timing(bridge, &timing);
+		if (ret)
+			return ret;
 	}
 
 	ret = clk_get_by_index(dev, 1, &clk);
@@ -383,7 +415,10 @@ static int rk_display_init(struct udevice *dev, ulong fbbase, ofnode ep_node)
 
 	rkvop_enable(dev, fbbase, 1 << l2bpp, &timing, &dclk_rst);
 
-	ret = display_enable(disp, 1 << l2bpp, &timing);
+	if (disp)
+		ret = display_enable(disp, 1 << l2bpp, &timing);
+	else
+		ret = video_bridge_set_backlight(bridge, 80);
 	if (ret)
 		return ret;
 
diff --git a/drivers/video/rockchip/rk_vop.h b/drivers/video/rockchip/rk_vop.h
index eba68d87c4b..5c163ded21b 100644
--- a/drivers/video/rockchip/rk_vop.h
+++ b/drivers/video/rockchip/rk_vop.h
@@ -67,4 +67,12 @@ int rk_vop_bind(struct udevice *dev);
 void rk_vop_probe_regulators(struct udevice *dev,
 			     const char * const *names, int cnt);
 
+/**
+ * dw_mipi_dsi_rockchip_select_vop() - select the VOP feeding a MIPI DSI bridge
+ *
+ * @dev:	dw-mipi-dsi-rockchip video bridge device
+ * @vop_id:	remote endpoint id of the VOP (0 = VOPB, 1 = VOPL)
+ */
+void dw_mipi_dsi_rockchip_select_vop(struct udevice *dev, int vop_id);
+
 #endif

-- 
2.56.1

