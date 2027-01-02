From: Alex Novak <alx.linux.dev@gmail.com>
Date: Sat, 02 Jan 2027 01:33:39 +0100
Subject: [PATCH 2/2] drm/mediatek: rdma: configure direct-link ultra
 thresholds on MT8173
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mt8173-disp-qos-v1-2-7e7a764fc3d4@gmail.com>
References: <20270102-mt8173-disp-qos-v1-0-7e7a764fc3d4@gmail.com>
In-Reply-To: <20270102-mt8173-disp-qos-v1-0-7e7a764fc3d4@gmail.com>
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: dri-devel@lists.freedesktop.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, Alex Novak <alx.linux.dev@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798850017; l=5066;
 i=alx.linux.dev@gmail.com; s=20261226; h=from:subject:message-id;
 bh=f4EM09oaPoHXgga4H3mr7lsswnVddjkkh3HfmMvbCVQ=;
 b=9YuDwpLvwkhVMFrZKvqf4QkgBB1nVJ9+AoV4VyDQaeC98FKF91pNjUWZCQiffcQ9y/VeEdJ1F
 7q3nXO+wRfRDV/RpY+CSCqEZjc5iPz81uimAN/eXxuPKmHOwLtrE89i
X-Developer-Key: i=alx.linux.dev@gmail.com; a=ed25519;
 pk=G7jVgBc7XKQx+3Ek60SH4eVBlzoE+8TqkQ686Par6xk=
X-Endpoint-Received: by B4 Relay for alx.linux.dev@gmail.com/20261226 with auth_id=2002
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In direct-link mode, mtk_rdma_config() only sets the output-valid FIFO
threshold to 70% of the FIFO size and never programs
DISP_RDMA_MEM_GMC_SETTING_0, leaving the ultra and pre-ultra thresholds
at reset defaults. Under concurrent 1080p60 hardware video playback
(mtk-mdp and mtk-vcodec) on a 1536x2048@60 dual-DSI panel (Xiaomi Mi Pad
3 / MT8176), DISP_RDMA0 hits FIFO underflows (INT_STATUS bit 4 set,
FIFO_LOG = 0).

Add a .set_direct_link_ultra flag enabled for MT8173 and a helper
mtk_rdma_config_direct_link_ultra() to compute and program
DISP_RDMA_MEM_GMC_SETTING_0 using GENMASK()/FIELD_PREP() bitfield
definitions from the active mode consumption rate (worst-case 4 Bpp
XRGB8888, width * height * fps * 4 * 1.15 / 16 bytes per FIFO slot,
using 6/8/9 us windows for ultra-low, pre-ultra-low and pre-ultra-high).
Clamp all fields to stay within their 8-bit hardware ranges and below
fifo_size, and align the FIFO output-valid threshold to the programmed
GMC threshold (min(ultra_low + pre_ultra_low_ofs, fifo_slots - 1) * 16).

Signed-off-by: Alex Novak <alx.linux.dev@gmail.com>
---
 drivers/gpu/drm/mediatek/mtk_disp_rdma.c | 47 ++++++++++++++++++++++++++++++++
 1 file changed, 47 insertions(+)

diff --git a/drivers/gpu/drm/mediatek/mtk_disp_rdma.c b/drivers/gpu/drm/mediatek/mtk_disp_rdma.c
index 67bd9e1ca..3fe810768 100644
--- a/drivers/gpu/drm/mediatek/mtk_disp_rdma.c
+++ b/drivers/gpu/drm/mediatek/mtk_disp_rdma.c
@@ -5,8 +5,10 @@
 
 #include <drm/drm_fourcc.h>
 
+#include <linux/bitfield.h>
 #include <linux/clk.h>
 #include <linux/component.h>
+#include <linux/math64.h>
 #include <linux/module.h>
 #include <linux/of.h>
 #include <linux/platform_device.h>
@@ -45,6 +47,10 @@
 #define MEM_MODE_INPUT_SWAP				BIT(8)
 #define DISP_RDMA_MEM_SRC_PITCH			0x002c
 #define DISP_RDMA_MEM_GMC_SETTING_0		0x0030
+#define RDMA_PRE_ULTRA_THRESHOLD_HIGH_OFS		GENMASK(31, 24)
+#define RDMA_ULTRA_THRESHOLD_HIGH_OFS			GENMASK(23, 16)
+#define RDMA_PRE_ULTRA_THRESHOLD_LOW_OFS		GENMASK(15, 8)
+#define RDMA_ULTRA_THRESHOLD_LOW			GENMASK(7, 0)
 #define DISP_REG_RDMA_FIFO_CON			0x0040
 #define RDMA_FIFO_UNDERFLOW_EN				BIT(31)
 #define RDMA_FIFO_PSEUDO_SIZE(bytes)			(((bytes) / 16) << 16)
@@ -72,6 +78,7 @@ struct mtk_disp_rdma_data {
 	unsigned int fifo_size;
 	const u32 *formats;
 	size_t num_formats;
+	bool set_direct_link_ultra;
 };
 
 /*
@@ -181,6 +188,40 @@ void mtk_rdma_stop(struct device *dev)
 	rdma_update_bits(dev, DISP_REG_RDMA_GLOBAL_CON, RDMA_ENGINE_EN, 0);
 }
 
+static u32 mtk_rdma_config_direct_link_ultra(struct mtk_disp_rdma *rdma,
+					     struct cmdq_pkt *cmdq_pkt,
+					     unsigned int width,
+					     unsigned int height,
+					     unsigned int vrefresh,
+					     unsigned int fifo_size)
+{
+	/* Worst-case XRGB8888 (4 Bpp) in direct-link mode. */
+	unsigned int fps = vrefresh ? vrefresh : 60;
+	u32 fifo_slots = fifo_size / 16;
+	u64 consume = div_u64((u64)width * height * fps * 4 * 115, 16 * 100);
+	u32 ultra_low = div_u64(consume * 6, 1000000);
+	u32 pre_ultra_low = div_u64(consume * 8, 1000000);
+	u32 pre_ultra_high = div_u64(consume * 9, 1000000);
+	u32 pre_ultra_low_ofs, pre_ultra_high_ofs, gmc;
+
+	ultra_low = clamp_t(u32, ultra_low, 1, 0xff);
+	pre_ultra_low = min_t(u32, pre_ultra_low, fifo_slots - 1);
+	pre_ultra_high = min_t(u32, pre_ultra_high, fifo_slots - 1);
+	pre_ultra_low_ofs = pre_ultra_low > ultra_low ?
+			    min_t(u32, pre_ultra_low - ultra_low, 0xff) : 1;
+	pre_ultra_high_ofs = pre_ultra_high > pre_ultra_low ?
+			     min_t(u32, pre_ultra_high - pre_ultra_low, 0xff) : 1;
+
+	gmc = FIELD_PREP(RDMA_ULTRA_THRESHOLD_LOW, ultra_low) |
+	      FIELD_PREP(RDMA_PRE_ULTRA_THRESHOLD_LOW_OFS, pre_ultra_low_ofs) |
+	      FIELD_PREP(RDMA_ULTRA_THRESHOLD_HIGH_OFS, 1) |
+	      FIELD_PREP(RDMA_PRE_ULTRA_THRESHOLD_HIGH_OFS, pre_ultra_high_ofs);
+	mtk_ddp_write(cmdq_pkt, gmc, &rdma->cmdq_reg, rdma->regs,
+		      DISP_RDMA_MEM_GMC_SETTING_0);
+
+	return min_t(u32, ultra_low + pre_ultra_low_ofs, fifo_slots - 1) * 16;
+}
+
 void mtk_rdma_config(struct device *dev, unsigned int width,
 		     unsigned int height, unsigned int vrefresh,
 		     unsigned int bpc, struct cmdq_pkt *cmdq_pkt)
@@ -207,6 +248,11 @@ void mtk_rdma_config(struct device *dev, unsigned int width,
 	 * threhold will not overflow
 	 */
 	threshold = rdma_fifo_size * 7 / 10;
+	if (rdma->data->set_direct_link_ultra)
+		threshold = mtk_rdma_config_direct_link_ultra(rdma, cmdq_pkt,
+							      width, height,
+							      vrefresh,
+							      rdma_fifo_size);
 	reg = RDMA_FIFO_UNDERFLOW_EN |
 	      RDMA_FIFO_PSEUDO_SIZE(rdma_fifo_size) |
 	      RDMA_OUTPUT_VALID_FIFO_THRESHOLD(threshold);
@@ -386,6 +432,7 @@ static const struct mtk_disp_rdma_data mt8173_rdma_driver_data = {
 	.fifo_size = SZ_8K,
 	.formats = mt8173_formats,
 	.num_formats = ARRAY_SIZE(mt8173_formats),
+	.set_direct_link_ultra = true,
 };
 
 static const struct mtk_disp_rdma_data mt8183_rdma_driver_data = {

-- 
2.98.0

