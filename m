From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 02:47:21 -0600
Subject: [PATCH 4/5] drm/panel: himax-hx83112a: Support power sequencing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-duolite-top-panel-v1-4-a06d7cbf8022@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798102059; l=5021;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=LFOjgwqZWzLhkw6mDMSfvEITmISSt/AtV6PBcnRF5AY=;
 b=7ecbcXgaWzvoAdZyXD7dyD1FugRg9TlfjAeVOJrfb2Sa3g0cfvCwPME2Ua8lb4XU6e7mrgPZQ
 KbGAr7QuR/zCTbwT8neT8rLFiJk6VM7rRW/abbcpOryJWRrsLdDwiC8
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some panels using the ddic are more picky about the power up order.
Since the existing config had no delays, this sets them all to 0. This
still does change the regulator enable to be sequential instead of
parallel.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/gpu/drm/panel/panel-himax-hx83112a.c | 66 +++++++++++++++++++++-------
 1 file changed, 50 insertions(+), 16 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-himax-hx83112a.c b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
index 619a71da17e6d..61f1c5908b219 100644
--- a/drivers/gpu/drm/panel/panel-himax-hx83112a.c
+++ b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
@@ -35,10 +35,18 @@
 #define HX83112A_SETTP1		0xe7
 #define HX83112A_UNKNOWN1	0xe9
 
+#define HX83112A_VREG_MAX	3
+
+struct hx83112a_supply_desc {
+	const char *name;
+	unsigned int post_enable_us;
+	unsigned int post_disable_us;
+};
+
 struct hx83112a_panel {
 	struct drm_panel panel;
 	struct mipi_dsi_device *dsi;
-	struct regulator_bulk_data supplies[3];
+	struct regulator_bulk_data supplies[HX83112A_VREG_MAX];
 	struct gpio_desc *reset_gpio;
 	enum drm_panel_orientation orientation;
 	struct hx83112a_desc *desc;
@@ -48,6 +56,8 @@ struct hx83112a_desc {
 	unsigned long mode_flags;
 
 	const struct drm_display_mode *mode;
+	const struct hx83112a_supply_desc *supplies_desc;
+	unsigned int num_supplies;
 	int (*init_sequence)(struct mipi_dsi_device *dsi);
 };
 
@@ -218,18 +228,30 @@ static int hx83112a_disable(struct drm_panel *panel)
 static int hx83112a_prepare(struct drm_panel *panel)
 {
 	struct hx83112a_panel *ctx = to_hx83112a_panel(panel);
-	int ret;
+	int ret, i;
 
-	ret = regulator_bulk_enable(ARRAY_SIZE(ctx->supplies), ctx->supplies);
-	if (ret < 0)
-		return ret;
+	for (i = 0; i < ctx->desc->num_supplies; i++) {
+		ret = regulator_enable(ctx->supplies[i].consumer);
+		if (ret < 0)
+			goto fail;
+
+		fsleep(ctx->desc->supplies_desc[i].post_enable_us);
+	}
 
 	hx83112a_reset(ctx);
 
 	ret = ctx->desc->init_sequence(ctx->dsi);
 	if (ret < 0) {
 		gpiod_set_value_cansleep(ctx->reset_gpio, 1);
-		regulator_bulk_disable(ARRAY_SIZE(ctx->supplies), ctx->supplies);
+		goto fail;
+	}
+
+	return ret;
+
+fail:
+	while (--i >= 0) {
+		regulator_disable(ctx->supplies[i].consumer);
+		fsleep(ctx->desc->supplies_desc[i].post_disable_us);
 	}
 
 	return ret;
@@ -238,9 +260,14 @@ static int hx83112a_prepare(struct drm_panel *panel)
 static int hx83112a_unprepare(struct drm_panel *panel)
 {
 	struct hx83112a_panel *ctx = to_hx83112a_panel(panel);
+	int i;
 
 	gpiod_set_value_cansleep(ctx->reset_gpio, 1);
-	regulator_bulk_disable(ARRAY_SIZE(ctx->supplies), ctx->supplies);
+
+	for (i = ctx->desc->num_supplies - 1; i >= 0; i--) {
+		regulator_disable(ctx->supplies[i].consumer);
+		fsleep(ctx->desc->supplies_desc[i].post_disable_us);
+	}
 
 	return 0;
 }
@@ -260,11 +287,19 @@ static const struct drm_display_mode hx83112a_mode = {
 	.type = DRM_MODE_TYPE_DRIVER,
 };
 
+static const struct hx83112a_supply_desc hx83112a_supply_descs[] = {
+	{ .name = "vdd1",	.post_enable_us = 0,	.post_disable_us = 0	},
+	{ .name = "vsn",	.post_enable_us = 0,	.post_disable_us = 0	},
+	{ .name = "vsp",	.post_enable_us = 0,	.post_disable_us = 0	},
+};
+
 static struct hx83112a_desc hx83112a_panel_desc = {
 	.mode = &hx83112a_mode,
 	.mode_flags = MIPI_DSI_MODE_VIDEO | MIPI_DSI_MODE_VIDEO_BURST |
 		      MIPI_DSI_MODE_VIDEO_HSE |
 		      MIPI_DSI_CLOCK_NON_CONTINUOUS,
+	.supplies_desc = hx83112a_supply_descs,
+	.num_supplies = ARRAY_SIZE(hx83112a_supply_descs),
 	.init_sequence = hx83112a_on,
 };
 
@@ -295,7 +330,7 @@ static int hx83112a_probe(struct mipi_dsi_device *dsi)
 {
 	struct device *dev = &dsi->dev;
 	struct hx83112a_panel *ctx;
-	int ret;
+	int ret, i;
 
 	ctx = devm_drm_panel_alloc(dev, struct hx83112a_panel, panel,
 				   &hx83112a_panel_funcs,
@@ -303,10 +338,13 @@ static int hx83112a_probe(struct mipi_dsi_device *dsi)
 	if (IS_ERR(ctx))
 		return PTR_ERR(ctx);
 
-	ctx->supplies[0].supply = "vdd1";
-	ctx->supplies[1].supply = "vsn";
-	ctx->supplies[2].supply = "vsp";
-	ret = devm_regulator_bulk_get(dev, ARRAY_SIZE(ctx->supplies),
+	ctx->desc = (struct hx83112a_desc *)of_device_get_match_data(dev);
+	if (!ctx->desc)
+		return -ENODEV;
+
+	for (i = 0; i < ctx->desc->num_supplies; i++)
+		ctx->supplies[i].supply = ctx->desc->supplies_desc[i].name;
+	ret = devm_regulator_bulk_get(dev, ctx->desc->num_supplies,
 				      ctx->supplies);
 	if (ret < 0)
 		return dev_err_probe(dev, ret, "Failed to get regulators\n");
@@ -316,10 +354,6 @@ static int hx83112a_probe(struct mipi_dsi_device *dsi)
 		return dev_err_probe(dev, PTR_ERR(ctx->reset_gpio),
 				     "Failed to get reset-gpios\n");
 
-	ctx->desc = (struct hx83112a_desc *)of_device_get_match_data(dev);
-	if (!ctx->desc)
-		return -ENODEV;
-
 	ctx->dsi = dsi;
 	mipi_dsi_set_drvdata(dsi, ctx);
 

-- 
2.56.1

