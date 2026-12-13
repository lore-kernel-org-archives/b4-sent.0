From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:05:12 +0530
Subject: [PATCH 7/7] media: mediatek: vcodec: Add the MT6983 VCP encoder
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-vcp-v1-7-29d691be3039@yahoo.com>
References: <20261213-aries-vcp-v1-0-29d691be3039@yahoo.com>
In-Reply-To: <20261213-aries-vcp-v1-0-29d691be3039@yahoo.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Sumit Semwal <sumits@kernel.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, Tiffany Lin <tiffany.lin@mediatek.com>, 
 Andrew-CT Chen <andrew-ct.chen@mediatek.com>, 
 Yunfei Dong <yunfei.dong@mediatek.com>
Cc: linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, dri-devel@lists.freedesktop.org, 
 linaro-mm-sig@lists.linaro.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150905; l=17879;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=jvJvjmA/caPI7pwIIAMKtLBD6NxZlJgzB1ioxNOmbFA=;
 b=JszygGcQNgLvum7EiR6ADGAknSdmdklDsYbJLqDMCjwZGSAsv6KmeJJs/koWFVd9LSmbRAVlr
 pTL6WXSXKiWB/lifkDK+2NW6cXLzFOFseRCzS0Gj9Nz9PStBRW8MImS
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the MT6983 (Dimensity 9000), the video encoder is programmed by the
VCP firmware. Add an encoder backend for it, registered by the VCP
driver, which also provides the device for DMA. The CPU copies the
H.264 parameter sets into the capture buffer, so userptr buffers aren't
supported there.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 MAINTAINERS                                        |   1 +
 .../mediatek/vcodec/common/mtk_vcodec_util.h       |   3 +
 .../platform/mediatek/vcodec/encoder/Makefile      |   1 +
 .../mediatek/vcodec/encoder/mtk_vcodec_enc.c       |  13 +-
 .../mediatek/vcodec/encoder/mtk_vcodec_enc_drv.c   |  61 ++++++-
 .../mediatek/vcodec/encoder/mtk_vcodec_enc_drv.h   |   3 +
 .../platform/mediatek/vcodec/encoder/venc_drv_if.c |  10 +-
 .../platform/mediatek/vcodec/encoder/venc_drv_if.h |   1 +
 .../platform/mediatek/vcodec/encoder/venc_vcp_if.c | 176 +++++++++++++++++++++
 9 files changed, 259 insertions(+), 10 deletions(-)

diff --git a/MAINTAINERS b/MAINTAINERS
index 9b62ae36eaa9..3cb6dbe7eccf 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -17409,6 +17409,7 @@ S:	Maintained
 F:	Documentation/devicetree/bindings/media/mediatek,mt6983-vdec.yaml
 F:	Documentation/devicetree/bindings/media/mediatek,mt6983-venc.yaml
 F:	drivers/media/platform/mediatek/mtk-vcp-vdec*
+F:	drivers/media/platform/mediatek/vcodec/encoder/venc_vcp_if.c
 
 MEDIATEK MT76 WIRELESS LAN DRIVER
 M:	Felix Fietkau <nbd@nbd.name>
diff --git a/drivers/media/platform/mediatek/vcodec/common/mtk_vcodec_util.h b/drivers/media/platform/mediatek/vcodec/common/mtk_vcodec_util.h
index 85f615cdd4d3..f1f97b210855 100644
--- a/drivers/media/platform/mediatek/vcodec/common/mtk_vcodec_util.h
+++ b/drivers/media/platform/mediatek/vcodec/common/mtk_vcodec_util.h
@@ -14,10 +14,13 @@
 #define MTK_DBG_VCODEC_STR "[MTK_VCODEC]"
 #define MTK_DBG_V4L2_STR "[MTK_V4L2]"
 
+struct dma_buf;
+
 struct mtk_vcodec_mem {
 	size_t size;
 	void *va;
 	dma_addr_t dma_addr;
+	struct dma_buf *dmabuf;
 };
 
 struct mtk_vcodec_fb {
diff --git a/drivers/media/platform/mediatek/vcodec/encoder/Makefile b/drivers/media/platform/mediatek/vcodec/encoder/Makefile
index e621b5b7e5e6..a389dd9a923b 100644
--- a/drivers/media/platform/mediatek/vcodec/encoder/Makefile
+++ b/drivers/media/platform/mediatek/vcodec/encoder/Makefile
@@ -9,3 +9,4 @@ mtk-vcodec-enc-y := venc/venc_vp8_if.o \
 		mtk_vcodec_enc_pm.o \
 		venc_drv_if.o \
 		venc_vpu_if.o \
+		venc_vcp_if.o
diff --git a/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc.c b/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc.c
index 0d4e94463685..f20830800abc 100644
--- a/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc.c
+++ b/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc.c
@@ -225,7 +225,10 @@ static int vidioc_venc_querycap(struct file *file, void *priv,
 	int platform_name = mtk_vcodec_enc_get_chip_name(ctx);
 
 	strscpy(cap->driver, dev->driver->name, sizeof(cap->driver));
-	snprintf(cap->card, sizeof(cap->card), "MT%d video encoder", platform_name);
+	if (ctx->dev->venc_pdata->uses_vcp)
+		strscpy(cap->card, "MediaTek VCP encoder", sizeof(cap->card));
+	else
+		snprintf(cap->card, sizeof(cap->card), "MT%d video encoder", platform_name);
 
 	return 0;
 }
@@ -1015,6 +1018,7 @@ static int mtk_venc_encode_header(void *priv)
 	bs_buf.va = vb2_plane_vaddr(&dst_buf->vb2_buf, 0);
 	bs_buf.dma_addr = vb2_dma_contig_plane_dma_addr(&dst_buf->vb2_buf, 0);
 	bs_buf.size = (size_t)dst_buf->vb2_buf.planes[0].length;
+	bs_buf.dmabuf = dst_buf->vb2_buf.planes[0].dbuf;
 
 	mtk_v4l2_venc_dbg(1, ctx,
 			  "[%d] buf id=%d va=0x%p dma_addr=0x%llx size=%zu",
@@ -1161,6 +1165,7 @@ static void mtk_venc_worker(struct work_struct *work)
 	bs_buf.va = vb2_plane_vaddr(&dst_buf->vb2_buf, 0);
 	bs_buf.dma_addr = vb2_dma_contig_plane_dma_addr(&dst_buf->vb2_buf, 0);
 	bs_buf.size = (size_t)dst_buf->vb2_buf.planes[0].length;
+	bs_buf.dmabuf = dst_buf->vb2_buf.planes[0].dbuf;
 
 	mtk_v4l2_venc_dbg(2, ctx,
 			  "Framebuf PA=%llx Size=0x%zx;PA=0x%llx Size=0x%zx;PA=0x%llx Size=%zu",
@@ -1380,7 +1385,7 @@ int mtk_vcodec_enc_queue_init(void *priv, struct vb2_queue *src_vq,
 	src_vq->mem_ops		= &vb2_dma_contig_memops;
 	src_vq->timestamp_flags = V4L2_BUF_FLAG_TIMESTAMP_COPY;
 	src_vq->lock		= &ctx->q_mutex;
-	src_vq->dev		= &ctx->dev->plat_dev->dev;
+	src_vq->dev		= ctx->dev->dma_dev;
 
 	ret = vb2_queue_init(src_vq);
 	if (ret)
@@ -1388,13 +1393,15 @@ int mtk_vcodec_enc_queue_init(void *priv, struct vb2_queue *src_vq,
 
 	dst_vq->type		= V4L2_BUF_TYPE_VIDEO_CAPTURE_MPLANE;
 	dst_vq->io_modes	= VB2_DMABUF | VB2_MMAP | VB2_USERPTR;
+	if (ctx->dev->venc_pdata->uses_vcp)
+		dst_vq->io_modes &= ~VB2_USERPTR; /* The CPU copies the SPS/PPS. */
 	dst_vq->drv_priv	= ctx;
 	dst_vq->buf_struct_size = sizeof(struct v4l2_m2m_buffer);
 	dst_vq->ops		= &mtk_venc_vb2_ops;
 	dst_vq->mem_ops		= &vb2_dma_contig_memops;
 	dst_vq->timestamp_flags = V4L2_BUF_FLAG_TIMESTAMP_COPY;
 	dst_vq->lock		= &ctx->q_mutex;
-	dst_vq->dev		= &ctx->dev->plat_dev->dev;
+	dst_vq->dev		= ctx->dev->dma_dev;
 
 	return vb2_queue_init(dst_vq);
 }
diff --git a/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.c b/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.c
index 1ddc610e841f..88cf292af73b 100644
--- a/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.c
+++ b/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.c
@@ -12,6 +12,7 @@
 #include <linux/of.h>
 #include <linux/platform_device.h>
 #include <linux/pm_runtime.h>
+#include <linux/soc/mediatek/mtk-vcp.h>
 #include <media/v4l2-event.h>
 #include <media/v4l2-mem2mem.h>
 #include <media/videobuf2-dma-contig.h>
@@ -154,7 +155,7 @@ static int fops_vcodec_open(struct file *file)
 	ctx->empty_flush_buf.vb.vb2_buf.vb2_queue = src_vq;
 	mtk_vcodec_enc_set_default_params(ctx);
 
-	if (v4l2_fh_is_singular(&ctx->fh)) {
+	if (dev->fw_handler && v4l2_fh_is_singular(&ctx->fh)) {
 		/*
 		 * load fireware to checks if it was loaded already and
 		 * does nothing in that case
@@ -241,6 +242,11 @@ static const struct v4l2_file_operations mtk_vcodec_fops = {
 	.mmap		= v4l2_m2m_fop_mmap,
 };
 
+static void mtk_vcodec_put_dma_dev(void *data)
+{
+	put_device(data);
+}
+
 static int mtk_vcodec_probe(struct platform_device *pdev)
 {
 	struct mtk_vcodec_enc_dev *dev;
@@ -255,7 +261,24 @@ static int mtk_vcodec_probe(struct platform_device *pdev)
 
 	INIT_LIST_HEAD(&dev->ctx_list);
 	dev->plat_dev = pdev;
+	dev->dma_dev = &pdev->dev;
 	spin_lock_init(&dev->dev_ctx_lock);
+	dev->venc_pdata = of_device_get_match_data(&pdev->dev);
+	if (pdev->id_entry)
+		dev->venc_pdata = (const void *)pdev->id_entry->driver_data;
+	if (!dev->venc_pdata)
+		return -EINVAL;
+
+	if (IS_REACHABLE(CONFIG_MTK_VCP) && dev->venc_pdata->uses_vcp) {
+		dev->dma_dev = mtk_vcp_venc_get_dma_dev(pdev->dev.parent);
+		if (IS_ERR(dev->dma_dev))
+			return dev_err_probe(&pdev->dev, PTR_ERR(dev->dma_dev),
+					     "getting the VCP encoder DMA device\n");
+		ret = devm_add_action_or_reset(&pdev->dev, mtk_vcodec_put_dma_dev, dev->dma_dev);
+		if (ret)
+			return ret;
+		goto register_v4l2;
+	}
 
 	if (!of_property_read_u32(pdev->dev.of_node, "mediatek,vpu",
 				  &rproc_phandle)) {
@@ -273,7 +296,6 @@ static int mtk_vcodec_probe(struct platform_device *pdev)
 	if (IS_ERR(dev->fw_handler))
 		return PTR_ERR(dev->fw_handler);
 
-	dev->venc_pdata = of_device_get_match_data(&pdev->dev);
 	ret = mtk_vcodec_init_enc_clk(dev);
 	if (ret < 0) {
 		dev_err(&pdev->dev, "[MTK VCODEC] Failed to get mtk vcodec clock source!");
@@ -307,6 +329,7 @@ static int mtk_vcodec_probe(struct platform_device *pdev)
 		goto err_res;
 	}
 
+register_v4l2:
 	mutex_init(&dev->enc_mutex);
 	mutex_init(&dev->dev_mutex);
 	spin_lock_init(&dev->irqlock);
@@ -380,9 +403,11 @@ static int mtk_vcodec_probe(struct platform_device *pdev)
 err_enc_alloc:
 	v4l2_device_unregister(&dev->v4l2_dev);
 err_res:
-	pm_runtime_disable(dev->pm.dev);
+	if (dev->pm.dev)
+		pm_runtime_disable(dev->pm.dev);
 err_enc_pm:
-	mtk_vcodec_fw_release(dev->fw_handler);
+	if (dev->fw_handler)
+		mtk_vcodec_fw_release(dev->fw_handler);
 	return ret;
 }
 
@@ -464,6 +489,25 @@ static const struct of_device_id mtk_vcodec_enc_match[] = {
 };
 MODULE_DEVICE_TABLE(of, mtk_vcodec_enc_match);
 
+#if IS_REACHABLE(CONFIG_MTK_VCP)
+static const struct mtk_vcodec_enc_pdata mt6983_vcp_pdata = {
+	.capture_formats = mtk_video_formats_capture_h264,
+	.num_capture_formats = ARRAY_SIZE(mtk_video_formats_capture_h264),
+	.output_formats = mtk_video_formats_output,
+	.num_output_formats = ARRAY_SIZE(mtk_video_formats_output),
+	.min_bitrate = 64,
+	.max_bitrate = 40000000,
+	.core_id = VENC_SYS,
+	.uses_vcp = true,
+};
+
+static const struct platform_device_id mtk_vcodec_enc_ids[] = {
+	{ MTK_VCP_VENC_DEVICE_NAME, (kernel_ulong_t)&mt6983_vcp_pdata },
+	{ }
+};
+MODULE_DEVICE_TABLE(platform, mtk_vcodec_enc_ids);
+#endif
+
 static void mtk_vcodec_enc_remove(struct platform_device *pdev)
 {
 	struct mtk_vcodec_enc_dev *dev = platform_get_drvdata(pdev);
@@ -477,13 +521,18 @@ static void mtk_vcodec_enc_remove(struct platform_device *pdev)
 
 	mtk_vcodec_dbgfs_deinit(&dev->dbgfs);
 	v4l2_device_unregister(&dev->v4l2_dev);
-	pm_runtime_disable(dev->pm.dev);
-	mtk_vcodec_fw_release(dev->fw_handler);
+	if (dev->pm.dev)
+		pm_runtime_disable(dev->pm.dev);
+	if (dev->fw_handler)
+		mtk_vcodec_fw_release(dev->fw_handler);
 }
 
 static struct platform_driver mtk_vcodec_enc_driver = {
 	.probe	= mtk_vcodec_probe,
 	.remove = mtk_vcodec_enc_remove,
+#if IS_REACHABLE(CONFIG_MTK_VCP)
+	.id_table = mtk_vcodec_enc_ids,
+#endif
 	.driver	= {
 		.name	= MTK_VCODEC_ENC_NAME,
 		.of_match_table = mtk_vcodec_enc_match,
diff --git a/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.h b/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.h
index 0cddfa13594f..f2d3e1b1aa50 100644
--- a/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.h
+++ b/drivers/media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc_drv.h
@@ -29,6 +29,7 @@
  * @num_output_formats: number of entries in output_formats
  * @core_id: stand for h264 or vp8 encode index
  * @uses_34bit: whether the encoder uses 34-bit iova
+ * @uses_vcp: whether the VCP backend manages the encoder hardware
  */
 struct mtk_vcodec_enc_pdata {
 	bool uses_ext;
@@ -40,6 +41,7 @@ struct mtk_vcodec_enc_pdata {
 	size_t num_output_formats;
 	u8 core_id;
 	bool uses_34bit;
+	bool uses_vcp;
 };
 
 /*
@@ -194,6 +196,7 @@ struct mtk_vcodec_enc_dev {
 
 	struct v4l2_m2m_dev *m2m_dev_enc;
 	struct platform_device *plat_dev;
+	struct device *dma_dev;
 	struct list_head ctx_list;
 	struct mtk_vcodec_enc_ctx *curr_ctx;
 
diff --git a/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.c b/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.c
index e83747b8d69a..c8a186bca7b0 100644
--- a/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.c
+++ b/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.c
@@ -25,7 +25,10 @@ int venc_if_init(struct mtk_vcodec_enc_ctx *ctx, unsigned int fourcc)
 		ctx->enc_if = &venc_vp8_if;
 		break;
 	case V4L2_PIX_FMT_H264:
-		ctx->enc_if = &venc_h264_if;
+		if (IS_REACHABLE(CONFIG_MTK_VCP) && ctx->dev->venc_pdata->uses_vcp)
+			ctx->enc_if = &venc_vcp_if;
+		else
+			ctx->enc_if = &venc_h264_if;
 		break;
 	default:
 		return -EINVAL;
@@ -60,6 +63,11 @@ int venc_if_encode(struct mtk_vcodec_enc_ctx *ctx,
 
 	mtk_venc_lock(ctx);
 
+	if (ctx->dev->venc_pdata->uses_vcp) {
+		ret = ctx->enc_if->encode(ctx->drv_handle, opt, frm_buf, bs_buf, result);
+		goto venc_if_encode_pw_on_err;
+	}
+
 	spin_lock_irqsave(&ctx->dev->irqlock, flags);
 	ctx->dev->curr_ctx = ctx;
 	spin_unlock_irqrestore(&ctx->dev->irqlock, flags);
diff --git a/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.h b/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.h
index 889440a436b6..874ed2d3a55c 100644
--- a/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.h
+++ b/drivers/media/platform/mediatek/vcodec/encoder/venc_drv_if.h
@@ -124,6 +124,7 @@ struct venc_done_result {
 
 extern const struct venc_common_if venc_h264_if;
 extern const struct venc_common_if venc_vp8_if;
+extern const struct venc_common_if venc_vcp_if;
 
 /*
  * venc_if_init - Create the driver handle
diff --git a/drivers/media/platform/mediatek/vcodec/encoder/venc_vcp_if.c b/drivers/media/platform/mediatek/vcodec/encoder/venc_vcp_if.c
new file mode 100644
index 000000000000..d640e5c18931
--- /dev/null
+++ b/drivers/media/platform/mediatek/vcodec/encoder/venc_vcp_if.c
@@ -0,0 +1,176 @@
+// SPDX-License-Identifier: GPL-2.0-only
+#include <linux/dma-buf.h>
+#include <linux/module.h>
+#include <linux/slab.h>
+#include <linux/soc/mediatek/mtk-vcp.h>
+
+#include "venc_drv_base.h"
+
+#if IS_REACHABLE(CONFIG_MTK_VCP)
+
+#define VENC_VCP_BITSTREAM_ALIGN	128
+
+struct venc_vcp_instance {
+	struct mtk_vcp_venc_session *session;
+	unsigned int planes;
+	bool prepend_header;
+};
+
+static int venc_vcp_init(struct mtk_vcodec_enc_ctx *ctx)
+{
+	struct venc_vcp_instance *inst;
+	struct device *vcp = ctx->dev->plat_dev->dev.parent;
+	int ret;
+
+	inst = kzalloc_obj(*inst);
+	if (!inst)
+		return -ENOMEM;
+
+	inst->session = mtk_vcp_venc_open(vcp);
+	if (IS_ERR(inst->session)) {
+		ret = PTR_ERR(inst->session);
+		kfree(inst);
+		return ret;
+	}
+
+	ctx->drv_handle = inst;
+	return 0;
+}
+
+static int venc_vcp_set_param(void *handle, enum venc_set_param_type type,
+			      struct venc_enc_param *param)
+{
+	struct venc_vcp_instance *inst = handle;
+	struct mtk_vcp_venc_settings settings;
+	u32 value;
+
+	switch (type) {
+	case VENC_SET_PARAM_ENC:
+		settings = (struct mtk_vcp_venc_settings) {
+			.format = param->input_yuv_fmt,
+			.width = param->width,
+			.height = param->height,
+			.buffer_width = param->buf_width,
+			.buffer_height = param->buf_height,
+			.bitrate = param->bitrate,
+			.framerate = max_t(u32, param->frm_rate, 1),
+			.gop_size = param->gop_size,
+			.intra_period = param->intra_period,
+			.profile = param->h264_profile,
+			.level = param->h264_level,
+		};
+		inst->planes = (settings.format == VENC_YUV_FORMAT_NV12 ||
+				settings.format == VENC_YUV_FORMAT_NV21) ? 2 : 3;
+		inst->prepend_header = false;
+		return mtk_vcp_venc_setup(inst->session, &settings);
+	case VENC_SET_PARAM_PREPEND_HEADER:
+		inst->prepend_header = true;
+		return 0;
+	case VENC_SET_PARAM_FORCE_INTRA:
+	case VENC_SET_PARAM_SKIP_FRAME:
+		return mtk_vcp_venc_update(inst->session, type, 0, false);
+	case VENC_SET_PARAM_ADJUST_BITRATE:
+		value = param->bitrate;
+		break;
+	case VENC_SET_PARAM_ADJUST_FRAMERATE:
+		value = max_t(u32, param->frm_rate, 1);
+		break;
+	case VENC_SET_PARAM_GOP_SIZE:
+		value = param->gop_size;
+		break;
+	case VENC_SET_PARAM_INTRA_PERIOD:
+		value = param->intra_period;
+		break;
+	default:
+		return -EINVAL;
+	}
+	return mtk_vcp_venc_update(inst->session, type, value, true);
+}
+
+static int venc_vcp_copy_header(struct mtk_vcodec_mem *bs, const void *header,
+				u32 bytes, u32 prefix)
+{
+	int ret;
+
+	if (bs->dmabuf) {
+		ret = dma_buf_begin_cpu_access(bs->dmabuf, DMA_BIDIRECTIONAL);
+		if (ret)
+			return ret;
+	}
+	memcpy(bs->va, header, bytes);
+	/* Annex B permits trailing zero bytes before the next start code. */
+	memset(bs->va + bytes, 0, prefix - bytes);
+	if (bs->dmabuf)
+		return dma_buf_end_cpu_access(bs->dmabuf, DMA_BIDIRECTIONAL);
+	return 0;
+}
+
+static int venc_vcp_encode(void *handle, enum venc_start_opt opt,
+			   struct venc_frm_buf *frame, struct mtk_vcodec_mem *bs,
+			   struct venc_done_result *result)
+{
+	struct venc_vcp_instance *inst = handle;
+	bool frame_mode = opt == VENC_START_OPT_ENCODE_FRAME;
+	dma_addr_t input[MTK_VCODEC_MAX_PLANES];
+	u32 sizes[MTK_VCODEC_MAX_PLANES];
+	const void *header = NULL;
+	u32 header_size, prefix = 0;
+	unsigned int i;
+	int ret;
+
+	if (!frame_mode && opt != VENC_START_OPT_ENCODE_SEQUENCE_HEADER)
+		return -EINVAL;
+	if (!frame_mode || inst->prepend_header) {
+		if (!bs->va)
+			return -EFAULT;
+		ret = mtk_vcp_venc_encode_header(inst->session, &header, &header_size);
+		if (ret)
+			return ret;
+		prefix = frame_mode ? ALIGN(header_size, VENC_VCP_BITSTREAM_ALIGN) : header_size;
+		if (prefix > bs->size || (frame_mode && prefix == bs->size))
+			return -ENOSPC;
+	}
+	if (frame_mode) {
+		for (i = 0; i < inst->planes; i++) {
+			input[i] = frame->fb_addr[i].dma_addr;
+			sizes[i] = frame->fb_addr[i].size;
+		}
+		ret = mtk_vcp_venc_encode(inst->session, input, sizes, inst->planes,
+					  bs->dma_addr + prefix, bs->size - prefix,
+					  &result->bs_size, &result->is_key_frm);
+		if (ret)
+			return ret;
+	} else {
+		result->bs_size = 0;
+		result->is_key_frm = false;
+	}
+	if (header) {
+		ret = venc_vcp_copy_header(bs, header, header_size, prefix);
+		if (ret)
+			return ret;
+		result->bs_size += prefix;
+		inst->prepend_header = false;
+	}
+
+	return 0;
+}
+
+static int venc_vcp_deinit(void *handle)
+{
+	struct venc_vcp_instance *inst = handle;
+
+	mtk_vcp_venc_close(inst->session);
+	kfree(inst);
+	return 0;
+}
+
+const struct venc_common_if venc_vcp_if = {
+	.init = venc_vcp_init,
+	.encode = venc_vcp_encode,
+	.set_param = venc_vcp_set_param,
+	.deinit = venc_vcp_deinit,
+};
+
+MODULE_IMPORT_NS("DMA_BUF");
+
+#endif

-- 
2.56.1

