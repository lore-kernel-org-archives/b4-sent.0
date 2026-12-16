From: Maksym Holovach <nergzd@nergzd723.xyz>
Date: Wed, 16 Dec 2026 12:27:05 +0200
Subject: [PATCH 3/6] drm/panel: novatek-nt36536: Send the PPS from the init
 sequence
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-iceland-upstream-v1-3-2476ee171ea2@nergzd723.xyz>
References: <20261216-iceland-upstream-v1-0-2476ee171ea2@nergzd723.xyz>
In-Reply-To: <20261216-iceland-upstream-v1-0-2476ee171ea2@nergzd723.xyz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Pengyu Luo <mitltlatltl@gmail.com>
Cc: Markuss Broks <markuss.broks@gmail.com>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Maksym Holovach <nergzd@nergzd723.xyz>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797416846; l=3471;
 i=nergzd@nergzd723.xyz; s=20261216; h=from:subject:message-id;
 bh=u9gVVzLFbY3G15NZAqqaYlVnmdVvriKt56dw/SNJdWM=;
 b=TipEBQMl/jERQ/6mqLRNxpZ1HqFhxnJYYRrL28HPpMa7tQGtQIZUqYLz5tsQw7+ySwiEd6+zb
 T/izdDDmStuBgkYFD3clwfUIwPR7Gsqyvxf0aOCEmdPdEet4F4mZRf2
X-Developer-Key: i=nergzd@nergzd723.xyz; a=ed25519;
 pk=l4Kv6d/WWY9ktcvzgtfrNUijHOXbS+pA96S64LWOISc=
X-Endpoint-Received: by B4 Relay for nergzd@nergzd723.xyz/20261216 with auth_id=1896
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver sends the DSC picture parameter set after the init sequence,
which has already taken the panel out of sleep. Some panels need the
PPS before sleep out.

Pass the DSC configuration to the init sequence and send the PPS from
there, as panel-novatek-nt36532 does, so that each panel sends it where
it needs it. The existing panel sends it at the end of its init
sequence, where the driver sent it before, so there is no functional
change.

Signed-off-by: Maksym Holovach <nergzd@nergzd723.xyz>
---
 drivers/gpu/drm/panel/panel-novatek-nt36536.c | 21 +++++++++++++++------
 1 file changed, 15 insertions(+), 6 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-novatek-nt36536.c b/drivers/gpu/drm/panel/panel-novatek-nt36536.c
index 8bd125650168..8aaaed39d56d 100644
--- a/drivers/gpu/drm/panel/panel-novatek-nt36536.c
+++ b/drivers/gpu/drm/panel/panel-novatek-nt36536.c
@@ -46,7 +46,8 @@ struct panel_desc {
 	const struct drm_display_mode *modes;
 	unsigned int num_modes;
 
-	int (*init_sequence)(struct mipi_dsi_multi_context *dsi_ctx);
+	int (*init_sequence)(struct mipi_dsi_multi_context *dsi_ctx,
+			     const struct drm_dsc_config *dsc);
 
 	bool is_dual_dsi;
 	bool has_dcs_backlight;
@@ -69,6 +70,15 @@ static inline struct mipi_dsi_device *to_primary_dsi(struct novatek *ctx)
 	return ctx->desc->is_dual_dsi ? ctx->dsi[1] : ctx->dsi[0];
 }
 
+static void novatek_send_pps(struct mipi_dsi_multi_context *dsi_ctx,
+			     const struct drm_dsc_config *dsc)
+{
+	struct drm_dsc_picture_parameter_set pps;
+
+	drm_dsc_pps_payload_pack(&pps, dsc);
+	mipi_dsi_picture_parameter_set_multi(dsi_ctx, &pps);
+}
+
 static void novatek_reset(struct novatek *ctx)
 {
 	gpiod_set_value_cansleep(ctx->reset_gpio, 1);
@@ -86,7 +96,6 @@ static int novatek_prepare(struct drm_panel *panel)
 	struct novatek *ctx = to_novatek(panel);
 	struct mipi_dsi_device *dsi = to_primary_dsi(ctx);
 	struct mipi_dsi_multi_context dsi_ctx = { .dsi = dsi };
-	struct drm_dsc_picture_parameter_set pps;
 	struct device *dev = &dsi->dev;
 	int ret;
 
@@ -97,7 +106,7 @@ static int novatek_prepare(struct drm_panel *panel)
 
 	novatek_reset(ctx);
 
-	ret = ctx->desc->init_sequence(&dsi_ctx);
+	ret = ctx->desc->init_sequence(&dsi_ctx, &ctx->dsc);
 	if (ret < 0) {
 		dev_err(dev, "Failed to initialize panel: %d\n", ret);
 		gpiod_set_value_cansleep(ctx->reset_gpio, 1);
@@ -106,8 +115,6 @@ static int novatek_prepare(struct drm_panel *panel)
 		return ret;
 	}
 
-	drm_dsc_pps_payload_pack(&pps, &ctx->dsc);
-	mipi_dsi_picture_parameter_set_multi(&dsi_ctx, &pps);
 	mipi_dsi_compression_mode_multi(&dsi_ctx, true);
 	mipi_dsi_msleep(&dsi_ctx, 28);
 
@@ -209,7 +216,8 @@ static struct backlight_device *novatek_create_backlight(struct novatek *ctx)
 					      &novatek_bl_ops, &props);
 }
 
-static int csot_pp8807hb1_1_init_seq(struct mipi_dsi_multi_context *dsi_ctx)
+static int csot_pp8807hb1_1_init_seq(struct mipi_dsi_multi_context *dsi_ctx,
+				     const struct drm_dsc_config *dsc)
 {
 	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xff, 0x20);
 	mipi_dsi_dcs_write_seq_multi(dsi_ctx, 0xfb, 0x01);
@@ -270,6 +278,7 @@ static int csot_pp8807hb1_1_init_seq(struct mipi_dsi_multi_context *dsi_ctx)
 	mipi_dsi_msleep(dsi_ctx, 105);
 	mipi_dsi_dcs_set_display_on_multi(dsi_ctx);
 	mipi_dsi_msleep(dsi_ctx, 40);
+	novatek_send_pps(dsi_ctx, dsc);
 
 	return dsi_ctx->accum_err;
 }

-- 
2.56.1

