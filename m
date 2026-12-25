From: Nizat Mikayilli <nacht@dxdmail.cc>
Date: Fri, 25 Dec 2026 13:26:43 +0100
Subject: [PATCH v2 2/4] drm/panel: anapass-ana38407: Drop vddio supply
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gts9wifi-enable-display-v2-2-9753842637b4@dxdmail.cc>
References: <20261225-gts9wifi-enable-display-v2-0-9753842637b4@dxdmail.cc>
In-Reply-To: <20261225-gts9wifi-enable-display-v2-0-9753842637b4@dxdmail.cc>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Nizat Mikayilli <nacht@dxdmail.cc>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798201602; l=2972;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=r8Kpq0FyYjr4WPPibpoKhUuaFQ6FF3a4URdtu2Z1elw=;
 b=Z6Bj9NjfB01DGc1rbCvzqq5G0cx1D4xWvmb/PNbOKWqG2ga9etLGbYznbNeaCIod87PL0HZR7
 XM2GGF1X2NdCD6dx2gRgXc23pP8zn6yIadbYVk9yLKiNktYdh0g3kRg
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The panel node in the vendor device tree of the Galaxy Tab S9 Wi-Fi lists
only one supply, which the binding describes as vci. The panel also works
with L12B turned off. The binding example used it as vddio-supply.

vddio-supply is gone from the binding, so the driver would only get a
dummy regulator and a warning. Request just vci, as a single regulator.

Fixes: ca92eaa7e716 ("drm/panel: Add driver for Anapass ANA38407 DDIC")
Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
 drivers/gpu/drm/panel/panel-anapass-ana38407.c | 25 +++++++++++--------------
 1 file changed, 11 insertions(+), 14 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-anapass-ana38407.c b/drivers/gpu/drm/panel/panel-anapass-ana38407.c
index dbacdc658495..859608650e42 100644
--- a/drivers/gpu/drm/panel/panel-anapass-ana38407.c
+++ b/drivers/gpu/drm/panel/panel-anapass-ana38407.c
@@ -23,15 +23,10 @@ struct ana38407 {
 	struct drm_panel panel;
 	struct mipi_dsi_device *dsi;
 	struct drm_dsc_config dsc;
-	struct regulator_bulk_data *supplies;
+	struct regulator *vci;
 	struct gpio_desc *reset_gpio;
 };
 
-static const struct regulator_bulk_data ana38407_supplies[] = {
-	{ .supply = "vddio" },
-	{ .supply = "vci" },
-};
-
 static inline struct ana38407 *to_ana38407(struct drm_panel *panel)
 {
 	return container_of(panel, struct ana38407, panel);
@@ -142,9 +137,11 @@ static int ana38407_prepare(struct drm_panel *panel)
 	struct ana38407 *ctx = to_ana38407(panel);
 	int ret;
 
-	ret = regulator_bulk_enable(ARRAY_SIZE(ana38407_supplies), ctx->supplies);
-	if (ret < 0)
+	ret = regulator_enable(ctx->vci);
+	if (ret < 0) {
+		dev_err(panel->dev, "Failed to enable vci: %d\n", ret);
 		return ret;
+	}
 
 	usleep_range(11000, 12000);
 	gpiod_set_value_cansleep(ctx->reset_gpio, 1);
@@ -157,7 +154,7 @@ static int ana38407_prepare(struct drm_panel *panel)
 	if (ret < 0) {
 		gpiod_set_value_cansleep(ctx->reset_gpio, 1);
 		usleep_range(15000, 16000);
-		regulator_bulk_disable(ARRAY_SIZE(ana38407_supplies), ctx->supplies);
+		regulator_disable(ctx->vci);
 	}
 
 	return ret;
@@ -186,7 +183,7 @@ static int ana38407_unprepare(struct drm_panel *panel)
 
 	gpiod_set_value_cansleep(ctx->reset_gpio, 1);
 	usleep_range(15000, 16000);
-	regulator_bulk_disable(ARRAY_SIZE(ana38407_supplies), ctx->supplies);
+	regulator_disable(ctx->vci);
 
 	return 0;
 }
@@ -257,10 +254,10 @@ static int ana38407_probe(struct mipi_dsi_device *dsi)
 	if (IS_ERR(ctx))
 		return PTR_ERR(ctx);
 
-	ret = devm_regulator_bulk_get_const(dev, ARRAY_SIZE(ana38407_supplies),
-					    ana38407_supplies, &ctx->supplies);
-	if (ret < 0)
-		return ret;
+	ctx->vci = devm_regulator_get(dev, "vci");
+	if (IS_ERR(ctx->vci))
+		return dev_err_probe(dev, PTR_ERR(ctx->vci),
+				     "Failed to get vci-supply\n");
 
 	ctx->reset_gpio = devm_gpiod_get(dev, "reset", GPIOD_OUT_LOW);
 	if (IS_ERR(ctx->reset_gpio))

-- 
2.56.1

