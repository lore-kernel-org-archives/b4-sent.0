From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Fri, 04 Dec 2026 06:37:42 +0000
Subject: [PATCH v3 2/4] media: verisilicon: Don't use a reference smaller
 than the CAPTURE format
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-hantro-dec-size-check-v3-2-06a758c784e7@gmail.com>
References: <20261204-hantro-dec-size-check-v3-0-06a758c784e7@gmail.com>
In-Reply-To: <20261204-hantro-dec-size-check-v3-0-06a758c784e7@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796366261; l=1164;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=p2N58lvm8YBSZKuoMO9/MnUsD+atc6ZQGsFyYv2JSIg=;
 b=Y7IBfdFPVnmamU9J4OkBHjTesnNlvrG5mieCcNEqH5lvCk4ZJzpOgn0HFP6Xfff/VTqDJVBlO
 db3JqrpYcqQD3PdeLI4yydMrRoWCKZ8KGsxwVGzrC1ln/P6LzYsPuQI
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hantro_get_ref() returns a CAPTURE buffer by timestamp without checking
its size. A buffer decoded before the CAPTURE format grew, or one whose
job was refused for being too small, is then read as a reference at the
new size, past its end.

Treat such a buffer as a missing reference: the callers then use the
current picture.

Fixes: bbd267daf4fc ("media: verisilicon: vp9: Allow to change resolution while streaming")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/platform/verisilicon/hantro_drv.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/platform/verisilicon/hantro_drv.c b/drivers/media/platform/verisilicon/hantro_drv.c
index 6e2a90dfc639..573818ecc9d8 100644
--- a/drivers/media/platform/verisilicon/hantro_drv.c
+++ b/drivers/media/platform/verisilicon/hantro_drv.c
@@ -66,7 +66,7 @@ dma_addr_t hantro_get_ref(struct hantro_ctx *ctx, u64 ts)
 	struct vb2_buffer *buf;
 
 	buf = vb2_find_buffer(q, ts);
-	if (!buf)
+	if (!buf || !hantro_dec_buf_fits(ctx, buf))
 		return 0;
 	return hantro_get_dec_buf_addr(ctx, buf);
 }

-- 
2.55.0

