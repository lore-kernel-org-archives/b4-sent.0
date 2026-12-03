From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Thu, 03 Dec 2026 05:35:02 +0000
Subject: [PATCH v2 4/4] media: verisilicon: Fail the job if the decoder
 buffer can't be allocated
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-hantro-dec-size-check-v2-4-94b63c6251a4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796276100; l=1704;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=Vi1t4idhv9DIH5hqO8lI3K7m3s+QBHKnjrtFAuMLRuk=;
 b=5H7s+W+pVOfoNeHV1zsMtLSPaen9mUaZVt8L5kI36ZYtZlKZc7kIVw0Bvxyx10ptyKbKkSP3+
 0oTXWBv5YyxA729ODtr0ICH9KjdP63bwiFYJQIDgGZFZxThdkknrLi3
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hantro_postproc_get_dec_buf_addr() allocates the decoder buffer of a
CAPTURE buffer on demand and returns 0 if that fails. The codecs then
program address 0 as the decode target.

Get the address when the job starts and fail the job if it is 0.

Fixes: 26711491a807 ("media: verisilicon: Refactor postprocessor to store more buffers")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/platform/verisilicon/hantro_drv.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/verisilicon/hantro_drv.c b/drivers/media/platform/verisilicon/hantro_drv.c
index 573818ecc9d8..986c7c722ad9 100644
--- a/drivers/media/platform/verisilicon/hantro_drv.c
+++ b/drivers/media/platform/verisilicon/hantro_drv.c
@@ -146,7 +146,8 @@ void hantro_watchdog(struct work_struct *work)
 
 /*
  * Fails when the CAPTURE buffer is too small for the format that the controls
- * of the request set; the caller then calls hantro_abort_prepare_run().
+ * of the request set, or when the post-processor's decoder buffer cannot be
+ * allocated; the caller then calls hantro_abort_prepare_run().
  */
 int hantro_start_prepare_run(struct hantro_ctx *ctx)
 {
@@ -160,6 +161,10 @@ int hantro_start_prepare_run(struct hantro_ctx *ctx)
 	    !hantro_dec_buf_fits(ctx, &hantro_get_dst_buf(ctx)->vb2_buf))
 		return -EINVAL;
 
+	if (!ctx->is_encoder &&
+	    !hantro_get_dec_buf_addr(ctx, &hantro_get_dst_buf(ctx)->vb2_buf))
+		return -ENOMEM;
+
 	if (!ctx->is_encoder && !ctx->dev->variant->late_postproc) {
 		if (hantro_needs_postproc(ctx, ctx->vpu_dst_fmt))
 			hantro_postproc_enable(ctx);

-- 
2.55.0

