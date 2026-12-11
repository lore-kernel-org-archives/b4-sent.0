From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Fri, 11 Dec 2026 16:23:55 +0300
Subject: [PATCH RFC v2 5/5] drm/tiny: Add a driver for the Securifi Almond+
 LCD
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-almondplus-drm-gpio-rfc-v2-5-b018f31ac0bf@gmail.com>
References: <20261211-b4-almondplus-drm-gpio-rfc-v2-0-b018f31ac0bf@gmail.com>
In-Reply-To: <20261211-b4-almondplus-drm-gpio-rfc-v2-0-b018f31ac0bf@gmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Noralf_Tr=C3=B8nnes?= <noralf@tronnes.org>, 
 Thierry Reding <treding@nvidia.com>, Linus Walleij <linusw@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jessica Zhang <jesszhan0024@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796995430; l=16487;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=hw8giVxAku7pek7mcNoPIvdA6ixewcsvOI571/QTnbk=;
 b=zuaYnzrpoOjL/6EujRixNZaJq5rfiDttmb0ga8D60medHXNUUkJvlz0knnvP5olkg/qqilWuG
 tJWOL/4pwAWAU89NOvV3n6BZvhDBpSGZTMIzwum9W+AqHY2tPW0q2zQ
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Drive the 480x320 panel using MIPI DBI helpers with a parallel GPIO
transport. Transfer commands and parameters on D0 through D7 and send
RGB565 pixels on all 16 data pins. Reuse the DBI damage and format
conversion paths, the shmem DRM client and a separate backlight device.

Use the initialization parameters and timing from the board's working
framebuffer driver. Keep the read strobe inactive because the display
path only issues write commands.

Skip plane updates when the panel has not been successfully enabled.
Guard the enable, update and disable callbacks against unplug. During
remove, switch off the hardware after DRM has drained in-flight access
and shut down the atomic state, while the managed resources still exist.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 MAINTAINERS                             |   7 +
 drivers/gpu/drm/tiny/Kconfig            |  14 +
 drivers/gpu/drm/tiny/Makefile           |   1 +
 drivers/gpu/drm/tiny/almondplus-panel.c | 442 ++++++++++++++++++++++++++++++++
 4 files changed, 464 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 2f49dfb82fa2..a629f5e33f6b 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -8714,6 +8714,13 @@ M:	Marijn Suijten <marijn.suijten@somainline.org>
 S:	Maintained
 F:	Documentation/devicetree/bindings/display/panel/samsung,sofef01-m.yaml
 
+DRM DRIVER FOR SECURIFI ALMOND+ LCD PANEL
+M:	Fil Dunsky <filipp.dunsky@gmail.com>
+L:	dri-devel@lists.freedesktop.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/display/panel/securifi,almondplus-panel.yaml
+F:	drivers/gpu/drm/tiny/almondplus-panel.c
+
 DRM DRIVER FOR SHARP MEMORY LCD
 M:	Alex Lanzano <lanzano.alex@gmail.com>
 S:	Maintained
diff --git a/drivers/gpu/drm/tiny/Kconfig b/drivers/gpu/drm/tiny/Kconfig
index f0e72d4b6a47..e64ac596d5ca 100644
--- a/drivers/gpu/drm/tiny/Kconfig
+++ b/drivers/gpu/drm/tiny/Kconfig
@@ -1,5 +1,19 @@
 # SPDX-License-Identifier: GPL-2.0-only
 
+config DRM_ALMONDPLUS_PANEL
+	tristate "Securifi Almond+ LCD panel"
+	depends on DRM && MMU && OF && GPIOLIB
+	select BACKLIGHT_CLASS_DEVICE
+	select DRM_CLIENT_SELECTION
+	select DRM_GEM_SHMEM_HELPER
+	select DRM_MIPI_DBI
+	help
+	  DRM support for the 480x320 display on the Securifi Almond+
+	  router, connected by a 16-bit parallel GPIO bus.
+
+	  To compile this driver as a module, choose M here: the module
+	  will be called almondplus-panel.
+
 config DRM_APPLETBDRM
 	tristate "DRM support for Apple Touch Bars"
 	depends on DRM && USB && MMU
diff --git a/drivers/gpu/drm/tiny/Makefile b/drivers/gpu/drm/tiny/Makefile
index 48d30bf6152f..56e75b08b7b9 100644
--- a/drivers/gpu/drm/tiny/Makefile
+++ b/drivers/gpu/drm/tiny/Makefile
@@ -1,5 +1,6 @@
 # SPDX-License-Identifier: GPL-2.0-only
 
+obj-$(CONFIG_DRM_ALMONDPLUS_PANEL)	+= almondplus-panel.o
 obj-$(CONFIG_DRM_APPLETBDRM)		+= appletbdrm.o
 obj-$(CONFIG_DRM_ARCPGU)		+= arcpgu.o
 obj-$(CONFIG_DRM_BOCHS)			+= bochs.o
diff --git a/drivers/gpu/drm/tiny/almondplus-panel.c b/drivers/gpu/drm/tiny/almondplus-panel.c
new file mode 100644
index 000000000000..de6b88bea060
--- /dev/null
+++ b/drivers/gpu/drm/tiny/almondplus-panel.c
@@ -0,0 +1,442 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Parallel LCD panel on the Securifi Almond+ router.
+ *
+ * The panel uses a 16-bit Intel 8080-style DBI bus for pixels and its low
+ * eight data lines for commands and command parameters.
+ */
+
+#include <linux/backlight.h>
+#include <linux/delay.h>
+#include <linux/gpio/consumer.h>
+#include <linux/module.h>
+#include <linux/of.h>
+#include <linux/platform_device.h>
+#include <linux/sched.h>
+#include <linux/unaligned.h>
+
+#include <drm/clients/drm_client_setup.h>
+#include <drm/drm_atomic_helper.h>
+#include <drm/drm_drv.h>
+#include <drm/drm_fbdev_shmem.h>
+#include <drm/drm_fourcc.h>
+#include <drm/drm_gem.h>
+#include <drm/drm_gem_shmem_helper.h>
+#include <drm/drm_managed.h>
+#include <drm/drm_mipi_dbi.h>
+#include <drm/drm_modeset_helper.h>
+#include <drm/drm_print.h>
+#include <drm/drm_probe_helper.h>
+#include <video/mipi_display.h>
+
+#define ALMONDPLUS_WIDTH	480
+#define ALMONDPLUS_HEIGHT	320
+#define ALMONDPLUS_DATA_LINES	16
+
+struct almondplus_panel {
+	struct mipi_dbi_dev dbidev;
+	struct drm_plane plane;
+	struct drm_crtc crtc;
+	struct drm_encoder encoder;
+	struct drm_connector connector;
+	struct gpio_descs *data;
+	struct gpio_desc *wr;
+	struct gpio_desc *cs;
+	struct gpio_desc *dc;
+	struct gpio_desc *rd;
+	struct gpio_desc *reset;
+	bool enabled;
+};
+
+static struct almondplus_panel *to_almondplus_panel(struct drm_device *drm)
+{
+	return container_of(drm_to_mipi_dbi_dev(drm), struct almondplus_panel,
+			    dbidev);
+}
+
+static int almondplus_write(struct almondplus_panel *panel, u16 word)
+{
+	unsigned long bits = word;
+	int ret;
+
+	ret = gpiod_multi_set_value_cansleep(panel->data, &bits);
+	if (ret)
+		return ret;
+
+	ret = gpiod_set_value_cansleep(panel->wr, 1);
+	if (ret)
+		return ret;
+
+	return gpiod_set_value_cansleep(panel->wr, 0);
+}
+
+static int almondplus_command(struct mipi_dbi *dbi, u8 *cmd, u8 *data,
+			      size_t len)
+{
+	struct mipi_dbi_dev *dbidev = container_of(dbi, struct mipi_dbi_dev, dbi);
+	struct almondplus_panel *panel = to_almondplus_panel(&dbidev->drm);
+	bool pixels = *cmd == MIPI_DCS_WRITE_MEMORY_START;
+	size_t i;
+	int ret, idle;
+
+	if (pixels && (!len || len % 2 ||
+		       len > 2 * ALMONDPLUS_WIDTH * ALMONDPLUS_HEIGHT))
+		return -EINVAL;
+
+	ret = gpiod_set_value_cansleep(panel->dc, 0);
+	if (ret)
+		return ret;
+
+	ret = gpiod_set_value_cansleep(panel->cs, 1);
+	if (ret)
+		return ret;
+
+	ret = almondplus_write(panel, *cmd);
+	if (!ret && len)
+		ret = gpiod_set_value_cansleep(panel->dc, 1);
+	for (i = 0; !ret && i < len; i += pixels ? 2 : 1) {
+		ret = almondplus_write(panel, pixels ? get_unaligned_le16(data + i) :
+				       data[i]);
+		if (pixels && !(i % (2 * ALMONDPLUS_WIDTH)))
+			cond_resched();
+	}
+
+	/* Deselect first so returning WR to idle can't latch partial data. */
+	idle = gpiod_set_value_cansleep(panel->cs, 0);
+	if (ret)
+		gpiod_set_value_cansleep(panel->wr, 0);
+
+	return ret ?: idle;
+}
+
+struct almondplus_init_cmd {
+	u8 command;
+	u8 len;
+	u16 delay_ms;
+	u8 data[15];
+};
+
+/* Register values and delays used by the board's working display firmware. */
+static const struct almondplus_init_cmd almondplus_init[] = {
+	{ 0xe0, 15, 0, { 0x00, 0x07, 0x10, 0x09, 0x17, 0x0b, 0x40, 0x8a,
+			 0x4b, 0x0a, 0x0d, 0x0f, 0x15, 0x16, 0x0f } },
+	{ 0xe1, 15, 120, { 0x00, 0x1a, 0x1b, 0x02, 0x0d, 0x05, 0x30, 0x35,
+			   0x43, 0x02, 0x0a, 0x09, 0x32, 0x36, 0x0f } },
+	{ 0xb1, 1, 0, { 0xa0 } },
+	{ 0xb4, 1, 0, { 0x02 } },
+	{ 0xc0, 2, 0, { 0x17, 0x15 } },
+	{ 0xc1, 1, 0, { 0x41 } },
+	{ 0xc5, 3, 120, { 0x00, 0x0a, 0x80 } },
+	{ 0xb6, 1, 0, { 0x02 } },
+	{ MIPI_DCS_SET_ADDRESS_MODE, 1, 0, { 0xe8 } },
+	{ MIPI_DCS_SET_PIXEL_FORMAT, 1, 0, { 0x55 } },
+	{ 0xbe, 2, 0, { 0x00, 0x04 } },
+	{ 0xe9, 1, 0, { 0x00 } },
+	{ 0xf7, 4, 0, { 0xa9, 0x51, 0x2c, 0x82 } },
+	{ MIPI_DCS_EXIT_SLEEP_MODE, 0, 120 },
+	{ MIPI_DCS_SET_DISPLAY_ON, 0, 20 },
+};
+
+static void almondplus_panel_disable(struct almondplus_panel *panel)
+{
+	panel->enabled = false;
+	backlight_disable(panel->dbidev.backlight);
+	gpiod_set_value_cansleep(panel->reset, 1);
+}
+
+static void almondplus_crtc_enable(struct drm_crtc *crtc,
+				   struct drm_atomic_commit *state)
+{
+	struct almondplus_panel *panel = to_almondplus_panel(crtc->dev);
+	struct mipi_dbi_dev *dbidev = &panel->dbidev;
+	unsigned int i;
+	int ret, idx;
+
+	if (!drm_dev_enter(crtc->dev, &idx))
+		return;
+
+	/* Reset is active low, so logical 0 releases it. */
+	ret = gpiod_set_value_cansleep(panel->reset, 1);
+	if (ret)
+		goto out_error;
+
+	usleep_range(10000, 11000);
+	ret = gpiod_set_value_cansleep(panel->reset, 0);
+	if (ret)
+		goto out_error;
+
+	msleep(120);
+	for (i = 0; i < ARRAY_SIZE(almondplus_init); i++) {
+		const struct almondplus_init_cmd *cmd = &almondplus_init[i];
+
+		ret = mipi_dbi_command_stackbuf(&dbidev->dbi, cmd->command,
+						cmd->data, cmd->len);
+		if (ret)
+			goto out_error;
+		if (cmd->delay_ms)
+			msleep(cmd->delay_ms);
+	}
+
+	ret = backlight_enable(dbidev->backlight);
+	if (ret)
+		goto out_error;
+
+	panel->enabled = true;
+	drm_dev_exit(idx);
+	return;
+
+out_error:
+	almondplus_panel_disable(panel);
+	drm_err(crtc->dev, "Failed to enable panel: %d\n", ret);
+	drm_dev_exit(idx);
+}
+
+static void almondplus_crtc_disable(struct drm_crtc *crtc,
+				    struct drm_atomic_commit *state)
+{
+	struct almondplus_panel *panel = to_almondplus_panel(crtc->dev);
+	int idx;
+
+	if (!drm_dev_enter(crtc->dev, &idx))
+		return;
+
+	almondplus_panel_disable(panel);
+	drm_dev_exit(idx);
+}
+
+static const struct drm_crtc_helper_funcs almondplus_crtc_helper_funcs = {
+	.mode_valid = drm_mipi_dbi_crtc_helper_mode_valid,
+	.atomic_check = drm_mipi_dbi_crtc_helper_atomic_check,
+	.atomic_enable = almondplus_crtc_enable,
+	.atomic_disable = almondplus_crtc_disable,
+};
+
+static const struct drm_crtc_funcs almondplus_crtc_funcs = {
+	DRM_MIPI_DBI_CRTC_FUNCS,
+	.destroy = drm_crtc_cleanup,
+};
+
+static const u32 almondplus_formats[] = { DRM_MIPI_DBI_PLANE_FORMATS };
+static const u64 almondplus_modifiers[] = { DRM_MIPI_DBI_PLANE_FORMAT_MODIFIERS };
+
+static const struct drm_plane_funcs almondplus_plane_funcs = {
+	DRM_MIPI_DBI_PLANE_FUNCS,
+	.destroy = drm_plane_cleanup,
+};
+
+static void almondplus_plane_atomic_update(struct drm_plane *plane,
+					   struct drm_atomic_commit *state)
+{
+	struct almondplus_panel *panel = to_almondplus_panel(plane->dev);
+	int idx;
+
+	if (!drm_dev_enter(plane->dev, &idx))
+		return;
+
+	if (panel->enabled)
+		drm_mipi_dbi_plane_helper_atomic_update(plane, state);
+	drm_dev_exit(idx);
+}
+
+static const struct drm_plane_helper_funcs almondplus_plane_helper_funcs = {
+	DRM_GEM_SHADOW_PLANE_HELPER_FUNCS,
+	.atomic_check = drm_mipi_dbi_plane_helper_atomic_check,
+	.atomic_update = almondplus_plane_atomic_update,
+};
+
+static const struct drm_encoder_funcs almondplus_encoder_funcs = {
+	.destroy = drm_encoder_cleanup,
+};
+
+static const struct drm_connector_funcs almondplus_connector_funcs = {
+	DRM_MIPI_DBI_CONNECTOR_FUNCS,
+	.destroy = drm_connector_cleanup,
+};
+
+static const struct drm_connector_helper_funcs almondplus_connector_helper_funcs = {
+	DRM_MIPI_DBI_CONNECTOR_HELPER_FUNCS,
+};
+
+static const struct drm_mode_config_funcs almondplus_mode_config_funcs = {
+	DRM_MIPI_DBI_MODE_CONFIG_FUNCS,
+};
+
+static const struct drm_mode_config_helper_funcs almondplus_mode_config_helpers = {
+	DRM_MIPI_DBI_MODE_CONFIG_HELPER_FUNCS,
+};
+
+static const struct drm_display_mode almondplus_mode = {
+	DRM_SIMPLE_MODE(ALMONDPLUS_WIDTH, ALMONDPLUS_HEIGHT, 0, 0),
+};
+
+DEFINE_DRM_GEM_FOPS(almondplus_fops);
+
+static const struct drm_driver almondplus_drm_driver = {
+	.driver_features = DRIVER_GEM | DRIVER_MODESET | DRIVER_ATOMIC,
+	.fops = &almondplus_fops,
+	DRM_GEM_SHMEM_DRIVER_OPS,
+	DRM_FBDEV_SHMEM_DRIVER_OPS,
+	.name = "almondplus-panel",
+	.desc = "Securifi Almond+ LCD",
+	.major = 1,
+	.minor = 0,
+};
+
+static int almondplus_modeset_init(struct almondplus_panel *panel)
+{
+	struct drm_device *drm = &panel->dbidev.drm;
+	int ret;
+
+	ret = drm_mipi_dbi_dev_init(&panel->dbidev, &almondplus_mode,
+				    DRM_FORMAT_RGB565, 0, 0);
+	if (ret)
+		return ret;
+
+	ret = drmm_mode_config_init(drm);
+	if (ret)
+		return ret;
+
+	drm->mode_config.min_width = ALMONDPLUS_WIDTH;
+	drm->mode_config.max_width = ALMONDPLUS_WIDTH;
+	drm->mode_config.min_height = ALMONDPLUS_HEIGHT;
+	drm->mode_config.max_height = ALMONDPLUS_HEIGHT;
+	drm->mode_config.preferred_depth = 16;
+	drm->mode_config.funcs = &almondplus_mode_config_funcs;
+	drm->mode_config.helper_private = &almondplus_mode_config_helpers;
+
+	ret = drm_universal_plane_init(drm, &panel->plane, 0, &almondplus_plane_funcs,
+				       almondplus_formats, ARRAY_SIZE(almondplus_formats),
+				       almondplus_modifiers, DRM_PLANE_TYPE_PRIMARY, NULL);
+	if (ret)
+		return ret;
+
+	drm_plane_helper_add(&panel->plane, &almondplus_plane_helper_funcs);
+	drm_plane_enable_fb_damage_clips(&panel->plane);
+
+	ret = drm_crtc_init_with_planes(drm, &panel->crtc, &panel->plane, NULL,
+					&almondplus_crtc_funcs, NULL);
+	if (ret)
+		return ret;
+
+	drm_crtc_helper_add(&panel->crtc, &almondplus_crtc_helper_funcs);
+
+	ret = drm_encoder_init(drm, &panel->encoder, &almondplus_encoder_funcs,
+			       DRM_MODE_ENCODER_NONE, NULL);
+	if (ret)
+		return ret;
+
+	panel->encoder.possible_crtcs = drm_crtc_mask(&panel->crtc);
+
+	ret = drm_connector_init(drm, &panel->connector, &almondplus_connector_funcs,
+				 DRM_MODE_CONNECTOR_Unknown);
+	if (ret)
+		return ret;
+
+	drm_connector_helper_add(&panel->connector, &almondplus_connector_helper_funcs);
+
+	ret = drm_connector_attach_encoder(&panel->connector, &panel->encoder);
+	if (ret)
+		return ret;
+
+	drm_mode_config_reset(drm);
+	return 0;
+}
+
+static int almondplus_probe(struct platform_device *pdev)
+{
+	struct device *dev = &pdev->dev;
+	struct almondplus_panel *panel;
+	struct drm_device *drm;
+	int ret;
+
+	panel = devm_drm_dev_alloc(dev, &almondplus_drm_driver,
+				   struct almondplus_panel, dbidev.drm);
+	if (IS_ERR(panel))
+		return PTR_ERR(panel);
+
+	drm = &panel->dbidev.drm;
+
+	panel->dbidev.backlight = devm_of_find_backlight(dev);
+	if (IS_ERR(panel->dbidev.backlight))
+		return PTR_ERR(panel->dbidev.backlight);
+	if (!panel->dbidev.backlight)
+		return dev_err_probe(dev, -EINVAL, "Missing backlight\n");
+
+	panel->cs = devm_gpiod_get(dev, "cs", GPIOD_OUT_LOW);
+	if (IS_ERR(panel->cs))
+		return dev_err_probe(dev, PTR_ERR(panel->cs), "Failed to get CS\n");
+
+	panel->wr = devm_gpiod_get(dev, "wr", GPIOD_OUT_LOW);
+	if (IS_ERR(panel->wr))
+		return dev_err_probe(dev, PTR_ERR(panel->wr), "Failed to get WR\n");
+
+	panel->rd = devm_gpiod_get(dev, "rd", GPIOD_OUT_LOW);
+	if (IS_ERR(panel->rd))
+		return dev_err_probe(dev, PTR_ERR(panel->rd), "Failed to get RD\n");
+
+	panel->dc = devm_gpiod_get(dev, "dc", GPIOD_OUT_LOW);
+	if (IS_ERR(panel->dc))
+		return dev_err_probe(dev, PTR_ERR(panel->dc), "Failed to get D/C\n");
+
+	panel->reset = devm_gpiod_get(dev, "reset", GPIOD_OUT_HIGH);
+	if (IS_ERR(panel->reset))
+		return dev_err_probe(dev, PTR_ERR(panel->reset), "Failed to get reset\n");
+
+	panel->data = devm_gpiod_get_array(dev, "data", GPIOD_OUT_LOW);
+	if (IS_ERR(panel->data))
+		return dev_err_probe(dev, PTR_ERR(panel->data), "Failed to get data lines\n");
+	if (panel->data->ndescs != ALMONDPLUS_DATA_LINES)
+		return dev_err_probe(dev, -EINVAL, "A 16-bit data bus is required\n");
+
+	mutex_init(&panel->dbidev.dbi.cmdlock);
+	panel->dbidev.dbi.dev = dev;
+	panel->dbidev.dbi.command = almondplus_command;
+
+	ret = almondplus_modeset_init(panel);
+	if (ret)
+		return ret;
+
+	ret = drm_dev_register(drm, 0);
+	if (ret)
+		return ret;
+
+	platform_set_drvdata(pdev, drm);
+	drm_client_setup(drm, NULL);
+	return 0;
+}
+
+static void almondplus_remove(struct platform_device *pdev)
+{
+	struct drm_device *drm = platform_get_drvdata(pdev);
+
+	drm_dev_unplug(drm);
+	drm_atomic_helper_shutdown(drm);
+
+	/* Atomic disable skips the hardware after unplug. */
+	almondplus_panel_disable(to_almondplus_panel(drm));
+}
+
+static void almondplus_shutdown(struct platform_device *pdev)
+{
+	drm_atomic_helper_shutdown(platform_get_drvdata(pdev));
+}
+
+static const struct of_device_id almondplus_of_match[] = {
+	{ .compatible = "securifi,almondplus-panel" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, almondplus_of_match);
+
+static struct platform_driver almondplus_driver = {
+	.driver = {
+		.name = "almondplus-panel",
+		.of_match_table = almondplus_of_match,
+	},
+	.probe = almondplus_probe,
+	.remove = almondplus_remove,
+	.shutdown = almondplus_shutdown,
+};
+module_platform_driver(almondplus_driver);
+
+MODULE_DESCRIPTION("DRM driver for the Securifi Almond+ LCD panel");
+MODULE_LICENSE("GPL");

-- 
2.53.0

