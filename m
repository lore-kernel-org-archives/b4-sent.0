From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:11 -0800
Subject: [PATCH 05/10] video: rockchip: dw_mipi_dsi: Implement
 get_display_timing video_bridge op
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-5-5752d3cc0ed1@gmail.com>
References: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
In-Reply-To: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Lukasz Majewski <lukma@nabladev.com>, Quentin Schulz <u-boot@0leil.net>, 
 Tom Rini <trini@konsulko.com>, Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Johan Jonker <jbx6244@gmail.com>, 
 Alper Nebi Yasak <alpernebiyasak@gmail.com>, 
 =?utf-8?q?J=C3=A9r=C3=A9mie_Dautheribes_=28Schneider_Electric=29?= <jeremie.dautheribes@bootlin.com>, 
 Marek Vasut <marex@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Peter Robinson <pbrobinson@gmail.com>, Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=1615;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=hXMTMCIaIiYVuc78WTWNH8acdNxKz2hceMUzkcEr1U8=;
 b=A2rY7N2Lr62xhBd3K7OSPUGBZnY8iBMwqfsxXu5yGYMTW4J+lB6paOw625kutmL/oY3DCvT9j
 tTfntdRiv52CYehzSZ27WR+r0yTWreoAkdgi/494E/M+MiHXKjEEk4T
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Return the timings of the attached panel, so that a display controller
such as rk_vop can read them through the video bridge interface. Like
set_backlight, it relies on attach() having found the panel.

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 drivers/video/rockchip/dw_mipi_dsi_rockchip.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/drivers/video/rockchip/dw_mipi_dsi_rockchip.c b/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
index b1fbfb1d689..32fc5617b0b 100644
--- a/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
+++ b/drivers/video/rockchip/dw_mipi_dsi_rockchip.c
@@ -779,6 +779,20 @@ static int dw_mipi_dsi_rockchip_set_bl(struct udevice *dev, int percent)
 	return 0;
 }
 
+static int dw_mipi_dsi_rockchip_get_display_timing(struct udevice *dev,
+						   struct display_timing *timing)
+{
+	struct dw_rockchip_dsi_priv *priv = dev_get_priv(dev);
+	int ret;
+
+	ret = panel_get_display_timing(priv->panel, timing);
+	if (ret)
+		ret = ofnode_decode_display_timing(dev_ofnode(priv->panel),
+						   0, timing);
+
+	return ret;
+}
+
 static void dw_mipi_dsi_rockchip_config(struct dw_rockchip_dsi_priv *dsi)
 {
 	if (dsi->cdata->lanecfg1_grf_reg)
@@ -909,6 +923,7 @@ static int dw_mipi_dsi_rockchip_probe(struct udevice *dev)
 struct video_bridge_ops dw_mipi_dsi_rockchip_ops = {
 	.attach = dw_mipi_dsi_rockchip_attach,
 	.set_backlight = dw_mipi_dsi_rockchip_set_bl,
+	.get_display_timing = dw_mipi_dsi_rockchip_get_display_timing,
 };
 
 static const struct rockchip_dw_dsi_chip_data rk3399_chip_data[] = {

-- 
2.56.1

