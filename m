From: Vladlen Grachev <webholt@gmail.com>
Date: Wed, 30 Dec 2026 19:50:18 +0000
Subject: [PATCH 2/4] drm/panel: Add Samsung S6E3FA3/S6E3FA5 panel driver
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-op3t-panel-v1-2-86800fa5ea80@gmail.com>
References: <20261230-op3t-panel-v1-0-86800fa5ea80@gmail.com>
In-Reply-To: <20261230-op3t-panel-v1-0-86800fa5ea80@gmail.com>
To: Vladlen Grachev <webholt@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798660278; l=13421;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=lnN7ZYkKRI2hqGdbMzdy5b/2gJURUx3AYDBBV7LuW5k=;
 b=bfbikCZbrYYa72yiTWZcq4so5B83CJ6wmART+pAXiluyP1OMDMlG+tHbmFzk161fwuVVH6wAL
 teuaRns/njvAjK9DoukNK05c3atC/MSCenydKVq4Ld7mH3fa7TfZO0N
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a driver for the Samsung S6E3FA3 and S6E3FA5 1080x1920 AMOLED
command mode DSI panels used in the OnePlus 3 and OnePlus 3T.

The vendor kernel of these phones has a separate panel config for each
of the two panels. The configs have the same mode, supplies, GPIOs,
reset and power off sequence, and differ only in the init sequence. So
one driver handles both panels, and the init sequence is picked by the
compatible. The driver was generated from the vendor device tree with
linux-mdss-dsi-panel-driver-generator.

Link: https://github.com/msm8916-mainline/linux-mdss-dsi-panel-driver-generator
Link: https://github.com/OnePlusOSS/android_kernel_oneplus_msm8996/blob/3a7c7509843471485bb2585d7bc555cec5bf9770/arch/arm64/boot/dts/15811_PVT2/dsi-panel-samsung_s6e3fa3_1080p_cmd.dtsi
Link: https://github.com/OnePlusOSS/android_kernel_oneplus_msm8996/blob/3a7c7509843471485bb2585d7bc555cec5bf9770/arch/arm64/boot/dts/15811_PVT2/dsi-panel-samsung_s6e3fa5_1080p_cmd.dtsi
Signed-off-by: Vladlen Grachev <webholt@gmail.com>
---
 MAINTAINERS                                   |   6 +
 drivers/gpu/drm/panel/Kconfig                 |  11 +
 drivers/gpu/drm/panel/Makefile                |   1 +
 drivers/gpu/drm/panel/panel-samsung-s6e3fa5.c | 325 ++++++++++++++++++++++++++
 4 files changed, 343 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 89e33ec33fda..f2aedf204e1a 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -8873,6 +8873,12 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/display/panel/samsung,s6d7aa0.yaml
 F:	drivers/gpu/drm/panel/panel-samsung-s6d7aa0.c
 
+DRM DRIVER FOR SAMSUNG S6E3FA5 PANELS
+M:	Vladlen Grachev <webholt@gmail.com>
+S:	Maintained
+F:	Documentation/devicetree/bindings/display/panel/samsung,s6e3fa5.yaml
+F:	drivers/gpu/drm/panel/panel-samsung-s6e3fa5.c
+
 DRM DRIVER FOR SAMSUNG S6E3FC2X01 DDIC
 M:	David Heidelberg <david@ixit.cz>
 S:	Maintained
diff --git a/drivers/gpu/drm/panel/Kconfig b/drivers/gpu/drm/panel/Kconfig
index 40d186d41eae..e4a9b3257f9e 100644
--- a/drivers/gpu/drm/panel/Kconfig
+++ b/drivers/gpu/drm/panel/Kconfig
@@ -1111,6 +1111,17 @@ config DRM_PANEL_SAMSUNG_LTL106HL02
 	  To compile this driver as a module, choose M here: the module
 	  will be called panel-samsung-ltl106hl02.
 
+config DRM_PANEL_SAMSUNG_S6E3FA5
+	tristate "Samsung S6E3FA3/S6E3FA5 DSI command mode panels"
+	depends on OF
+	depends on DRM_MIPI_DSI
+	depends on BACKLIGHT_CLASS_DEVICE
+	help
+	  Say Y or M here if you want to enable support for the Samsung
+	  S6E3FA3 and S6E3FA5 AMOLED DSI command mode panels used in the
+	  OnePlus 3, 3T and 5. If M is chosen, the module will be called
+	  panel-samsung-s6e3fa5.
+
 config DRM_PANEL_SAMSUNG_S6E3FA7
 	tristate "Samsung S6E3FA7 panel driver"
 	depends on OF
diff --git a/drivers/gpu/drm/panel/Makefile b/drivers/gpu/drm/panel/Makefile
index 964d7c889c63..c3ed8a6b96a5 100644
--- a/drivers/gpu/drm/panel/Makefile
+++ b/drivers/gpu/drm/panel/Makefile
@@ -106,6 +106,7 @@ obj-$(CONFIG_DRM_PANEL_SAMSUNG_LTL106HL02) += panel-samsung-ltl106hl02.o
 obj-$(CONFIG_DRM_PANEL_SAMSUNG_S6D16D0) += panel-samsung-s6d16d0.o
 obj-$(CONFIG_DRM_PANEL_SAMSUNG_S6D27A1) += panel-samsung-s6d27a1.o
 obj-$(CONFIG_DRM_PANEL_SAMSUNG_S6D7AA0) += panel-samsung-s6d7aa0.o
+obj-$(CONFIG_DRM_PANEL_SAMSUNG_S6E3FA5) += panel-samsung-s6e3fa5.o
 obj-$(CONFIG_DRM_PANEL_SAMSUNG_S6E3FA7) += panel-samsung-s6e3fa7.o
 obj-$(CONFIG_DRM_PANEL_SAMSUNG_S6E3FC2X01) += panel-samsung-s6e3fc2x01.o
 obj-$(CONFIG_DRM_PANEL_SAMSUNG_S6E3HA2) += panel-samsung-s6e3ha2.o
diff --git a/drivers/gpu/drm/panel/panel-samsung-s6e3fa5.c b/drivers/gpu/drm/panel/panel-samsung-s6e3fa5.c
new file mode 100644
index 000000000000..6f0029bb94d5
--- /dev/null
+++ b/drivers/gpu/drm/panel/panel-samsung-s6e3fa5.c
@@ -0,0 +1,325 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Samsung S6E3FA3 and S6E3FA5 1080x1920 AMOLED DSI command mode panels,
+ * as used in the OnePlus 3 and OnePlus 3T.
+ *
+ * Generated with linux-mdss-dsi-panel-driver-generator from the vendor
+ * device tree.
+ */
+
+#include <linux/backlight.h>
+#include <linux/delay.h>
+#include <linux/gpio/consumer.h>
+#include <linux/mod_devicetable.h>
+#include <linux/module.h>
+#include <linux/property.h>
+#include <linux/regulator/consumer.h>
+
+#include <video/mipi_display.h>
+
+#include <drm/drm_mipi_dsi.h>
+#include <drm/drm_modes.h>
+#include <drm/drm_panel.h>
+#include <drm/drm_probe_helper.h>
+
+#include "panel-samsung-dsi.h"
+
+struct s6e3fa5_desc {
+	void (*init)(struct mipi_dsi_multi_context *dsi_ctx);
+};
+
+struct s6e3fa5 {
+	struct drm_panel panel;
+	struct mipi_dsi_device *dsi;
+	const struct s6e3fa5_desc *desc;
+	struct regulator_bulk_data *supplies;
+	struct gpio_desc *enable_gpio;
+	struct gpio_desc *reset_gpio;
+};
+
+static const struct regulator_bulk_data s6e3fa5_supplies[] = {
+	{ .supply = "vddio" },
+	{ .supply = "vdda" },
+};
+
+static inline struct s6e3fa5 *to_s6e3fa5(struct drm_panel *panel)
+{
+	return container_of_const(panel, struct s6e3fa5, panel);
+}
+
+static void s6e3fa5_reset(struct s6e3fa5 *ctx)
+{
+	gpiod_set_value_cansleep(ctx->reset_gpio, 0);
+	usleep_range(2000, 3000);
+	gpiod_set_value_cansleep(ctx->reset_gpio, 1);
+	usleep_range(2000, 3000);
+	gpiod_set_value_cansleep(ctx->reset_gpio, 0);
+	usleep_range(10000, 11000);
+}
+
+static void s6e3fa3_init(struct mipi_dsi_multi_context *dsi_ctx)
+{
+	samsung_dsi_test_key_on_lvl2(dsi_ctx);
+	samsung_dsi_test_key_on_lvl3(dsi_ctx);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xb0, 0x01);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xcc, 0x54, 0x4a);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xb0, 0x06);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xff, 0x02);
+	samsung_dsi_test_key_off_lvl2(dsi_ctx);
+	samsung_dsi_test_key_off_lvl3(dsi_ctx);
+	mipi_dsi_dcs_set_tear_on_multi(dsi_ctx, MIPI_DSI_DCS_TEAR_MODE_VBLANK);
+	samsung_dsi_test_key_on_lvl3(dsi_ctx);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xf4, 0x00, 0x01);
+	samsung_dsi_test_key_off_lvl3(dsi_ctx);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, MIPI_DCS_WRITE_CONTROL_DISPLAY,
+				     0x20);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, MIPI_DCS_WRITE_POWER_SAVE, 0x00);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0x57, 0x40);
+}
+
+static void s6e3fa5_init(struct mipi_dsi_multi_context *dsi_ctx)
+{
+	mipi_dsi_dcs_set_tear_on_multi(dsi_ctx, MIPI_DSI_DCS_TEAR_MODE_VBLANK);
+	samsung_dsi_test_key_on_lvl2(dsi_ctx);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xb0, 0x04);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xb4, 0x06, 0x0c, 0x12);
+	samsung_dsi_test_key_off_lvl2(dsi_ctx);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, MIPI_DCS_WRITE_CONTROL_DISPLAY,
+				     0x20);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, MIPI_DCS_WRITE_POWER_SAVE, 0x00);
+	samsung_dsi_test_key_on_lvl2(dsi_ctx);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xc3, 0x01);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xb0, 0x18);
+	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xc3, 0x00);
+	samsung_dsi_test_key_off_lvl2(dsi_ctx);
+}
+
+static int s6e3fa5_on(struct s6e3fa5 *ctx)
+{
+	struct mipi_dsi_multi_context dsi_ctx = { .dsi = ctx->dsi };
+
+	ctx->dsi->mode_flags |= MIPI_DSI_MODE_LPM;
+
+	mipi_dsi_dcs_exit_sleep_mode_multi(&dsi_ctx);
+	mipi_dsi_msleep(&dsi_ctx, 20);
+	ctx->desc->init(&dsi_ctx);
+	mipi_dsi_dcs_set_display_on_multi(&dsi_ctx);
+	mipi_dsi_msleep(&dsi_ctx, 96);
+
+	return dsi_ctx.accum_err;
+}
+
+static int s6e3fa5_off(struct s6e3fa5 *ctx)
+{
+	struct mipi_dsi_multi_context dsi_ctx = { .dsi = ctx->dsi };
+
+	ctx->dsi->mode_flags &= ~MIPI_DSI_MODE_LPM;
+
+	mipi_dsi_dcs_set_display_off_multi(&dsi_ctx);
+	mipi_dsi_msleep(&dsi_ctx, 40);
+	mipi_dsi_dcs_enter_sleep_mode_multi(&dsi_ctx);
+	mipi_dsi_msleep(&dsi_ctx, 160);
+
+	return dsi_ctx.accum_err;
+}
+
+static void s6e3fa5_power_off(struct s6e3fa5 *ctx)
+{
+	gpiod_set_value_cansleep(ctx->reset_gpio, 1);
+	regulator_bulk_disable(ARRAY_SIZE(s6e3fa5_supplies), ctx->supplies);
+	gpiod_set_value_cansleep(ctx->enable_gpio, 0);
+}
+
+static int s6e3fa5_prepare(struct drm_panel *panel)
+{
+	struct s6e3fa5 *ctx = to_s6e3fa5(panel);
+	struct device *dev = &ctx->dsi->dev;
+	int ret;
+
+	ret = regulator_bulk_enable(ARRAY_SIZE(s6e3fa5_supplies), ctx->supplies);
+	if (ret < 0) {
+		dev_err(dev, "Failed to enable regulators: %d\n", ret);
+		return ret;
+	}
+
+	gpiod_set_value_cansleep(ctx->enable_gpio, 1);
+
+	s6e3fa5_reset(ctx);
+
+	ret = s6e3fa5_on(ctx);
+	if (ret < 0) {
+		dev_err(dev, "Failed to initialize panel: %d\n", ret);
+		s6e3fa5_power_off(ctx);
+		return ret;
+	}
+
+	return 0;
+}
+
+static int s6e3fa5_unprepare(struct drm_panel *panel)
+{
+	struct s6e3fa5 *ctx = to_s6e3fa5(panel);
+	struct device *dev = &ctx->dsi->dev;
+	int ret;
+
+	ret = s6e3fa5_off(ctx);
+	if (ret < 0)
+		dev_err(dev, "Failed to un-initialize panel: %d\n", ret);
+
+	s6e3fa5_power_off(ctx);
+
+	return 0;
+}
+
+static const struct drm_display_mode s6e3fa5_mode = {
+	.clock = (1080 + 120 + 19 + 70) * (1920 + 18 + 2 + 4) * 60 / 1000,
+	.hdisplay = 1080,
+	.hsync_start = 1080 + 120,
+	.hsync_end = 1080 + 120 + 19,
+	.htotal = 1080 + 120 + 19 + 70,
+	.vdisplay = 1920,
+	.vsync_start = 1920 + 18,
+	.vsync_end = 1920 + 18 + 2,
+	.vtotal = 1920 + 18 + 2 + 4,
+	.width_mm = 68,
+	.height_mm = 122,
+	.type = DRM_MODE_TYPE_DRIVER,
+};
+
+static int s6e3fa5_get_modes(struct drm_panel *panel,
+			     struct drm_connector *connector)
+{
+	return drm_connector_helper_get_modes_fixed(connector, &s6e3fa5_mode);
+}
+
+static const struct drm_panel_funcs s6e3fa5_panel_funcs = {
+	.prepare = s6e3fa5_prepare,
+	.unprepare = s6e3fa5_unprepare,
+	.get_modes = s6e3fa5_get_modes,
+};
+
+static int s6e3fa5_bl_update_status(struct backlight_device *bl)
+{
+	struct mipi_dsi_device *dsi = bl_get_data(bl);
+	u16 brightness = backlight_get_brightness(bl);
+	int ret;
+
+	/*
+	 * The DSI link may be off while the backlight is blanked. The
+	 * brightness is sent again when the panel is enabled.
+	 */
+	if (backlight_is_blank(bl))
+		return 0;
+
+	dsi->mode_flags &= ~MIPI_DSI_MODE_LPM;
+
+	ret = mipi_dsi_dcs_set_display_brightness(dsi, brightness);
+	if (ret < 0)
+		return ret;
+
+	dsi->mode_flags |= MIPI_DSI_MODE_LPM;
+
+	return 0;
+}
+
+static const struct backlight_ops s6e3fa5_bl_ops = {
+	.update_status = s6e3fa5_bl_update_status,
+};
+
+static struct backlight_device *
+s6e3fa5_create_backlight(struct mipi_dsi_device *dsi)
+{
+	struct device *dev = &dsi->dev;
+	const struct backlight_properties props = {
+		.type = BACKLIGHT_RAW,
+		.brightness = 255,
+		.max_brightness = 255,
+	};
+
+	return devm_backlight_device_register(dev, dev_name(dev), dev, dsi,
+					      &s6e3fa5_bl_ops, &props);
+}
+
+static int s6e3fa5_probe(struct mipi_dsi_device *dsi)
+{
+	struct device *dev = &dsi->dev;
+	struct s6e3fa5 *ctx;
+	int ret;
+
+	ctx = devm_drm_panel_alloc(dev, struct s6e3fa5, panel,
+				   &s6e3fa5_panel_funcs,
+				   DRM_MODE_CONNECTOR_DSI);
+	if (IS_ERR(ctx))
+		return PTR_ERR(ctx);
+
+	ctx->desc = device_get_match_data(dev);
+
+	ret = devm_regulator_bulk_get_const(dev, ARRAY_SIZE(s6e3fa5_supplies),
+					    s6e3fa5_supplies, &ctx->supplies);
+	if (ret < 0)
+		return dev_err_probe(dev, ret, "Failed to get regulators\n");
+
+	ctx->enable_gpio = devm_gpiod_get(dev, "enable", GPIOD_OUT_HIGH);
+	if (IS_ERR(ctx->enable_gpio))
+		return dev_err_probe(dev, PTR_ERR(ctx->enable_gpio),
+				     "Failed to get enable-gpios\n");
+
+	ctx->reset_gpio = devm_gpiod_get(dev, "reset", GPIOD_OUT_HIGH);
+	if (IS_ERR(ctx->reset_gpio))
+		return dev_err_probe(dev, PTR_ERR(ctx->reset_gpio),
+				     "Failed to get reset-gpios\n");
+
+	ctx->dsi = dsi;
+	mipi_dsi_set_drvdata(dsi, ctx);
+
+	dsi->lanes = 4;
+	dsi->format = MIPI_DSI_FMT_RGB888;
+	dsi->mode_flags = MIPI_DSI_MODE_VIDEO_BURST | MIPI_DSI_MODE_VIDEO_HSE |
+			  MIPI_DSI_MODE_NO_EOT_PACKET |
+			  MIPI_DSI_CLOCK_NON_CONTINUOUS;
+
+	ctx->panel.prepare_prev_first = true;
+
+	ctx->panel.backlight = s6e3fa5_create_backlight(dsi);
+	if (IS_ERR(ctx->panel.backlight))
+		return dev_err_probe(dev, PTR_ERR(ctx->panel.backlight),
+				     "Failed to create backlight\n");
+
+	ret = devm_drm_panel_add(dev, &ctx->panel);
+	if (ret)
+		return ret;
+
+	ret = devm_mipi_dsi_attach(dev, dsi);
+	if (ret < 0)
+		return dev_err_probe(dev, ret, "Failed to attach to DSI host\n");
+
+	return 0;
+}
+
+static const struct s6e3fa5_desc s6e3fa3_desc = {
+	.init = s6e3fa3_init,
+};
+
+static const struct s6e3fa5_desc s6e3fa5_desc = {
+	.init = s6e3fa5_init,
+};
+
+static const struct of_device_id s6e3fa5_of_match[] = {
+	{ .compatible = "samsung,s6e3fa3", .data = &s6e3fa3_desc },
+	{ .compatible = "samsung,s6e3fa5", .data = &s6e3fa5_desc },
+	{ /* sentinel */ }
+};
+MODULE_DEVICE_TABLE(of, s6e3fa5_of_match);
+
+static struct mipi_dsi_driver s6e3fa5_driver = {
+	.probe = s6e3fa5_probe,
+	.driver = {
+		.name = "panel-samsung-s6e3fa5",
+		.of_match_table = s6e3fa5_of_match,
+	},
+};
+module_mipi_dsi_driver(s6e3fa5_driver);
+
+MODULE_AUTHOR("Vladlen Grachev <webholt@gmail.com>");
+MODULE_DESCRIPTION("DRM driver for Samsung S6E3FA3 and S6E3FA5 DSI panels");
+MODULE_LICENSE("GPL");

-- 
2.56.1

