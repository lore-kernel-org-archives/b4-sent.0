From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 02:47:19 -0600
Subject: [PATCH 2/5] drm/panel: himax-hx83112a: Add panel orientation
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-duolite-top-panel-v1-2-a06d7cbf8022@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798102059; l=2023;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=PGm7DiDZNI+R+lYpy2lKPtwrC1gIJcqeWJNp8F9zK9I=;
 b=0LNfalcp3PHbvKw8zCgNUoUsAiaIhZmUrvsSYOWUW7xmRse84GEmw9E2r1qBUxJ13OwT8aC7m
 fV8+6J9iPFFDPHI2Vn1b3wuytRSSDsQeSlxKWflluwFKhM5Ag5ukHvG
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fetch orientation from the device tree if provided.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/gpu/drm/panel/panel-himax-hx83112a.c | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)

diff --git a/drivers/gpu/drm/panel/panel-himax-hx83112a.c b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
index 36ebfad7a3e9d..bcc318b5e79f3 100644
--- a/drivers/gpu/drm/panel/panel-himax-hx83112a.c
+++ b/drivers/gpu/drm/panel/panel-himax-hx83112a.c
@@ -12,6 +12,7 @@
 
 #include <drm/drm_mipi_dsi.h>
 #include <drm/drm_modes.h>
+#include <drm/drm_of.h>
 #include <drm/drm_panel.h>
 #include <drm/drm_probe_helper.h>
 
@@ -39,6 +40,7 @@ struct hx83112a_panel {
 	struct mipi_dsi_device *dsi;
 	struct regulator_bulk_data supplies[3];
 	struct gpio_desc *reset_gpio;
+	enum drm_panel_orientation orientation;
 };
 
 static inline struct hx83112a_panel *to_hx83112a_panel(struct drm_panel *panel)
@@ -256,11 +258,19 @@ static int hx83112a_get_modes(struct drm_panel *panel,
 	return drm_connector_helper_get_modes_fixed(connector, &hx83112a_mode);
 }
 
+static enum drm_panel_orientation hx83112a_get_orientation(struct drm_panel *panel)
+{
+	struct hx83112a_panel *ctx = to_hx83112a_panel(panel);
+
+	return ctx->orientation;
+}
+
 static const struct drm_panel_funcs hx83112a_panel_funcs = {
 	.prepare = hx83112a_prepare,
 	.unprepare = hx83112a_unprepare,
 	.disable = hx83112a_disable,
 	.get_modes = hx83112a_get_modes,
+	.get_orientation = hx83112a_get_orientation,
 };
 
 static int hx83112a_probe(struct mipi_dsi_device *dsi)
@@ -299,6 +309,12 @@ static int hx83112a_probe(struct mipi_dsi_device *dsi)
 
 	ctx->panel.prepare_prev_first = true;
 
+	ret = drm_of_get_panel_orientation(dev->of_node, &ctx->orientation);
+	if (ret < 0) {
+		dev_err(dev, "Failed to get orientation %d\n", ret);
+		return ret;
+	}
+
 	ret = drm_panel_of_backlight(&ctx->panel);
 	if (ret)
 		return dev_err_probe(dev, ret, "Failed to get backlight\n");

-- 
2.56.1

