From: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
Date: Sun, 06 Dec 2026 19:17:11 +0800
Subject: [PATCH 2/3] drm/rockchip: vop: Add support for RK3308
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-b4-rk3308-vop-v1-2-f686c327e0e7@sakurapi.org>
References: <20261206-b4-rk3308-vop-v1-0-f686c327e0e7@sakurapi.org>
In-Reply-To: <20261206-b4-rk3308-vop-v1-0-f686c327e0e7@sakurapi.org>
To: Sandy Huang <hjc@rock-chips.com>, Heiko Stuebner <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>
Cc: Yuanpai Zhang <ssp97@sakurapi.org>, dri-devel@lists.freedesktop.org, 
 devicetree@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Chiyuki Akatsuki <thesnowfield@sakurapi.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2715;
 i=thesnowfield@sakurapi.org; h=from:subject:message-id;
 bh=7WocWWs+QDsgufxjT/TN6+zRLkZlhHCpKH0+zN8NLL8=;
 b=owEBbQKS/ZANAwAKAf0QWRfOSKdCAcsmYgBrFUQ45bEirSuW7UbtU22pdYt9RZCTFYLJUxJ37
 bfpC6eXkAeJAjMEAAEKAB0WIQTMQFercuRbcSOsU3v9EFkXzkinQgUCaxVEOAAKCRD9EFkXzkin
 QlYCEAC3Gc8oe1sZki/IjYUfJHEAIUDOImC4O4M4imHxdziUkGgchUkTyqYPucb3BHNKI7epMVc
 LTJaQWJaqeLMT7B2oiB40mHS+vPAOcI8TucplguiKxPz+oLd2XN30/DuFZAj3wPdvXqWysgKohv
 XdWzlkQGewsmNQMBLAZc8zj2IOxER+jY87JC5+j9tbi1yow6LjFb638HHwglWVvxeHH38mUKIZY
 7wj5r+TVQgXRHfVXuZIE0JBsAhMXMqZx/2rQreJRCPHJFVojvog3hx9dLIXRYocmSOPcbMDQyc2
 2O82D51+U37WI1CED1x/4yCHtGBbGZAd4SXLp89YuJeZoFx4WyttaBD1J1+25GBhi/qJSXk7VA3
 hztCd3tJTzI6d+UHpiH174SF9erSiVe98p3fvBYeHJlSIt3iZmOVL9X8bwimNUo5Z7dzbzpYV0F
 F/IOj3eOiVewAlFGHAnQmkWBQD1XIiymKd55PesnZ9IT/7L6EdQre1jGFZ0NCuZz3TH5+tm/DwP
 IOVOkbsbwjrzAN9q4obXCKNM3wYcuYIZnvrv3qKGjVUeCq9u9x9RjbY4jj1BcKJ+uGTGMT2L631
 dlP6IHg6NKlgmNLm/797GJH/vNStcC3Hi1n1AR1Jgo2CkaDQki+PcJr+pXxo7oVr/oWHTe9wjmW
 cgff8Gp/YmfN/Gw==
X-Developer-Key: i=thesnowfield@sakurapi.org; a=openpgp;
 fpr=CC4057AB72E45B7123AC537BFD105917CE48A742
X-Endpoint-Received: by B4 Relay for thesnowfield@sakurapi.org/default with auth_id=1762
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add VOP support for the Rockchip RK3308 SoC:
- Internal RGB LCDC output interface.
- WIN0 (primary, with scaling) and WIN1 (cursor) planes.
- Max output resolution of 1280x800.

Co-developed-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
---
 drivers/gpu/drm/rockchip/rockchip_vop_reg.c | 40 +++++++++++++++++++++++++++++
 1 file changed, 40 insertions(+)

diff --git a/drivers/gpu/drm/rockchip/rockchip_vop_reg.c b/drivers/gpu/drm/rockchip/rockchip_vop_reg.c
index 72301e0a3..ebafdae4d 100644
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
+	.max_output = { 1280, 800 },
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
2.47.3

