From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 02:47:20 -0600
Subject: [PATCH 3/5] drm/panel: himax-hx83112a: Modularize panel config
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-duolite-top-panel-v1-3-a06d7cbf8022@gmail.com>
References: <20261224-duolite-top-panel-v1-0-a06d7cbf8022@gmail.com>
In-Reply-To: <20261224-duolite-top-panel-v1-0-a06d7cbf8022@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Luca Weiss <luca.weiss@fairphone.com>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798102059; l=3094;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=WUL63EdOk0+LA4bAIar2l36DW3MZJIeapbFYN2vkFqg=;
 b=84Ot5/uzMplsxpiWHTcgDqorsQeuzVDGCqA7BS0Xjh/IVR4w7VhlpveG22Zd7EAdKwA18uea4
 cqqvqeDXbZwCUMffnCOpeyvRFi2akC3b0n7JH9smmh5E9sUu7IzRFYC
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The hx83112a is a DDIC, a common chip that is used by multiple panels.
Prepare the driver for more panels.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/gpu/drm/panel/panel-himax-hx83112a.c | 32 ++++++++++++++++++++++------
 1 file changed, 26 insertions(+), 6 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-himax-hx83112a.c b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
index bcc318b5e79f3..619a71da17e6d 100644
--- a/drivers/gpu/drm/panel/panel-himax-hx83112a.c
+++ b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
@@ -41,6 +41,14 @@ struct hx83112a_panel {
 	struct regulator_bulk_data supplies[3];
 	struct gpio_desc *reset_gpio;
 	enum drm_panel_orientation orientation;
+	struct hx83112a_desc *desc;
+};
+
+struct hx83112a_desc {
+	unsigned long mode_flags;
+
+	const struct drm_display_mode *mode;
+	int (*init_sequence)(struct mipi_dsi_device *dsi);
 };
 
 static inline struct hx83112a_panel *to_hx83112a_panel(struct drm_panel *panel)
@@ -218,7 +226,7 @@ static int hx83112a_prepare(struct drm_panel *panel)
 
 	hx83112a_reset(ctx);
 
-	ret = hx83112a_on(ctx->dsi);
+	ret = ctx->desc->init_sequence(ctx->dsi);
 	if (ret < 0) {
 		gpiod_set_value_cansleep(ctx->reset_gpio, 1);
 		regulator_bulk_disable(ARRAY_SIZE(ctx->supplies), ctx->supplies);
@@ -252,10 +260,20 @@ static const struct drm_display_mode hx83112a_mode = {
 	.type = DRM_MODE_TYPE_DRIVER,
 };
 
+static struct hx83112a_desc hx83112a_panel_desc = {
+	.mode = &hx83112a_mode,
+	.mode_flags = MIPI_DSI_MODE_VIDEO | MIPI_DSI_MODE_VIDEO_BURST |
+		      MIPI_DSI_MODE_VIDEO_HSE |
+		      MIPI_DSI_CLOCK_NON_CONTINUOUS,
+	.init_sequence = hx83112a_on,
+};
+
 static int hx83112a_get_modes(struct drm_panel *panel,
 				  struct drm_connector *connector)
 {
-	return drm_connector_helper_get_modes_fixed(connector, &hx83112a_mode);
+	struct hx83112a_panel *ctx = to_hx83112a_panel(panel);
+
+	return drm_connector_helper_get_modes_fixed(connector, ctx->desc->mode);
 }
 
 static enum drm_panel_orientation hx83112a_get_orientation(struct drm_panel *panel)
@@ -298,14 +316,16 @@ static int hx83112a_probe(struct mipi_dsi_device *dsi)
 		return dev_err_probe(dev, PTR_ERR(ctx->reset_gpio),
 				     "Failed to get reset-gpios\n");
 
+	ctx->desc = (struct hx83112a_desc *)of_device_get_match_data(dev);
+	if (!ctx->desc)
+		return -ENODEV;
+
 	ctx->dsi = dsi;
 	mipi_dsi_set_drvdata(dsi, ctx);
 
 	dsi->lanes = 4;
 	dsi->format = MIPI_DSI_FMT_RGB888;
-	dsi->mode_flags = MIPI_DSI_MODE_VIDEO | MIPI_DSI_MODE_VIDEO_BURST |
-			  MIPI_DSI_MODE_VIDEO_HSE |
-			  MIPI_DSI_CLOCK_NON_CONTINUOUS;
+	dsi->mode_flags = ctx->desc->mode_flags;
 
 	ctx->panel.prepare_prev_first = true;
 
@@ -331,7 +351,7 @@ static int hx83112a_probe(struct mipi_dsi_device *dsi)
 }
 
 static const struct of_device_id hx83112a_of_match[] = {
-	{ .compatible = "djn,9a-3r063-1102b" },
+	{ .compatible = "djn,9a-3r063-1102b", .data = &hx83112a_panel_desc },
 	{ /* sentinel */ }
 };
 MODULE_DEVICE_TABLE(of, hx83112a_of_match);

-- 
2.56.1

