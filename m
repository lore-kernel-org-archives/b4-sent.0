From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sat, 05 Dec 2026 22:48:34 +0000
Subject: [PATCH] media: verisilicon: Refuse MPEG-2 sequences below the
 minimum size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-hantro-mpeg2-min-size-v1-1-dfeb36b9f397@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0Q5EMBCF4VeRuTZJddMGryIuisFIlHTsRla8u
 +LyO8n5DxAKTAJlckCgHwsvPiJLE2hH5wdC7qJBK20zrQzGcQsLzisNGmf2KPwndM4WxuYmLz4
 K4ncN1PP+dKv6tXybidrtjsF5XiFF9g95AAAA
X-Change-ID: 20261205-hantro-mpeg2-min-size-aa6956858930
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Boris Brezillon <boris.brezillon@collabora.com>, 
 Ezequiel Garcia <ezequiel@vanguardiasur.com.ar>, 
 Jonas Karlman <jonas@kwiboo.se>
Cc: linux-media@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796510913; l=2595;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=UgwLUWAKo0jOg2bjsgb/UunUPnDHquGZL5ysSF9iwRE=;
 b=PEhx4KJVx7ZGaILV80C8ZPuzRLIH/lra+ngtu1OkuM/1jfJdqiUx8IgolbRHU2XcSr377gVgt
 /7u9lJQE6BKCoGbOZD9SyTcAjajklkzKlj5rqSLh0NZkWW/EZbZEpLt
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MPEG-2 decoder programs its size in macroblocks from the CAPTURE
format, which is clamped to the 48x48 hardware minimum. A 16x16 or
32x32 sequence thus decodes as 3x3 macroblocks into a garbage picture.
Without the clamp, the VDPU2 times out on such frames.

Refuse sequences that are smaller than the coded format minimum.

Fixes: 879dee56a40c ("media: rockchip/vpu: Add MPEG2 decoding support to RK3399")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Tested on an Orange Pi 5 (RK3588S, VDPU121): 16x16 and 32x32 MPEG-2
streams are refused, other MPEG-1/2 conformance streams decode as before.

Developed with Claude (Anthropic), which wrote the code and the commit messages. I reviewed every change.
---
 drivers/media/platform/verisilicon/hantro_drv.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/drivers/media/platform/verisilicon/hantro_drv.c b/drivers/media/platform/verisilicon/hantro_drv.c
index 5c962847fdf5..890af2ca27ce 100644
--- a/drivers/media/platform/verisilicon/hantro_drv.c
+++ b/drivers/media/platform/verisilicon/hantro_drv.c
@@ -276,6 +276,9 @@ queue_init(void *priv, struct vb2_queue *src_vq, struct vb2_queue *dst_vq)
 
 static int hantro_try_ctrl(struct v4l2_ctrl *ctrl)
 {
+	struct hantro_ctx *ctx = container_of(ctrl->handler,
+					      struct hantro_ctx, ctrl_handler);
+
 	if (ctrl->id == V4L2_CID_STATELESS_H264_SPS) {
 		const struct v4l2_ctrl_h264_sps *sps = ctrl->p_new.p_h264_sps;
 
@@ -305,6 +308,15 @@ static int hantro_try_ctrl(struct v4l2_ctrl *ctrl)
 
 		if (sequence->bit_depth != 8 && sequence->bit_depth != 10)
 			return -EINVAL;
+	} else if (ctrl->id == V4L2_CID_STATELESS_MPEG2_SEQUENCE) {
+		const struct v4l2_ctrl_mpeg2_sequence *seq = ctrl->p_new.p_mpeg2_sequence;
+		const struct v4l2_frmsize_stepwise *frmsize = &ctx->vpu_src_fmt->frmsize;
+
+		/* Refuse sizes below the minimum; 0x0 is the control default */
+		if ((seq->horizontal_size || seq->vertical_size) &&
+		    (ALIGN(seq->horizontal_size, MB_DIM) < frmsize->min_width ||
+		     ALIGN(seq->vertical_size, MB_DIM) < frmsize->min_height))
+			return -EINVAL;
 	}
 
 	return 0;
@@ -465,6 +477,7 @@ static const struct hantro_ctrl controls[] = {
 		.codec = HANTRO_MPEG2_DECODER,
 		.cfg = {
 			.id = V4L2_CID_STATELESS_MPEG2_SEQUENCE,
+			.ops = &hantro_ctrl_ops,
 		},
 	}, {
 		.codec = HANTRO_MPEG2_DECODER,

---
base-commit: 52fec895d81d2b587f1b2c43e661509c1276096d
change-id: 20261205-hantro-mpeg2-min-size-aa6956858930

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

