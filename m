From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Tue, 29 Dec 2026 18:14:26 +0200
Subject: [PATCH v2 01/10] drm/bridge: pass the connector to the HPD enable
 and disable callbacks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-drm-msm-bridge-connectors-v2-1-24c961ad07cc@oss.qualcomm.com>
References: <20261229-drm-msm-bridge-connectors-v2-0-24c961ad07cc@oss.qualcomm.com>
In-Reply-To: <20261229-drm-msm-bridge-connectors-v2-0-24c961ad07cc@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Andrzej Hajda <andrzej.hajda@intel.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jonas Karlman <jonas@kwiboo.se>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>
Cc: Phong LE <ple@baylibre.com>, Francesco Dolcini <francesco@dolcini.it>, 
 Russell King <linux@armlinux.org.uk>, 
 Douglas Anderson <dianders@chromium.org>, 
 Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, linux-arm-msm@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, platform-driver-x86@vger.kernel.org, 
 linux-rockchip@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=25201;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=epo5j+bwcPuf1xqBKgKAHdM3i/G4ZrLDUwdxB9yZ7l4=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrM9xt8BhmOv5qwsN9bxpaE2zYLt8khlvQGEGJZ
 5DiwMoX5GWJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCazPcbQAKCRCLPIo+Aiko
 1Yo+B/9Lqadjq/ivPstMmGhL9EIZ2Vkhd10Pavk1tDO2DUyVSEJu/ncCSRktgrRV9eqkWjbWye6
 ZgLgjTtjBgRk22l9f5vpp9u8fk8K3mE01Imm3OVPX6FEp0hJvVsj4bSlw50ISVJxvAcedkjol6A
 ra0y9stXLuKBBscFPfMqISdE3fAocgen/72jIhpc0AesFR/PSyMPpgIswaPLJIXlC1cBN6BDIi3
 aP/KJuH8nG/Pq0gjlqZOlKs6eLHQUEOUn/v6V8I+c54Xq9eEV/Q7fBsXwiGGkHfr6xcYxfP3vHN
 aCK4wJ7G29XHyP61p5a5POkqVeSL+N9M4kREvTujXghFfuGc
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The .detect, .edid_read and .hpd_notify bridge callbacks get the
connector they act for, but .hpd_enable and .hpd_disable don't, although
their callers have it: drm_bridge_connector passes its connector only as
the opaque data of the HPD callback, and the bridges which create their
own connector call drm_bridge_hpd_enable() for it. A bridge which needs
the connector state while (re)configuring the hot plug detection, such
as the sink type for the msm HDMI controller, has to keep its own
pointer to the connector.

Pass the connector to drm_bridge_hpd_enable() and drm_bridge_hpd_disable()
and on to the callbacks. The Cadence MHDP driver also calls its own
.hpd_enable to unmask the SW event interrupt once the firmware is ready
and the bridge is attached, where no connector is at hand. Move that
into a helper called from those places and from .hpd_enable.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/gpu/drm/bridge/analogix/anx7625.c           |  4 ++--
 drivers/gpu/drm/bridge/cadence/cdns-mhdp8546-core.c | 19 +++++++++++--------
 drivers/gpu/drm/bridge/chrontel-ch7033.c            |  6 +++---
 drivers/gpu/drm/bridge/display-connector.c          |  5 +++--
 drivers/gpu/drm/bridge/ite-it66121.c                |  4 ++--
 drivers/gpu/drm/bridge/lontium-lt8912b.c            |  5 +++--
 drivers/gpu/drm/bridge/lontium-lt9611.c             |  2 +-
 drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c        |  6 ++++--
 drivers/gpu/drm/bridge/tda998x_drv.c                |  4 ++--
 drivers/gpu/drm/bridge/ti-sn65dsi86.c               |  4 ++--
 drivers/gpu/drm/bridge/ti-tfp410.c                  |  6 +++---
 drivers/gpu/drm/bridge/ti-tpd12s015.c               |  4 ++--
 drivers/gpu/drm/display/drm_bridge_connector.c      |  4 ++--
 drivers/gpu/drm/drm_bridge.c                        | 10 +++++++---
 drivers/gpu/drm/mediatek/mtk_hdmi_v2.c              |  4 ++--
 drivers/gpu/drm/msm/dp/dp_display.c                 |  6 ++++--
 drivers/gpu/drm/msm/dp/dp_drm.h                     |  6 ++++--
 drivers/gpu/drm/msm/hdmi/hdmi.h                     |  6 ++++--
 drivers/gpu/drm/msm/hdmi/hdmi_hpd.c                 |  6 ++++--
 drivers/platform/arm64/acer-aspire1-ec.c            |  2 +-
 include/drm/drm_bridge.h                            | 13 ++++++++++---
 21 files changed, 76 insertions(+), 50 deletions(-)

diff --git a/drivers/gpu/drm/bridge/analogix/anx7625.c b/drivers/gpu/drm/bridge/analogix/anx7625.c
index c3af88e14f8b..5c1478f7ae98 100644
--- a/drivers/gpu/drm/bridge/analogix/anx7625.c
+++ b/drivers/gpu/drm/bridge/analogix/anx7625.c
@@ -2653,7 +2653,7 @@ static const struct drm_edid *anx7625_bridge_edid_read(struct drm_bridge *bridge
 	return anx7625_edid_read(ctx);
 }
 
-static void anx7625_bridge_hpd_enable(struct drm_bridge *bridge)
+static void anx7625_bridge_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct anx7625_data *ctx = bridge_to_anx7625(bridge);
 	struct device *dev = ctx->dev;
@@ -2661,7 +2661,7 @@ static void anx7625_bridge_hpd_enable(struct drm_bridge *bridge)
 	pm_runtime_get_sync(dev);
 }
 
-static void anx7625_bridge_hpd_disable(struct drm_bridge *bridge)
+static void anx7625_bridge_hpd_disable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct anx7625_data *ctx = bridge_to_anx7625(bridge);
 	struct device *dev = ctx->dev;
diff --git a/drivers/gpu/drm/bridge/cadence/cdns-mhdp8546-core.c b/drivers/gpu/drm/bridge/cadence/cdns-mhdp8546-core.c
index f47717bd1079..162d63f2adc9 100644
--- a/drivers/gpu/drm/bridge/cadence/cdns-mhdp8546-core.c
+++ b/drivers/gpu/drm/bridge/cadence/cdns-mhdp8546-core.c
@@ -53,18 +53,22 @@
 #include "cdns-mhdp8546-hdcp.h"
 #include "cdns-mhdp8546-j721e.h"
 
-static void cdns_mhdp_bridge_hpd_enable(struct drm_bridge *bridge)
+static void cdns_mhdp_unmask_sw_events(struct cdns_mhdp_device *mhdp)
 {
-	struct cdns_mhdp_device *mhdp = bridge_to_mhdp(bridge);
-
-	/* Enable SW event interrupts */
 	if (mhdp->bridge_attached)
 		writel(readl(mhdp->regs + CDNS_APB_INT_MASK) &
 		       ~CDNS_APB_INT_MASK_SW_EVENT_INT,
 		       mhdp->regs + CDNS_APB_INT_MASK);
 }
 
-static void cdns_mhdp_bridge_hpd_disable(struct drm_bridge *bridge)
+static void cdns_mhdp_bridge_hpd_enable(struct drm_bridge *bridge,
+					struct drm_connector *connector)
+{
+	cdns_mhdp_unmask_sw_events(bridge_to_mhdp(bridge));
+}
+
+static void cdns_mhdp_bridge_hpd_disable(struct drm_bridge *bridge,
+					 struct drm_connector *connector)
 {
 	struct cdns_mhdp_device *mhdp = bridge_to_mhdp(bridge);
 
@@ -698,7 +702,7 @@ static int cdns_mhdp_fw_activate(const struct firmware *fw,
 	 * MHDP_HW_STOPPED happens only due to driver removal when
 	 * bridge should already be detached.
 	 */
-	cdns_mhdp_bridge_hpd_enable(&mhdp->bridge);
+	cdns_mhdp_unmask_sw_events(mhdp);
 
 	spin_unlock(&mhdp->start_lock);
 
@@ -1523,9 +1527,8 @@ static int cdns_mhdp_attach(struct drm_bridge *bridge,
 
 	spin_unlock(&mhdp->start_lock);
 
-	/* Enable SW event interrupts */
 	if (hw_ready)
-		cdns_mhdp_bridge_hpd_enable(bridge);
+		cdns_mhdp_unmask_sw_events(mhdp);
 
 	return 0;
 aux_unregister:
diff --git a/drivers/gpu/drm/bridge/chrontel-ch7033.c b/drivers/gpu/drm/bridge/chrontel-ch7033.c
index 3d48b42c38a0..de8b1675a299 100644
--- a/drivers/gpu/drm/bridge/chrontel-ch7033.c
+++ b/drivers/gpu/drm/bridge/chrontel-ch7033.c
@@ -290,8 +290,8 @@ static int ch7033_bridge_attach(struct drm_bridge *bridge,
 	}
 
 	if (priv->bridge.next_bridge->ops & DRM_BRIDGE_OP_HPD) {
-		drm_bridge_hpd_enable(priv->bridge.next_bridge, ch7033_hpd_event,
-				      priv);
+		drm_bridge_hpd_enable(priv->bridge.next_bridge, &priv->connector,
+				      ch7033_hpd_event, priv);
 	}
 
 	drm_connector_helper_add(connector,
@@ -313,7 +313,7 @@ static void ch7033_bridge_detach(struct drm_bridge *bridge)
 	struct ch7033_priv *priv = bridge_to_ch7033_priv(bridge);
 
 	if (priv->bridge.next_bridge->ops & DRM_BRIDGE_OP_HPD)
-		drm_bridge_hpd_disable(priv->bridge.next_bridge);
+		drm_bridge_hpd_disable(priv->bridge.next_bridge, &priv->connector);
 	drm_connector_cleanup(&priv->connector);
 }
 
diff --git a/drivers/gpu/drm/bridge/display-connector.c b/drivers/gpu/drm/bridge/display-connector.c
index eb3412ec30a0..7396f5fb3ebb 100644
--- a/drivers/gpu/drm/bridge/display-connector.c
+++ b/drivers/gpu/drm/bridge/display-connector.c
@@ -97,7 +97,7 @@ display_connector_bridge_detect(struct drm_bridge *bridge, struct drm_connector
 	return display_connector_detect(bridge);
 }
 
-static void display_connector_hpd_enable(struct drm_bridge *bridge)
+static void display_connector_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct display_connector *conn = to_display_connector(bridge);
 
@@ -107,7 +107,8 @@ static void display_connector_hpd_enable(struct drm_bridge *bridge)
 		schedule_work(&conn->hpd_work);
 }
 
-static void display_connector_hpd_disable(struct drm_bridge *bridge)
+static void display_connector_hpd_disable(struct drm_bridge *bridge,
+					  struct drm_connector *connector)
 {
 	struct display_connector *conn = to_display_connector(bridge);
 
diff --git a/drivers/gpu/drm/bridge/ite-it66121.c b/drivers/gpu/drm/bridge/ite-it66121.c
index 5cbb06238ead..3de42e9b23c9 100644
--- a/drivers/gpu/drm/bridge/ite-it66121.c
+++ b/drivers/gpu/drm/bridge/ite-it66121.c
@@ -841,7 +841,7 @@ it66121_bridge_detect(struct drm_bridge *bridge, struct drm_connector *connector
 					  : connector_status_disconnected;
 }
 
-static void it66121_bridge_hpd_enable(struct drm_bridge *bridge)
+static void it66121_bridge_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct it66121_ctx *ctx = container_of(bridge, struct it66121_ctx, bridge);
 	int ret;
@@ -851,7 +851,7 @@ static void it66121_bridge_hpd_enable(struct drm_bridge *bridge)
 		dev_err(ctx->dev, "failed to enable HPD IRQ\n");
 }
 
-static void it66121_bridge_hpd_disable(struct drm_bridge *bridge)
+static void it66121_bridge_hpd_disable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct it66121_ctx *ctx = container_of(bridge, struct it66121_ctx, bridge);
 	int ret;
diff --git a/drivers/gpu/drm/bridge/lontium-lt8912b.c b/drivers/gpu/drm/bridge/lontium-lt8912b.c
index a4d05dcba9e0..0192ceb8fdb6 100644
--- a/drivers/gpu/drm/bridge/lontium-lt8912b.c
+++ b/drivers/gpu/drm/bridge/lontium-lt8912b.c
@@ -521,7 +521,8 @@ static int lt8912_bridge_connector_init(struct drm_bridge *bridge)
 	struct drm_connector *connector = &lt->connector;
 
 	if (lt->bridge.next_bridge->ops & DRM_BRIDGE_OP_HPD) {
-		drm_bridge_hpd_enable(lt->bridge.next_bridge, lt8912_bridge_hpd_cb, lt);
+		drm_bridge_hpd_enable(lt->bridge.next_bridge, connector,
+				      lt8912_bridge_hpd_cb, lt);
 		connector->polled = DRM_CONNECTOR_POLL_HPD;
 	} else {
 		connector->polled = DRM_CONNECTOR_POLL_CONNECT |
@@ -587,7 +588,7 @@ static void lt8912_bridge_detach(struct drm_bridge *bridge)
 	lt8912_hard_power_off(lt);
 
 	if (lt->connector.dev && lt->bridge.next_bridge->ops & DRM_BRIDGE_OP_HPD)
-		drm_bridge_hpd_disable(lt->bridge.next_bridge);
+		drm_bridge_hpd_disable(lt->bridge.next_bridge, &lt->connector);
 }
 
 static enum drm_mode_status
diff --git a/drivers/gpu/drm/bridge/lontium-lt9611.c b/drivers/gpu/drm/bridge/lontium-lt9611.c
index 619ee6e95c51..2f402cbb5281 100644
--- a/drivers/gpu/drm/bridge/lontium-lt9611.c
+++ b/drivers/gpu/drm/bridge/lontium-lt9611.c
@@ -818,7 +818,7 @@ static const struct drm_edid *lt9611_bridge_edid_read(struct drm_bridge *bridge,
 	return drm_edid_read_custom(connector, lt9611_get_edid_block, lt9611);
 }
 
-static void lt9611_bridge_hpd_enable(struct drm_bridge *bridge)
+static void lt9611_bridge_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct lt9611 *lt9611 = bridge_to_lt9611(bridge);
 
diff --git a/drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c b/drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c
index 984220928836..b8797c13bc8e 100644
--- a/drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c
+++ b/drivers/gpu/drm/bridge/synopsys/dw-hdmi-qp.c
@@ -1008,7 +1008,8 @@ static int dw_hdmi_qp_cec_transmit(struct drm_bridge *bridge, u8 attempts,
 #define dw_hdmi_qp_cec_transmit NULL
 #endif /* CONFIG_DRM_DW_HDMI_QP_CEC */
 
-static void dw_hdmi_qp_bridge_hpd_enable(struct drm_bridge *bridge)
+static void dw_hdmi_qp_bridge_hpd_enable(struct drm_bridge *bridge,
+					 struct drm_connector *connector)
 {
 	struct dw_hdmi_qp *hdmi = bridge->driver_private;
 
@@ -1016,7 +1017,8 @@ static void dw_hdmi_qp_bridge_hpd_enable(struct drm_bridge *bridge)
 		hdmi->phy.ops->enable_hpd(hdmi, hdmi->phy.data);
 }
 
-static void dw_hdmi_qp_bridge_hpd_disable(struct drm_bridge *bridge)
+static void dw_hdmi_qp_bridge_hpd_disable(struct drm_bridge *bridge,
+					  struct drm_connector *connector)
 {
 	struct dw_hdmi_qp *hdmi = bridge->driver_private;
 
diff --git a/drivers/gpu/drm/bridge/tda998x_drv.c b/drivers/gpu/drm/bridge/tda998x_drv.c
index 54ef526a1133..592730e5738e 100644
--- a/drivers/gpu/drm/bridge/tda998x_drv.c
+++ b/drivers/gpu/drm/bridge/tda998x_drv.c
@@ -1731,14 +1731,14 @@ tda998x_bridge_detect(struct drm_bridge *bridge,
 	return tda998x_conn_detect(priv);
 }
 
-static void tda998x_bridge_hpd_enable(struct drm_bridge *bridge)
+static void tda998x_bridge_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct tda998x_priv *priv = bridge_to_tda998x_priv(bridge);
 
 	cec_write(priv, REG_CEC_RXSHPDINTENA, CEC_RXSHPDLEV_HPD);
 }
 
-static void tda998x_bridge_hpd_disable(struct drm_bridge *bridge)
+static void tda998x_bridge_hpd_disable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct tda998x_priv *priv = bridge_to_tda998x_priv(bridge);
 
diff --git a/drivers/gpu/drm/bridge/ti-sn65dsi86.c b/drivers/gpu/drm/bridge/ti-sn65dsi86.c
index 3d11024bbcc1..3d2e51437c8f 100644
--- a/drivers/gpu/drm/bridge/ti-sn65dsi86.c
+++ b/drivers/gpu/drm/bridge/ti-sn65dsi86.c
@@ -1246,7 +1246,7 @@ static void ti_sn65dsi86_debugfs_init(struct drm_bridge *bridge, struct dentry *
 	debugfs_create_file("status", 0600, debugfs, pdata, &status_fops);
 }
 
-static void ti_sn_bridge_hpd_enable(struct drm_bridge *bridge)
+static void ti_sn_bridge_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct ti_sn65dsi86 *pdata = bridge_to_ti_sn65dsi86(bridge);
 	const struct i2c_client *client = to_i2c_client(pdata->dev);
@@ -1272,7 +1272,7 @@ static void ti_sn_bridge_hpd_enable(struct drm_bridge *bridge)
 	}
 }
 
-static void ti_sn_bridge_hpd_disable(struct drm_bridge *bridge)
+static void ti_sn_bridge_hpd_disable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct ti_sn65dsi86 *pdata = bridge_to_ti_sn65dsi86(bridge);
 	const struct i2c_client *client = to_i2c_client(pdata->dev);
diff --git a/drivers/gpu/drm/bridge/ti-tfp410.c b/drivers/gpu/drm/bridge/ti-tfp410.c
index 64a3d64e1f7b..055637eb34ce 100644
--- a/drivers/gpu/drm/bridge/ti-tfp410.c
+++ b/drivers/gpu/drm/bridge/ti-tfp410.c
@@ -140,8 +140,8 @@ static int tfp410_attach(struct drm_bridge *bridge,
 
 	if (dvi->bridge.next_bridge->ops & DRM_BRIDGE_OP_HPD) {
 		INIT_DELAYED_WORK(&dvi->hpd_work, tfp410_hpd_work_func);
-		drm_bridge_hpd_enable(dvi->bridge.next_bridge, tfp410_hpd_callback,
-				      dvi);
+		drm_bridge_hpd_enable(dvi->bridge.next_bridge, &dvi->connector,
+				      tfp410_hpd_callback, dvi);
 	}
 
 	drm_connector_helper_add(&dvi->connector,
@@ -169,7 +169,7 @@ static void tfp410_detach(struct drm_bridge *bridge)
 	struct tfp410 *dvi = drm_bridge_to_tfp410(bridge);
 
 	if (dvi->connector.dev && dvi->bridge.next_bridge->ops & DRM_BRIDGE_OP_HPD) {
-		drm_bridge_hpd_disable(dvi->bridge.next_bridge);
+		drm_bridge_hpd_disable(dvi->bridge.next_bridge, &dvi->connector);
 		cancel_delayed_work_sync(&dvi->hpd_work);
 	}
 }
diff --git a/drivers/gpu/drm/bridge/ti-tpd12s015.c b/drivers/gpu/drm/bridge/ti-tpd12s015.c
index e7b172ab7f55..a3cf98c30112 100644
--- a/drivers/gpu/drm/bridge/ti-tpd12s015.c
+++ b/drivers/gpu/drm/bridge/ti-tpd12s015.c
@@ -82,14 +82,14 @@ tpd12s015_bridge_detect(struct drm_bridge *bridge, struct drm_connector *connect
 	return tpd12s015_detect(bridge);
 }
 
-static void tpd12s015_hpd_enable(struct drm_bridge *bridge)
+static void tpd12s015_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct tpd12s015_device *tpd = to_tpd12s015(bridge);
 
 	gpiod_set_value_cansleep(tpd->ct_cp_hpd_gpio, 1);
 }
 
-static void tpd12s015_hpd_disable(struct drm_bridge *bridge)
+static void tpd12s015_hpd_disable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct tpd12s015_device *tpd = to_tpd12s015(bridge);
 
diff --git a/drivers/gpu/drm/display/drm_bridge_connector.c b/drivers/gpu/drm/display/drm_bridge_connector.c
index 2202e6044444..a30938ec1a3e 100644
--- a/drivers/gpu/drm/display/drm_bridge_connector.c
+++ b/drivers/gpu/drm/display/drm_bridge_connector.c
@@ -191,7 +191,7 @@ static void drm_bridge_connector_enable_hpd(struct drm_connector *connector)
 	struct drm_bridge *hpd = bridge_connector->bridge_hpd;
 
 	if (hpd)
-		drm_bridge_hpd_enable(hpd, drm_bridge_connector_hpd_cb,
+		drm_bridge_hpd_enable(hpd, connector, drm_bridge_connector_hpd_cb,
 				      bridge_connector);
 }
 
@@ -202,7 +202,7 @@ static void drm_bridge_connector_disable_hpd(struct drm_connector *connector)
 	struct drm_bridge *hpd = bridge_connector->bridge_hpd;
 
 	if (hpd)
-		drm_bridge_hpd_disable(hpd);
+		drm_bridge_hpd_disable(hpd, connector);
 }
 
 /* -----------------------------------------------------------------------------
diff --git a/drivers/gpu/drm/drm_bridge.c b/drivers/gpu/drm/drm_bridge.c
index b6cdbc172f68..6b79fcc1329c 100644
--- a/drivers/gpu/drm/drm_bridge.c
+++ b/drivers/gpu/drm/drm_bridge.c
@@ -1564,6 +1564,7 @@ EXPORT_SYMBOL_GPL(drm_bridge_edid_read);
 /**
  * drm_bridge_hpd_enable - enable hot plug detection for the bridge
  * @bridge: bridge control structure
+ * @connector: the connector the hot plug events are reported for
  * @cb: hot-plug detection callback
  * @data: data to be passed to the hot-plug detection callback
  *
@@ -1580,6 +1581,7 @@ EXPORT_SYMBOL_GPL(drm_bridge_edid_read);
  * the bridge.
  */
 void drm_bridge_hpd_enable(struct drm_bridge *bridge,
+			   struct drm_connector *connector,
 			   void (*cb)(void *data,
 				      enum drm_connector_status status),
 			   void *data)
@@ -1602,7 +1604,7 @@ void drm_bridge_hpd_enable(struct drm_bridge *bridge,
 	mutex_unlock(&bridge->hpd_mutex);
 
 	if (bridge->funcs->hpd_enable)
-		bridge->funcs->hpd_enable(bridge);
+		bridge->funcs->hpd_enable(bridge, connector);
 
 unlock:
 	mutex_unlock(&bridge->hpd_state_mutex);
@@ -1612,6 +1614,7 @@ EXPORT_SYMBOL_GPL(drm_bridge_hpd_enable);
 /**
  * drm_bridge_hpd_disable - disable hot plug detection for the bridge
  * @bridge: bridge control structure
+ * @connector: the connector passed to drm_bridge_hpd_enable()
  *
  * Call &drm_bridge_funcs.hpd_disable if implemented and unregister the hot
  * plug detection callback previously registered with drm_bridge_hpd_enable().
@@ -1621,14 +1624,15 @@ EXPORT_SYMBOL_GPL(drm_bridge_hpd_enable);
  * Hot plug detection is supported only if the DRM_BRIDGE_OP_HPD flag is set in
  * bridge->ops. This function shall not be called when the flag is not set.
  */
-void drm_bridge_hpd_disable(struct drm_bridge *bridge)
+void drm_bridge_hpd_disable(struct drm_bridge *bridge,
+			    struct drm_connector *connector)
 {
 	if (!(bridge->ops & DRM_BRIDGE_OP_HPD))
 		return;
 
 	mutex_lock(&bridge->hpd_state_mutex);
 	if (bridge->funcs->hpd_disable)
-		bridge->funcs->hpd_disable(bridge);
+		bridge->funcs->hpd_disable(bridge, connector);
 
 	mutex_lock(&bridge->hpd_mutex);
 	bridge->hpd_cb = NULL;
diff --git a/drivers/gpu/drm/mediatek/mtk_hdmi_v2.c b/drivers/gpu/drm/mediatek/mtk_hdmi_v2.c
index f0277fcf3345..1576c70ec98b 100644
--- a/drivers/gpu/drm/mediatek/mtk_hdmi_v2.c
+++ b/drivers/gpu/drm/mediatek/mtk_hdmi_v2.c
@@ -1118,7 +1118,7 @@ static const struct drm_edid *mtk_hdmi_v2_bridge_edid_read(struct drm_bridge *br
 	return drm_edid_read(connector);
 }
 
-static void mtk_hdmi_v2_hpd_enable(struct drm_bridge *bridge)
+static void mtk_hdmi_v2_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct mtk_hdmi *hdmi = hdmi_ctx_from_bridge(bridge);
 	int ret;
@@ -1132,7 +1132,7 @@ static void mtk_hdmi_v2_hpd_enable(struct drm_bridge *bridge)
 	mtk_hdmi_v2_enable_hpd_pord_irq(hdmi, true);
 }
 
-static void mtk_hdmi_v2_hpd_disable(struct drm_bridge *bridge)
+static void mtk_hdmi_v2_hpd_disable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct mtk_hdmi *hdmi = hdmi_ctx_from_bridge(bridge);
 
diff --git a/drivers/gpu/drm/msm/dp/dp_display.c b/drivers/gpu/drm/msm/dp/dp_display.c
index 3493cffb989a..fa26b6d8fc5a 100644
--- a/drivers/gpu/drm/msm/dp/dp_display.c
+++ b/drivers/gpu/drm/msm/dp/dp_display.c
@@ -1700,7 +1700,8 @@ void msm_dp_display_atomic_post_disable(struct msm_dp *msm_dp_display)
 	msm_dp_display_unprepare(msm_dp_display);
 }
 
-void msm_dp_bridge_hpd_enable(struct drm_bridge *bridge)
+void msm_dp_bridge_hpd_enable(struct drm_bridge *bridge,
+			      struct drm_connector *connector)
 {
 	struct msm_dp_bridge *msm_dp_bridge = to_dp_bridge(bridge);
 	struct msm_dp *msm_dp_display = msm_dp_bridge->msm_dp_display;
@@ -1723,7 +1724,8 @@ void msm_dp_bridge_hpd_enable(struct drm_bridge *bridge)
 	msm_dp_aux_hpd_intr_enable(dp->aux);
 }
 
-void msm_dp_bridge_hpd_disable(struct drm_bridge *bridge)
+void msm_dp_bridge_hpd_disable(struct drm_bridge *bridge,
+			       struct drm_connector *connector)
 {
 	struct msm_dp_bridge *msm_dp_bridge = to_dp_bridge(bridge);
 	struct msm_dp *msm_dp_display = msm_dp_bridge->msm_dp_display;
diff --git a/drivers/gpu/drm/msm/dp/dp_drm.h b/drivers/gpu/drm/msm/dp/dp_drm.h
index da412c788503..22bea6459ca1 100644
--- a/drivers/gpu/drm/msm/dp/dp_drm.h
+++ b/drivers/gpu/drm/msm/dp/dp_drm.h
@@ -27,8 +27,10 @@ int msm_dp_bridge_init(struct msm_dp *msm_dp_display, struct drm_device *dev,
 
 enum drm_connector_status msm_dp_bridge_detect(struct drm_bridge *bridge,
 					       struct drm_connector *connector);
-void msm_dp_bridge_hpd_enable(struct drm_bridge *bridge);
-void msm_dp_bridge_hpd_disable(struct drm_bridge *bridge);
+void msm_dp_bridge_hpd_enable(struct drm_bridge *bridge,
+			      struct drm_connector *connector);
+void msm_dp_bridge_hpd_disable(struct drm_bridge *bridge,
+			       struct drm_connector *connector);
 void msm_dp_bridge_hpd_notify(struct drm_bridge *bridge,
 			      struct drm_connector *connector,
 			      enum drm_connector_status status);
diff --git a/drivers/gpu/drm/msm/hdmi/hdmi.h b/drivers/gpu/drm/msm/hdmi/hdmi.h
index 436d4f9fe346..13eabd6dbec1 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi.h
+++ b/drivers/gpu/drm/msm/hdmi/hdmi.h
@@ -235,8 +235,10 @@ int msm_hdmi_bridge_init(struct hdmi *hdmi);
 void msm_hdmi_hpd_irq(struct drm_bridge *bridge);
 enum drm_connector_status msm_hdmi_bridge_detect(
 		struct drm_bridge *bridge, struct drm_connector *connector);
-void msm_hdmi_hpd_enable(struct drm_bridge *bridge);
-void msm_hdmi_hpd_disable(struct drm_bridge *bridge);
+void msm_hdmi_hpd_enable(struct drm_bridge *bridge,
+			 struct drm_connector *connector);
+void msm_hdmi_hpd_disable(struct drm_bridge *bridge,
+			  struct drm_connector *connector);
 
 /*
  * i2c adapter for ddc:
diff --git a/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c b/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
index 03e33ece890a..c68a36f0b197 100644
--- a/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
+++ b/drivers/gpu/drm/msm/hdmi/hdmi_hpd.c
@@ -60,7 +60,8 @@ static void msm_hdmi_phy_reset(struct hdmi *hdmi)
 	}
 }
 
-void msm_hdmi_hpd_enable(struct drm_bridge *bridge)
+void msm_hdmi_hpd_enable(struct drm_bridge *bridge,
+			 struct drm_connector *connector)
 {
 	struct hdmi_bridge *hdmi_bridge = to_hdmi_bridge(bridge);
 	struct hdmi *hdmi = hdmi_bridge->hdmi;
@@ -104,7 +105,8 @@ void msm_hdmi_hpd_enable(struct drm_bridge *bridge)
 	spin_unlock_irqrestore(&hdmi->reg_lock, flags);
 }
 
-void msm_hdmi_hpd_disable(struct drm_bridge *bridge)
+void msm_hdmi_hpd_disable(struct drm_bridge *bridge,
+			  struct drm_connector *connector)
 {
 	struct hdmi_bridge *hdmi_bridge = to_hdmi_bridge(bridge);
 	struct hdmi *hdmi = hdmi_bridge->hdmi;
diff --git a/drivers/platform/arm64/acer-aspire1-ec.c b/drivers/platform/arm64/acer-aspire1-ec.c
index 501c62a096f8..7228f4dc99ba 100644
--- a/drivers/platform/arm64/acer-aspire1-ec.c
+++ b/drivers/platform/arm64/acer-aspire1-ec.c
@@ -384,7 +384,7 @@ static void aspire_ec_bridge_update_hpd_work(struct work_struct *work)
 		drm_bridge_hpd_notify(&ec->bridge, connector_status_disconnected);
 }
 
-static void aspire_ec_bridge_hpd_enable(struct drm_bridge *bridge)
+static void aspire_ec_bridge_hpd_enable(struct drm_bridge *bridge, struct drm_connector *connector)
 {
 	struct aspire_ec *ec = container_of(bridge, struct aspire_ec, bridge);
 
diff --git a/include/drm/drm_bridge.h b/include/drm/drm_bridge.h
index a22a0bdf3251..15cd4678ab1a 100644
--- a/include/drm/drm_bridge.h
+++ b/include/drm/drm_bridge.h
@@ -523,8 +523,12 @@ struct drm_bridge_funcs {
 	 * that support hot-plug notification without polling. Bridges that
 	 * implement it shall also implement the @hpd_disable callback and set
 	 * the DRM_BRIDGE_OP_HPD flag in their &drm_bridge->ops.
+	 *
+	 * The @connector is the connector the hot plug events are reported
+	 * for.
 	 */
-	void (*hpd_enable)(struct drm_bridge *bridge);
+	void (*hpd_enable)(struct drm_bridge *bridge,
+			   struct drm_connector *connector);
 
 	/**
 	 * @hpd_disable:
@@ -538,7 +542,8 @@ struct drm_bridge_funcs {
 	 * implement it shall also implement the @hpd_enable callback and set
 	 * the DRM_BRIDGE_OP_HPD flag in their &drm_bridge->ops.
 	 */
-	void (*hpd_disable)(struct drm_bridge *bridge);
+	void (*hpd_disable)(struct drm_bridge *bridge,
+			    struct drm_connector *connector);
 
 	/**
 	 * @hdmi_tmds_char_rate_valid:
@@ -1519,10 +1524,12 @@ int drm_bridge_get_modes(struct drm_bridge *bridge,
 const struct drm_edid *drm_bridge_edid_read(struct drm_bridge *bridge,
 					    struct drm_connector *connector);
 void drm_bridge_hpd_enable(struct drm_bridge *bridge,
+			   struct drm_connector *connector,
 			   void (*cb)(void *data,
 				      enum drm_connector_status status),
 			   void *data);
-void drm_bridge_hpd_disable(struct drm_bridge *bridge);
+void drm_bridge_hpd_disable(struct drm_bridge *bridge,
+			    struct drm_connector *connector);
 void drm_bridge_hpd_notify(struct drm_bridge *bridge,
 			   enum drm_connector_status status);
 

-- 
2.47.3

