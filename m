From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Fri, 25 Dec 2026 06:21:49 +0200
Subject: [PATCH v3 12/16] drm/panel: set the orientation from the
 connector_init callback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-drm-panel-orientation-v3-12-48775405e7c5@oss.qualcomm.com>
References: <20261225-drm-panel-orientation-v3-0-48775405e7c5@oss.qualcomm.com>
In-Reply-To: <20261225-drm-panel-orientation-v3-0-48775405e7c5@oss.qualcomm.com>
To: Andrzej Hajda <andrzej.hajda@intel.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jonas Karlman <jonas@kwiboo.se>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Inki Dae <inki.dae@samsung.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Krzysztof Kozlowski <krzk@kernel.org>, 
 Peter Griffin <peter.griffin@linaro.org>, 
 Alim Akhtar <alim.akhtar@samsung.com>, Stefan Agner <stefan@agner.ch>, 
 Alison Wang <alison.wang@nxp.com>, Paul Kocialkowski <paulk@sys-base.io>, 
 Yannick Fertre <yannick.fertre@foss.st.com>, 
 Raphael Gallais-Pou <raphael.gallais-pou@foss.st.com>, 
 Philippe Cornu <philippe.cornu@foss.st.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Chen-Yu Tsai <wens@kernel.org>, Samuel Holland <samuel@sholland.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Mikko Perttunen <mperttunen@nvidia.com>, 
 Jonathan Hunter <jonathanh@nvidia.com>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Douglas Anderson <dianders@chromium.org>, Ondrej Jirman <megi@xff.cz>, 
 Javier Martinez Canillas <javierm@redhat.com>, 
 Igor Reznichenko <igor@reznichenko.net>, Michael Walle <mwalle@kernel.org>, 
 Dario Binacchi <dario.binacchi@amarulasolutions.com>, 
 Jagan Teki <jagan@edgeble.ai>, Jianhua Lu <lujianhua000@gmail.com>, 
 =?utf-8?q?Guido_G=C3=BCnther?= <agx@sigxcpu.org>, 
 Purism Kernel Team <kernel@puri.sm>, 
 Jagan Teki <jagan@amarulasolutions.com>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-stm32@st-md-mailman.stormreply.com, linux-sunxi@lists.linux.dev, 
 linux-tegra@vger.kernel.org, Romain TISSERAND <romain.tisserand@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5941;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=CZzFhLEGDcrAZ7iee7y1Qu94e+sTfCj7JSoPv4JjB4Y=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrLe9lO9VTdGS141QuzR79e/TcAjsRAIQSHUu9H
 ZJ9G362aX2JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCay3vZQAKCRCLPIo+Aiko
 1UbEB/93O8fh3uflQm+cFl7aaem1RcYPK/iJRiOQXAfp1yyrklu/KopZQc1eHpc9Lxa5aPQOW3x
 Qm9elZ1qA203nK8ZWQKXrFx30W41WgEvDbjyf8t/oAGt0hwdHfyxtmRQEtk4xyjhQ5sH9Ptkiza
 iwyxrvz9k63FDGHb03/vs9I2o0KMATRxTthdfRSrb86ckjz3aNI7dYGrtxYBrSxLgIOuBsbI85e
 tHcJ+YjK5puEKHT9lUYenoVbxzBGXa5+5o93U44Fg6ZvhAg0juCEk3N4fvL9ejI1sF5MoRQwyac
 FxsbFMgLXquAOxWAtGgEl63EKxQHxhXd5qDg+SBBjkJdEp5A
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_bridge_connector has to find the panel bridge in the chain just to
set the panel orientation on the connector, the panel bridge sets it
separately for its own connector, and the connectors created by other
bridges, like tc358767, only get it from the workaround in the
get_modes() of some panel drivers.

Let the panel bridge do it from connector_init, which covers all of them
and frees drm_bridge_connector from knowing about panels. A failure to
set the orientation used to be ignored, now it fails the connector
creation.

drm_panel_bridge_set_orientation() has no users left and goes away, the
panel orientation is only set by the panel bridge now.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 drivers/gpu/drm/display/drm_bridge_connector.c | 10 ---------
 drivers/gpu/drm/drm_panel.c                    | 29 ++++++++------------------
 include/drm/drm_panel.h                        |  7 -------
 3 files changed, 9 insertions(+), 37 deletions(-)

diff --git a/drivers/gpu/drm/display/drm_bridge_connector.c b/drivers/gpu/drm/display/drm_bridge_connector.c
index 924a25d1f460..0f2156e77b6d 100644
--- a/drivers/gpu/drm/display/drm_bridge_connector.c
+++ b/drivers/gpu/drm/display/drm_bridge_connector.c
@@ -18,7 +18,6 @@
 #include <drm/drm_edid.h>
 #include <drm/drm_managed.h>
 #include <drm/drm_modeset_helper_vtables.h>
-#include <drm/drm_panel.h>
 #include <drm/drm_print.h>
 #include <drm/drm_probe_helper.h>
 #include <drm/display/drm_hdcp_helper.h>
@@ -860,7 +859,6 @@ struct drm_connector *drm_bridge_connector_init(struct drm_device *drm,
 	struct drm_bridge_connector *bridge_connector;
 	struct drm_connector *connector;
 	struct i2c_adapter *ddc = NULL;
-	struct drm_bridge *panel_bridge __free(drm_bridge_put) = NULL;
 	bool support_hdcp = false;
 	int connector_type;
 	int ret;
@@ -1016,11 +1014,6 @@ struct drm_connector *drm_bridge_connector_init(struct drm_device *drm,
 		if (bridge->ddc)
 			ddc = bridge->ddc;
 
-		if (drm_bridge_is_panel(bridge)) {
-			drm_bridge_put(panel_bridge);
-			panel_bridge = drm_bridge_get(bridge);
-		}
-
 		if (bridge->support_hdcp)
 			support_hdcp = true;
 	}
@@ -1145,9 +1138,6 @@ struct drm_connector *drm_bridge_connector_init(struct drm_device *drm,
 	if (ret)
 		return ERR_PTR(ret);
 
-	if (panel_bridge)
-		drm_panel_bridge_set_orientation(connector, panel_bridge);
-
 	if (support_hdcp && IS_REACHABLE(CONFIG_DRM_DISPLAY_HELPER) &&
 	    IS_ENABLED(CONFIG_DRM_DISPLAY_HDCP_HELPER))
 		drm_connector_attach_content_protection_property(connector, true);
diff --git a/drivers/gpu/drm/drm_panel.c b/drivers/gpu/drm/drm_panel.c
index ba5c55544492..dd18fba39f09 100644
--- a/drivers/gpu/drm/drm_panel.c
+++ b/drivers/gpu/drm/drm_panel.c
@@ -98,8 +98,6 @@ static int panel_bridge_attach(struct drm_bridge *bridge,
 		return ret;
 	}
 
-	drm_panel_bridge_set_orientation(connector, bridge);
-
 	drm_connector_attach_encoder(connector, encoder);
 
 	if (bridge->dev->registered) {
@@ -215,6 +213,14 @@ static int panel_bridge_get_modes(struct drm_bridge *bridge,
 	return drm_panel_get_modes(panel, connector);
 }
 
+static int panel_bridge_connector_init(struct drm_bridge *bridge,
+				       struct drm_connector *connector)
+{
+	struct drm_panel *panel = drm_bridge_to_panel(bridge);
+
+	return drm_connector_set_orientation_from_panel(connector, panel);
+}
+
 static void panel_bridge_debugfs_init(struct drm_bridge *bridge,
 				      struct dentry *root)
 {
@@ -237,6 +243,7 @@ static const struct drm_bridge_funcs panel_bridge_bridge_funcs = {
 	.atomic_duplicate_state = drm_atomic_helper_bridge_duplicate_state,
 	.atomic_destroy_state = drm_atomic_helper_bridge_destroy_state,
 	.atomic_get_input_bus_fmts = drm_atomic_helper_bridge_propagate_bus_fmt,
+	.connector_init = panel_bridge_connector_init,
 	.debugfs_init = panel_bridge_debugfs_init,
 };
 
@@ -314,24 +321,6 @@ void drm_panel_bridge_remove(struct drm_bridge *bridge)
 }
 EXPORT_SYMBOL(drm_panel_bridge_remove);
 
-/**
- * drm_panel_bridge_set_orientation - Set the connector's panel orientation
- * from the bridge that can be transformed to panel bridge.
- *
- * @connector: The connector to be set panel orientation.
- * @bridge: The drm_bridge whose orientation should be set.
- *
- * Returns 0 on success, negative errno on failure.
- */
-int drm_panel_bridge_set_orientation(struct drm_connector *connector,
-				     struct drm_bridge *bridge)
-{
-	struct drm_panel *panel = drm_bridge_to_panel(bridge);
-
-	return drm_connector_set_orientation_from_panel(connector, panel);
-}
-EXPORT_SYMBOL(drm_panel_bridge_set_orientation);
-
 static void devm_drm_panel_bridge_release(struct device *dev, void *res)
 {
 	struct drm_bridge *bridge = *(struct drm_bridge **)res;
diff --git a/include/drm/drm_panel.h b/include/drm/drm_panel.h
index d9059a9606fc..989e7bcdd51e 100644
--- a/include/drm/drm_panel.h
+++ b/include/drm/drm_panel.h
@@ -385,8 +385,6 @@ static inline int drm_panel_of_backlight(struct drm_panel *panel)
 bool drm_bridge_is_panel(const struct drm_bridge *bridge);
 struct drm_bridge *drm_panel_bridge_add(struct drm_panel *panel);
 void drm_panel_bridge_remove(struct drm_bridge *bridge);
-int drm_panel_bridge_set_orientation(struct drm_connector *connector,
-				     struct drm_bridge *bridge);
 struct drm_bridge *devm_drm_panel_bridge_add(struct device *dev,
 					     struct drm_panel *panel);
 struct drm_bridge *drmm_panel_bridge_add(struct drm_device *drm,
@@ -398,11 +396,6 @@ static inline bool drm_bridge_is_panel(const struct drm_bridge *bridge)
 	return false;
 }
 
-static inline int drm_panel_bridge_set_orientation(struct drm_connector *connector,
-						   struct drm_bridge *bridge)
-{
-	return -EINVAL;
-}
 #endif
 
 #if defined(CONFIG_OF) && defined(CONFIG_DRM_PANEL_BRIDGE)

-- 
2.47.3

