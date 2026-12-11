From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Fri, 11 Dec 2026 16:23:51 +0300
Subject: [PATCH RFC v2 1/5] drm/mipi-dbi: Stop pixel writes when window
 setup fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-almondplus-drm-gpio-rfc-v2-1-b018f31ac0bf@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796995430; l=3329;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=WpLZvhYdyjFAuLVSC+S/MPDOn8vJEdxLr2nhApnIRHA=;
 b=UO/5bXJAOVa8Dxqhugw5CuX9vqOxbQPYelaJMV/CR/Qwr1qD5OnR9faoZiQYeJtk/c+TbOU0l
 Vomh5ck8BG9DILf0HERx2H8r3gg/cRl6hFd/ceBN/uOikiQ711e9uVV
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A DCS column or page address failure leaves the display window
undefined. Stop the framebuffer update or blanking operation before
sending pixels if either address command fails. Log pixel transfer
failures during blanking as well.

Fixes: 02dd95fe3169 ("drm/tinydrm: Add MIPI DBI support")
Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/gpu/drm/drm_mipi_dbi.c | 38 +++++++++++++++++++++++++-------------
 1 file changed, 25 insertions(+), 13 deletions(-)

diff --git a/drivers/gpu/drm/drm_mipi_dbi.c b/drivers/gpu/drm/drm_mipi_dbi.c
index 25cf04d029f7..f6b081582b1e 100644
--- a/drivers/gpu/drm/drm_mipi_dbi.c
+++ b/drivers/gpu/drm/drm_mipi_dbi.c
@@ -253,21 +253,25 @@ int mipi_dbi_buf_copy(void *dst, struct iosys_map *src, struct drm_framebuffer *
 }
 EXPORT_SYMBOL(mipi_dbi_buf_copy);
 
-static void mipi_dbi_set_window_address(struct mipi_dbi_dev *dbidev,
-					unsigned int xs, unsigned int xe,
-					unsigned int ys, unsigned int ye)
+static int mipi_dbi_set_window_address(struct mipi_dbi_dev *dbidev,
+				       unsigned int xs, unsigned int xe,
+				       unsigned int ys, unsigned int ye)
 {
 	struct mipi_dbi *dbi = &dbidev->dbi;
+	int ret;
 
 	xs += dbidev->left_offset;
 	xe += dbidev->left_offset;
 	ys += dbidev->top_offset;
 	ye += dbidev->top_offset;
 
-	mipi_dbi_command(dbi, MIPI_DCS_SET_COLUMN_ADDRESS, (xs >> 8) & 0xff,
-			 xs & 0xff, (xe >> 8) & 0xff, xe & 0xff);
-	mipi_dbi_command(dbi, MIPI_DCS_SET_PAGE_ADDRESS, (ys >> 8) & 0xff,
-			 ys & 0xff, (ye >> 8) & 0xff, ye & 0xff);
+	ret = mipi_dbi_command(dbi, MIPI_DCS_SET_COLUMN_ADDRESS, (xs >> 8) & 0xff,
+			       xs & 0xff, (xe >> 8) & 0xff, xe & 0xff);
+	if (ret)
+		return ret;
+
+	return mipi_dbi_command(dbi, MIPI_DCS_SET_PAGE_ADDRESS, (ys >> 8) & 0xff,
+				ys & 0xff, (ye >> 8) & 0xff, ye & 0xff);
 }
 
 static void mipi_dbi_fb_dirty(struct iosys_map *src, struct drm_framebuffer *fb,
@@ -298,8 +302,10 @@ static void mipi_dbi_fb_dirty(struct iosys_map *src, struct drm_framebuffer *fb,
 		tr = src->vaddr; /* TODO: Use mapping abstraction properly */
 	}
 
-	mipi_dbi_set_window_address(dbidev, rect->x1, rect->x2 - 1, rect->y1,
-				    rect->y2 - 1);
+	ret = mipi_dbi_set_window_address(dbidev, rect->x1, rect->x2 - 1,
+					  rect->y1, rect->y2 - 1);
+	if (ret)
+		goto err_msg;
 
 	if (fb->format->format == DRM_FORMAT_XRGB8888)
 		dst_format = drm_format_info(dbidev->pixel_format);
@@ -404,7 +410,7 @@ static void mipi_dbi_blank(struct mipi_dbi_dev *dbidev)
 	struct mipi_dbi *dbi = &dbidev->dbi;
 	const struct drm_format_info *dst_format;
 	size_t len;
-	int idx;
+	int idx, ret;
 
 	if (!drm_dev_enter(drm, &idx))
 		return;
@@ -414,9 +420,15 @@ static void mipi_dbi_blank(struct mipi_dbi_dev *dbidev)
 
 	memset(dbidev->tx_buf, 0, len);
 
-	mipi_dbi_set_window_address(dbidev, 0, width - 1, 0, height - 1);
-	mipi_dbi_command_buf(dbi, MIPI_DCS_WRITE_MEMORY_START,
-			     (u8 *)dbidev->tx_buf, len);
+	ret = mipi_dbi_set_window_address(dbidev, 0, width - 1, 0, height - 1);
+	if (ret)
+		goto out;
+
+	ret = mipi_dbi_command_buf(dbi, MIPI_DCS_WRITE_MEMORY_START,
+				   (u8 *)dbidev->tx_buf, len);
+	if (ret)
+		drm_err_ratelimited(drm, "Failed to blank display: %d\n", ret);
+out:
 
 	drm_dev_exit(idx);
 }

-- 
2.53.0

