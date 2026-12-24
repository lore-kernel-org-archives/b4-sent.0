From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 01:36:18 -0600
Subject: [PATCH v2 2/2] drm/panel: chipwealth-ch13726a: Switch to command
 mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-ch13726a-drop-120-v2-2-1dc3e4863b8f@gmail.com>
References: <20261224-ch13726a-drop-120-v2-0-1dc3e4863b8f@gmail.com>
In-Reply-To: <20261224-ch13726a-drop-120-v2-0-1dc3e4863b8f@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Teguh Sobirin <teguh@sobir.in>
Cc: dri-devel@lists.freedesktop.org, Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798097784; l=1470;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=W5EG7jdabTtMnvPKw/UNYjO7g6RSq/GoLbnoEmBZYPo=;
 b=vzlFA2Zx7c3lI0skldkNqcoqo+U2PiVtEUrNGbCXP0Hd248fb+tL2axZYMqi2KmOKJALmnuAd
 w9iaBSxesrHD8tGwaGg8H5BwzEXsTjEq/98KWDUDt3O3hmmRWehK5EL
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Video mode was used to support the 120 hz mode. Since that doesn't work
properly and has been dropped, switch to command mode which works as
expected on the 60 hz mode. Also enable gram and set tear on in the init
sequence, which is necessary for cmd mode.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c b/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c
index 3d13f257c4456..24c67aaa9471b 100644
--- a/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c
+++ b/drivers/gpu/drm/panel/panel-chipwealth-ch13726a.c
@@ -65,7 +65,9 @@ static int ch13726a_on(struct ch13726a_panel *ctx)
 	ctx->dsi->mode_flags |= MIPI_DSI_MODE_LPM;
 
 	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xf0, 0x50);
-	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb9, 0x00);
+	mipi_dsi_generic_write_seq_multi(&dsi_ctx, 0xb9, 0x11);
+
+	mipi_dsi_dcs_set_tear_on_multi(&dsi_ctx, MIPI_DSI_DCS_TEAR_MODE_VBLANK);
 
 	mipi_dsi_dcs_exit_sleep_mode_multi(&dsi_ctx);
 
@@ -268,8 +270,7 @@ static int ch13726a_probe(struct mipi_dsi_device *dsi)
 
 	dsi->lanes = 4;
 	dsi->format = MIPI_DSI_FMT_RGB888;
-	dsi->mode_flags = MIPI_DSI_MODE_VIDEO |
-			  MIPI_DSI_CLOCK_NON_CONTINUOUS;
+	dsi->mode_flags = MIPI_DSI_CLOCK_NON_CONTINUOUS;
 
 	ctx->panel.prepare_prev_first = true;
 

-- 
2.56.1

