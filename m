From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Thu, 03 Dec 2026 05:35:01 +0000
Subject: [PATCH v2 3/4] media: verisilicon: g1: vp8: Use the decoder buffer
 for missing references
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-hantro-dec-size-check-v2-3-94b63c6251a4@gmail.com>
References: <20261203-hantro-dec-size-check-v2-0-94b63c6251a4@gmail.com>
In-Reply-To: <20261203-hantro-dec-size-check-v2-0-94b63c6251a4@gmail.com>
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Andrzej Pietrasiewicz <andrzej.p@collabora.com>
Cc: Sascha Hauer <s.hauer@pengutronix.de>, 
 Tharit Tangkijwanichakul <tharitt97@gmail.com>, linux-media@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796276100; l=2026;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=yBXkH7SYnNnlLetWfy1eT8USz2jviGFYkC91nFCCI1A=;
 b=o1iYQNbuAb+VpIL+7VOUFqfPBx8lrtcnAOsAcmlq5f+ko7Pv8Ps78M77vWBvUQ7Vuy1+jGl8R
 aBaikpDYbUwD+u8S6SoNrf5gENvGPoIYChV8CWnLzvaHhVfJG+w4N9W
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A missing reference falls back to the CAPTURE buffer. With the
post-processor on, that is the post-processor output, not a decoded
picture in the decoder's layout.

Use the decoder buffer, as the output setup does.

Fixes: 8c2d66b036c7 ("media: hantro: Support color conversion via post-processing")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/platform/verisilicon/hantro_g1_vp8_dec.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/media/platform/verisilicon/hantro_g1_vp8_dec.c b/drivers/media/platform/verisilicon/hantro_g1_vp8_dec.c
index 041723fd4c91..d344e8dadadd 100644
--- a/drivers/media/platform/verisilicon/hantro_g1_vp8_dec.c
+++ b/drivers/media/platform/verisilicon/hantro_g1_vp8_dec.c
@@ -378,7 +378,7 @@ static void cfg_ref(struct hantro_ctx *ctx,
 	if (!ref) {
 		vpu_debug(0, "failed to find last frame ts=%llu\n",
 			  hdr->last_frame_ts);
-		ref = vb2_dma_contig_plane_dma_addr(&vb2_dst->vb2_buf, 0);
+		ref = hantro_get_dec_buf_addr(ctx, &vb2_dst->vb2_buf);
 	}
 	vdpu_write_relaxed(vpu, ref, G1_REG_ADDR_REF(0));
 
@@ -387,7 +387,7 @@ static void cfg_ref(struct hantro_ctx *ctx,
 		vpu_debug(0, "failed to find golden frame ts=%llu\n",
 			  hdr->golden_frame_ts);
 	if (!ref)
-		ref = vb2_dma_contig_plane_dma_addr(&vb2_dst->vb2_buf, 0);
+		ref = hantro_get_dec_buf_addr(ctx, &vb2_dst->vb2_buf);
 	if (hdr->flags & V4L2_VP8_FRAME_FLAG_SIGN_BIAS_GOLDEN)
 		ref |= G1_REG_ADDR_REF_TOPC_E;
 	vdpu_write_relaxed(vpu, ref, G1_REG_ADDR_REF(4));
@@ -397,7 +397,7 @@ static void cfg_ref(struct hantro_ctx *ctx,
 		vpu_debug(0, "failed to find alt frame ts=%llu\n",
 			  hdr->alt_frame_ts);
 	if (!ref)
-		ref = vb2_dma_contig_plane_dma_addr(&vb2_dst->vb2_buf, 0);
+		ref = hantro_get_dec_buf_addr(ctx, &vb2_dst->vb2_buf);
 	if (hdr->flags & V4L2_VP8_FRAME_FLAG_SIGN_BIAS_ALT)
 		ref |= G1_REG_ADDR_REF_TOPC_E;
 	vdpu_write_relaxed(vpu, ref, G1_REG_ADDR_REF(5));

-- 
2.55.0

