From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 02:47:22 -0600
Subject: [PATCH 5/5] drm/panel: himax-hx83112a: Add Retroid Pocket Duo Lite
 Top Panel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-duolite-top-panel-v1-5-a06d7cbf8022@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798102059; l=10399;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=O1cDxkULpquNJKhQJYT23hbPgwTnQwtcetGY/+6ZM2M=;
 b=eLKBm/fTu2BWGXkLG3BgKy4E0moIS29RH0E9cOkbuxibTtSU6Q7+isp5xAR/WG0g5Q+8VrLAz
 VB7GMgudyMsB+aBObzoD92heeMYPfdLia3sB4k7yt/Kkt09hmMFlIwd
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for the 1080x1920 panel used in the Duo Lite.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/gpu/drm/panel/panel-himax-hx83112a.c | 171 ++++++++++++++++++++++++++-
 1 file changed, 170 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/panel/panel-himax-hx83112a.c b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
index 61f1c5908b219..d0f7a160bf484 100644
--- a/drivers/gpu/drm/panel/panel-himax-hx83112a.c
+++ b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
@@ -35,7 +35,7 @@
 #define HX83112A_SETTP1		0xe7
 #define HX83112A_UNKNOWN1	0xe9
 
-#define HX83112A_VREG_MAX	3
+#define HX83112A_VREG_MAX	6
 
 struct hx83112a_supply_desc {
 	const char *name;
@@ -209,6 +209,141 @@ static int hx83112a_on(struct mipi_dsi_device *dsi)
 	return dsi_ctx.accum_err;
 }
 
+static int retroidpocket_duolite_top_on(struct mipi_dsi_device *dsi)
+{
+	struct mipi_dsi_multi_context dsi_ctx = { .dsi = dsi };
+
+	dsi->mode_flags |= MIPI_DSI_MODE_LPM;
+
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETEXTC, 0x83, 0x11, 0x2a);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xcf, 0x00, 0x14, 0xc0);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETPANEL, 0x08);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xc9, 0x04, 0x0a, 0x8c, 0x01);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETPOWER1,
+				     0x08, 0x29, 0x29, 0x80, 0x80, 0x4f, 0x4a, 0xaa);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETDISP,
+				     0x00, 0x02, 0x00, 0x70, 0x80, 0x00, 0x08, 0x2a,
+				     0x1a, 0x11, 0x15, 0x00, 0x10, 0xa3, 0x87);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETPOWER2, 0x2c, 0x2c);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETDRV,
+				     0x02, 0xd4, 0x02, 0xd4, 0x02, 0xba, 0x04, 0xd4,
+				     0x00, 0x00, 0x04, 0xd4, 0x00, 0xff, 0x00, 0xff,
+				     0x00, 0x00, 0x0c, 0x12, 0x00, 0x2d, 0x0e, 0x0e,
+				     0x13, 0x00, 0x8e);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETTCON,
+				     0x00, 0x00, 0x04, 0xe0, 0x33, 0x00, 0x20, 0x40);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, 0xb6, 0x7b, 0x7b, 0xe3);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP0,
+				     0xc0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x05,
+				     0x05, 0x04, 0x04, 0x00, 0x1f, 0x0b, 0x0b, 0x0b,
+				     0x0b, 0x32, 0x10, 0x0a, 0x00, 0x0a, 0x32, 0x16,
+				     0x23, 0x06, 0x23, 0x32, 0x10, 0x06, 0x00, 0x06,
+				     0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x0a,
+				     0x07, 0x8b);
+	mipi_dsi_usleep_range(&dsi_ctx, 25000, 26000);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x01);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETCLOCK, 0x25, 0x11, 0x00);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x00);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP1,
+				     0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18,
+				     0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18,
+				     0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18,
+				     0x40, 0x40, 0x19, 0x19, 0x18, 0x18, 0x20, 0x20,
+				     0x04, 0x04, 0x03, 0x03, 0x02, 0x02, 0x01, 0x01,
+				     0x00, 0x00, 0x31, 0x31, 0x30, 0x30, 0x2f, 0x2f);
+	mipi_dsi_usleep_range(&dsi_ctx, 25000, 26000);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP2,
+				     0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18,
+				     0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18,
+				     0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18,
+				     0x40, 0x40, 0x19, 0x19, 0x18, 0x18, 0x20, 0x20,
+				     0x00, 0x00, 0x01, 0x01, 0x02, 0x02, 0x03, 0x03,
+				     0x04, 0x04, 0x31, 0x31, 0x30, 0x30, 0x2f, 0x2f);
+	mipi_dsi_usleep_range(&dsi_ctx, 25000, 26000);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP3,
+				     0xaa, 0xaa, 0xaa, 0xba, 0xff, 0xea, 0xaa, 0xaa,
+				     0xaa, 0xba, 0xff, 0xea, 0xaa, 0xaa, 0xaa, 0xba,
+				     0xaa, 0xaa, 0xaa, 0xaa, 0xaa, 0xba, 0xaa, 0xaa);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x01);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP3,
+				     0xaa, 0xaa, 0xaa, 0xea, 0xff, 0xff, 0xaa, 0xaa,
+				     0xaa, 0xea, 0xff, 0xff, 0xaa, 0xaa, 0xaa, 0xea,
+				     0xff, 0xff, 0xaa, 0xaa, 0xaa, 0xea, 0xff, 0xff);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x02);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP3,
+				     0xaa, 0xaa, 0xaa, 0xea, 0xff, 0xff, 0xaa, 0xaa,
+				     0xaa, 0xea, 0xff, 0xff);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x03);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP3,
+				     0xaa, 0xaa, 0xaa, 0xba, 0xff, 0xea, 0xaa, 0xaa,
+				     0xaa, 0xba, 0xff, 0xea, 0xaa, 0xaa, 0xaa, 0xeb,
+				     0xff, 0xff, 0xaa, 0xaa, 0xaa, 0xeb, 0xff, 0xff);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x00);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETTP1,
+				     0x0f, 0x0f, 0x1e, 0x74, 0x1e, 0x72, 0x00, 0x50,
+				     0x02, 0x02, 0x00, 0x00, 0x02, 0x02, 0x02, 0x05,
+				     0x14, 0x14, 0x32, 0xb9, 0x23, 0xb9, 0x08);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x01);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETTP1,
+				     0x02, 0x00, 0x80, 0x01, 0x80, 0x0e, 0x85, 0x0f);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x02);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETTP1,
+				     0x00, 0x00, 0x08, 0x00, 0x01, 0x00, 0x00, 0x00,
+				     0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
+				     0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x00,
+				     0x00, 0x00, 0x00, 0x02, 0x00);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x00);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_UNKNOWN1, 0xc3);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETCLOCK, 0xd2, 0x35);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_UNKNOWN1, 0x3f);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETDGCLUT, 0x01);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x01);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_UNKNOWN1, 0xc8);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETGIP0, 0x81);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_UNKNOWN1, 0x3f);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x00);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETDGCLUT, 0x01, 0x00);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x01);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETDGCLUT,
+				     0xff, 0xfa, 0xf5, 0xef, 0xeb, 0xe6, 0xe1, 0xd7,
+				     0xd2, 0xcd, 0xc7, 0xc2, 0xbe, 0xb8, 0xb3, 0xae,
+				     0xa9, 0xa3, 0x9e, 0x95, 0x8c, 0x83, 0x7b, 0x73,
+				     0x6b, 0x63, 0x5b, 0x54, 0x4d, 0x47, 0x40, 0x3a,
+				     0x33, 0x2d, 0x26, 0x20, 0x1a, 0x14, 0x0e, 0x09,
+				     0x06, 0x04, 0x02, 0x01, 0x00, 0x03, 0x56, 0xaf,
+				     0x24, 0x3d, 0x14, 0x0e, 0x1d, 0x5a, 0xb8, 0x3a,
+				     0x40);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x02);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETDGCLUT,
+				     0xff, 0xfa, 0xf5, 0xef, 0xeb, 0xe6, 0xe1, 0xd7,
+				     0xd2, 0xcd, 0xc7, 0xc2, 0xbe, 0xb8, 0xb3, 0xae,
+				     0xa9, 0xa3, 0x9e, 0x95, 0x8c, 0x83, 0x7b, 0x73,
+				     0x6b, 0x63, 0x5b, 0x54, 0x4d, 0x47, 0x40, 0x3a,
+				     0x33, 0x2d, 0x26, 0x20, 0x1a, 0x14, 0x0e, 0x09,
+				     0x06, 0x04, 0x02, 0x01, 0x00, 0x03, 0x56, 0xaf,
+				     0x24, 0x3d, 0x14, 0x0e, 0x1d, 0x5a, 0xb8, 0x3a,
+				     0x40);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x03);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETDGCLUT,
+				     0xff, 0xfa, 0xf5, 0xef, 0xeb, 0xe6, 0xe1, 0xd7,
+				     0xd2, 0xcd, 0xc7, 0xc2, 0xbe, 0xb8, 0xb3, 0xae,
+				     0xa9, 0xa3, 0x9e, 0x95, 0x8c, 0x83, 0x7b, 0x73,
+				     0x6b, 0x63, 0x5b, 0x54, 0x4d, 0x47, 0x40, 0x3a,
+				     0x33, 0x2d, 0x26, 0x20, 0x1a, 0x14, 0x0e, 0x09,
+				     0x06, 0x04, 0x02, 0x01, 0x00, 0x03, 0x56, 0xaf,
+				     0x24, 0x3d, 0x14, 0x0e, 0x1d, 0x5a, 0xb8, 0x3a,
+				     0x40);
+	mipi_dsi_dcs_write_seq_multi(&dsi_ctx, HX83112A_SETBANK, 0x00);
+
+	mipi_dsi_dcs_exit_sleep_mode_multi(&dsi_ctx);
+	mipi_dsi_msleep(&dsi_ctx, 120);
+
+	mipi_dsi_dcs_set_display_on_multi(&dsi_ctx);
+	mipi_dsi_msleep(&dsi_ctx, 20);
+
+	return dsi_ctx.accum_err;
+}
+
 static int hx83112a_disable(struct drm_panel *panel)
 {
 	struct hx83112a_panel *ctx = to_hx83112a_panel(panel);
@@ -303,6 +438,38 @@ static struct hx83112a_desc hx83112a_panel_desc = {
 	.init_sequence = hx83112a_on,
 };
 
+static const struct drm_display_mode retroidpocket_duolite_top_mode = {
+	.clock = (1080 + 28 + 12 + 16) * (1920 + 44 + 5 + 5) * 60 / 1000,
+	.hdisplay = 1080,
+	.hsync_start = 1080 + 28,
+	.hsync_end = 1080 + 28 + 12,
+	.htotal = 1080 + 28 + 12 + 16,
+	.vdisplay = 1920,
+	.vsync_start = 1920 + 44,
+	.vsync_end = 1920 + 44 + 5,
+	.vtotal = 1920 + 44 + 5 + 5,
+	.width_mm = 68,
+	.height_mm = 121,
+	.type = DRM_MODE_TYPE_DRIVER,
+};
+
+static const struct hx83112a_supply_desc retroidpocket_duolite_panel_top_supply_descs[] = {
+	{ .name = "vddio",	.post_enable_us = 20000,	.post_disable_us = 0	},
+	{ .name = "vci",	.post_enable_us = 1000,		.post_disable_us = 2000	},
+	{ .name = "vdd",	.post_enable_us = 0,		.post_disable_us = 2000	},
+	{ .name = "vdd1",	.post_enable_us = 0,		.post_disable_us = 0	},
+	{ .name = "vsp",	.post_enable_us = 1000,		.post_disable_us = 0	},
+	{ .name = "vsn",	.post_enable_us = 5000,		.post_disable_us = 1000	},
+};
+
+static struct hx83112a_desc retroidpocket_duolite_panel_top_desc = {
+	.mode = &retroidpocket_duolite_top_mode,
+	.mode_flags = MIPI_DSI_MODE_VIDEO | MIPI_DSI_CLOCK_NON_CONTINUOUS,
+	.supplies_desc = retroidpocket_duolite_panel_top_supply_descs,
+	.num_supplies = ARRAY_SIZE(retroidpocket_duolite_panel_top_supply_descs),
+	.init_sequence = retroidpocket_duolite_top_on,
+};
+
 static int hx83112a_get_modes(struct drm_panel *panel,
 				  struct drm_connector *connector)
 {
@@ -386,6 +553,8 @@ static int hx83112a_probe(struct mipi_dsi_device *dsi)
 
 static const struct of_device_id hx83112a_of_match[] = {
 	{ .compatible = "djn,9a-3r063-1102b", .data = &hx83112a_panel_desc },
+	{ .compatible = "retroidpocket,duolite-panel-top",
+		.data = &retroidpocket_duolite_panel_top_desc },
 	{ /* sentinel */ }
 };
 MODULE_DEVICE_TABLE(of, hx83112a_of_match);

-- 
2.56.1

