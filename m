From: akaFelixAB <akafelixab@gmail.com>
Date: Wed, 02 Dec 2026 18:53:10 +0000
Subject: [PATCH] drm/panel: raydium-rm67191: Use
 mipi_dsi_generic_write_multi()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-rm67191-generic-write-multi-v1-1-d944a97375ed@gmail.com>
X-B4-Tracking: v=1; b=H4sIABVpEGsC/x2MQQqDMBAAvxL23AUjNDX9ivSgcY0LJpWNbQXJ3
 116GZjDzAmFhKnA05wg9OXC76xibwbCMuRIyJM6tE3rrAIluYf1FiNlLQP+hHfC9Fl3xnAfyY2
 +89Mwgx42oZmP/71/1XoBt3VuMm0AAAA=
X-Change-ID: 20261202-rm67191-generic-write-multi-c5be6b989daf
To: Robert Chiras <robert.chiras@nxp.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, akaFelixAB <akafelixab@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796237600; l=1634;
 i=akafelixab@gmail.com; h=from:subject:message-id;
 bh=lFgomdqQWx+BMwEK9PtIPBE2GGNe/Z7sRJaizVNMOCQ=;
 b=nthh6Tog3Eaip0dFV7fxbB7P4m5OZO+1NGYfbyTsoVrwge5I0G/mf2/Me4qLfwsTqUJkyS0Wy
 AkK3t6+AjQsBc7srRnH3Q7KJiAHMPOqjqp7QyoMMURDUdryHAL4YF3j
X-Developer-Key: i=akafelixab@gmail.com; a=ed25519;
 pk=6MoLrBqDKJkot4/sEt5Pr+LeVaA+/rrfU9vhtrwkj1A=
X-Endpoint-Received: by B4 Relay for akafelixab@gmail.com/default with auth_id=1725
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace the deprecated mipi_dsi_generic_write() in the manufacturer
command list. Stop on the first failed write and return its error
as before.

Signed-off-by: akaFelixAB <akafelixab@gmail.com>
---
Build-tested on x86_64 (panel-raydium-rm67191.o only).
No hardware testing performed.
---
 drivers/gpu/drm/panel/panel-raydium-rm67191.c | 10 +++++-----
 1 file changed, 5 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/panel/panel-raydium-rm67191.c b/drivers/gpu/drm/panel/panel-raydium-rm67191.c
index 8564cb3984bbcb1a97b95d47d400bd05ef35537a..453308cc2cfc1fdc57853cf44d7ddad213c2d8d7 100644
--- a/drivers/gpu/drm/panel/panel-raydium-rm67191.c
+++ b/drivers/gpu/drm/panel/panel-raydium-rm67191.c
@@ -232,18 +232,18 @@ static int rad_panel_push_cmd_list(struct mipi_dsi_device *dsi)
 {
 	size_t i;
 	size_t count = ARRAY_SIZE(manufacturer_cmd_set);
-	int ret = 0;
+	struct mipi_dsi_multi_context dsi_ctx = { .dsi = dsi };
 
 	for (i = 0; i < count; i++) {
 		const struct cmd_set_entry *entry = &manufacturer_cmd_set[i];
 		u8 buffer[2] = { entry->cmd, entry->param };
 
-		ret = mipi_dsi_generic_write(dsi, &buffer, sizeof(buffer));
-		if (ret < 0)
-			return ret;
+		mipi_dsi_generic_write_multi(&dsi_ctx, &buffer, sizeof(buffer));
+		if (dsi_ctx.accum_err)
+			break;
 	}
 
-	return ret;
+	return dsi_ctx.accum_err;
 };
 
 static int color_format_from_dsi_format(enum mipi_dsi_pixel_format format)

---
base-commit: d138596e9f822033490b2e577ec2ea64f2aa246c
change-id: 20261202-rm67191-generic-write-multi-c5be6b989daf

Best regards,
-- 
akaFelixAB <akafelixab@gmail.com>

