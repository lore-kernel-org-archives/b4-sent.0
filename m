From: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
Date: Tue, 08 Dec 2026 11:55:33 +0800
Subject: [PATCH v2 2/3] drm/rockchip: vop: Add support for RK3308
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-b4-rk3308-vop-v2-2-7697e1ae05c0@sakurapi.org>
References: <20261208-b4-rk3308-vop-v2-0-7697e1ae05c0@sakurapi.org>
In-Reply-To: <20261208-b4-rk3308-vop-v2-0-7697e1ae05c0@sakurapi.org>
To: Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: dri-devel@lists.freedesktop.org, linux-rockchip@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Chiyuki Akatsuki <thesnowfield@sakurapi.org>, 
 Yuanpai Zhang <ssp97@sakurapi.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796702133; l=2717;
 i=thesnowfield@sakurapi.org; s=20261208; h=from:subject:message-id;
 bh=nk/YJgDGlZkriVUXU7jSX0QmOgCrI9XWNULxHsNqAns=;
 b=zdlRtPqYAZ4c60D/sVy7Mrmls94Cv0ebjqDtBYADj51Im9KE2OLdavWKCbIlqXIiju+WJOfKi
 g2W6pxf08C9CM3H1o7jmcoPVHHKjp1Fv8oi3kLnbDm79PYc615lI4V4
X-Developer-Key: i=thesnowfield@sakurapi.org; a=ed25519;
 pk=Dqfco+7n8ei1aHjpgdKFE7199peEjAWgpdn1VbeKKCI=
X-Endpoint-Received: by B4 Relay for thesnowfield@sakurapi.org/20261208 with auth_id=1787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add VOP support for the Rockchip RK3308 SoC:
- Internal RGB LCDC output interface.
- WIN0 (primary, with scaling) and WIN1 (cursor) planes.
- Max output resolution of 1920x1080.

Co-developed-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
---
 drivers/gpu/drm/rockchip/rockchip_vop_reg.c | 40 +++++++++++++++++++++++++++++
 1 file changed, 40 insertions(+)

diff --git a/drivers/gpu/drm/rockchip/rockchip_vop_reg.c b/drivers/gpu/drm/rockchip/rockchip_vop_reg.c
index 72301e0a3..38fb863be 100644
--- a/drivers/gpu/drm/rockchip/rockchip_vop_reg.c
+++ b/drivers/gpu/drm/rockchip/rockchip_vop_reg.c
@@ -1234,6 +1234,44 @@ static const struct vop_data rk3506_vop = {
 	.max_output = { 1280, 1280 },
 };
 
+static const struct vop_output rk3308_output = {
+	.rgb_en = VOP_REG(PX30_DSP_CTRL0, 0x1, 0),
+	.rgb_dclk_pol = VOP_REG(PX30_DSP_CTRL0, 0x1, 1),
+	.rgb_pin_pol = VOP_REG(PX30_DSP_CTRL0, 0x7, 2),
+};
+
+static const struct vop_common rk3308_common = {
+	.standby = VOP_REG_SYNC(PX30_SYS_CTRL2, 0x1, 1),
+	.cfg_done = VOP_REG_SYNC(PX30_REG_CFG_DONE, 0x1, 0),
+	.dsp_blank = VOP_REG(PX30_DSP_CTRL2, 0x1, 14),
+	.dither_down_en = VOP_REG(PX30_DSP_CTRL2, 0x1, 8),
+	.dither_down_sel = VOP_REG(PX30_DSP_CTRL2, 0x1, 7),
+	.dither_down_mode = VOP_REG(PX30_DSP_CTRL2, 0x1, 6),
+	.dither_up = VOP_REG(PX30_DSP_CTRL2, 0x1, 2),
+	.dsp_lut_en = VOP_REG(PX30_DSP_CTRL2, 0x1, 5),
+	.gate_en = VOP_REG(PX30_SYS_CTRL2, 0x1, 0),
+	.out_mode = VOP_REG(PX30_DSP_CTRL2, 0xf, 16),
+};
+
+static const struct vop_win_data rk3308_vop_win_data[] = {
+	{ .base = 0x00, .phy = &px30_win0_data,
+	  .type = DRM_PLANE_TYPE_PRIMARY },
+	{ .base = 0x00, .phy = &px30_win1_data,
+	  .type = DRM_PLANE_TYPE_CURSOR },
+};
+
+static const struct vop_data rk3308_vop = {
+	.version = VOP_VERSION(2, 7),
+	.feature = VOP_FEATURE_INTERNAL_RGB,
+	.intr = &px30_intr,
+	.common = &rk3308_common,
+	.modeset = &px30_modeset,
+	.output = &rk3308_output,
+	.win = rk3308_vop_win_data,
+	.win_size = ARRAY_SIZE(rk3308_vop_win_data),
+	.max_output = { 1920, 1080 },
+};
+
 static const struct vop_common rv1126_common = {
 	.standby = VOP_REG_SYNC(PX30_SYS_CTRL2, 0x1, 1),
 	.out_mode = VOP_REG(PX30_DSP_CTRL2, 0xf, 16),
@@ -1302,6 +1340,8 @@ static const struct of_device_id vop_driver_dt_match[] = {
 	  .data = &rk3188_vop },
 	{ .compatible = "rockchip,rk3288-vop",
 	  .data = &rk3288_vop },
+	{ .compatible = "rockchip,rk3308-vop",
+	  .data = &rk3308_vop },
 	{ .compatible = "rockchip,rk3368-vop",
 	  .data = &rk3368_vop },
 	{ .compatible = "rockchip,rk3366-vop",

-- 
2.20.1

