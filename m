From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 15:27:00 +0000
Subject: [PATCH 4/5] media: staging: cedrus: h265: fail the job when the
 bit reader times out
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-b4-cedrus-bitreader-v1-4-678ded51faf1@gmail.com>
References: <20261201-b4-cedrus-bitreader-v1-0-678ded51faf1@gmail.com>
In-Reply-To: <20261201-b4-cedrus-bitreader-v1-0-678ded51faf1@gmail.com>
To: Maxime Ripard <mripard@kernel.org>, 
 Paul Kocialkowski <paulk@sys-base.io>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, linux-staging@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, linux-sunxi@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Emmanuel Gil Peyrot <linkmauve@linkmauve.fr>, 
 Ezequiel Garcia <ezequiel@vanguardiasur.com.ar>, 
 Dmitry Osipenko <dmitry.osipenko@collabora.com>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, stable@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796138816; l=3882;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=4MDbdzEEv6maD3l3XBWBVCpbzc0WAaojv6piD6XP+Kw=;
 b=KuRAcIjiTq3VWapSj31kNmz8uHwWNCG18kU1Q/31pFI1qEXe5GrJklRad/oxsYzxoxx4ma0Jw
 oSsyn4t8HatDF9bVe6PqmULBK0VLv77h8PZz3lF4KVnaTd0u+hlrVqc
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From Dmitry Osipenko's v1 [1], as Jernej asked [2].

cedrus_h265_skip_bits() logs a timeout and goes on, and
cedrus_h265_show_bits() ignores it, so the slice is set up from a wrong
position. Return -ETIMEDOUT from both and fail the job.

Fixes: 91db7a3fc7fe ("media: cedrus: Fix endless loop in cedrus_h265_skip_bits()")
Fixes: e9120e76a6f7 ("media: cedrus: hevc: Fix offset adjustments")
Cc: stable@vger.kernel.org
Link: https://lore.kernel.org/all/20220914150105.209484-1-dmitry.osipenko@collabora.com/ [1]
Link: https://lore.kernel.org/all/1733932.VLH7GnMWUR@kista/ [2]
Suggested-by: Jernej Skrabec <jernej.skrabec@gmail.com>
Co-developed-by: Dmitry Osipenko <dmitry.osipenko@collabora.com>
Signed-off-by: Dmitry Osipenko <dmitry.osipenko@collabora.com>
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/staging/media/sunxi/cedrus/cedrus_h265.c | 37 ++++++++++++++++++------
 1 file changed, 28 insertions(+), 9 deletions(-)

diff --git a/drivers/staging/media/sunxi/cedrus/cedrus_h265.c b/drivers/staging/media/sunxi/cedrus/cedrus_h265.c
index 44539936b550..a00d7bc705c3 100644
--- a/drivers/staging/media/sunxi/cedrus/cedrus_h265.c
+++ b/drivers/staging/media/sunxi/cedrus/cedrus_h265.c
@@ -237,7 +237,7 @@ static void cedrus_h265_pred_weight_write(struct cedrus_dev *dev,
 	}
 }
 
-static void cedrus_h265_skip_bits(struct cedrus_dev *dev, int num)
+static int cedrus_h265_skip_bits(struct cedrus_dev *dev, int num)
 {
 	int count = 0;
 
@@ -248,23 +248,32 @@ static void cedrus_h265_skip_bits(struct cedrus_dev *dev, int num)
 			     VE_DEC_H265_TRIGGER_FLUSH_BITS |
 			     VE_DEC_H265_TRIGGER_TYPE_N_BITS(tmp));
 
-		if (cedrus_wait_for(dev, VE_DEC_H265_STATUS, VE_DEC_H265_STATUS_VLD_BUSY))
+		if (cedrus_wait_for(dev, VE_DEC_H265_STATUS, VE_DEC_H265_STATUS_VLD_BUSY)) {
 			dev_err_ratelimited(dev->dev, "timed out waiting to skip bits\n");
+			return -ETIMEDOUT;
+		}
 
 		count += tmp;
 	}
+
+	return 0;
 }
 
-static u32 cedrus_h265_show_bits(struct cedrus_dev *dev, int num)
+static int cedrus_h265_show_bits(struct cedrus_dev *dev, int num, u32 *val)
 {
 	cedrus_write(dev, VE_DEC_H265_TRIGGER,
 		     VE_DEC_H265_TRIGGER_SHOW_BITS |
 		     VE_DEC_H265_TRIGGER_TYPE_N_BITS(num));
 
-	cedrus_wait_for(dev, VE_DEC_H265_STATUS,
-			VE_DEC_H265_STATUS_VLD_BUSY);
+	if (cedrus_wait_for(dev, VE_DEC_H265_STATUS,
+			    VE_DEC_H265_STATUS_VLD_BUSY)) {
+		dev_err_ratelimited(dev->dev, "timed out waiting to show bits\n");
+		return -ETIMEDOUT;
+	}
 
-	return cedrus_read(dev, VE_DEC_H265_BITS_READ);
+	*val = cedrus_read(dev, VE_DEC_H265_BITS_READ);
+
+	return 0;
 }
 
 static void cedrus_h265_write_scaling_list(struct cedrus_ctx *ctx,
@@ -433,8 +442,10 @@ static int cedrus_h265_setup(struct cedrus_ctx *ctx, struct cedrus_run *run)
 	u32 pic_order_cnt[2];
 	size_t slice_bytes;
 	u8 padding;
+	u32 bits;
 	int count;
 	u32 reg;
+	int ret;
 
 	sps = run->h265.sps;
 	pps = run->h265.pps;
@@ -546,9 +557,15 @@ static int cedrus_h265_setup(struct cedrus_ctx *ctx, struct cedrus_run *run)
 	if (slice_params->data_byte_offset == 0)
 		return -EOPNOTSUPP;
 
-	cedrus_h265_skip_bits(dev, (slice_params->data_byte_offset - 1) * 8);
+	ret = cedrus_h265_skip_bits(dev, (slice_params->data_byte_offset - 1) * 8);
+	if (ret)
+		return ret;
+
+	ret = cedrus_h265_show_bits(dev, 8, &bits);
+	if (ret)
+		return ret;
 
-	padding = cedrus_h265_show_bits(dev, 8);
+	padding = bits;
 
 	/* at least one bit must be set in that byte */
 	if (padding == 0)
@@ -561,7 +578,9 @@ static int cedrus_h265_setup(struct cedrus_ctx *ctx, struct cedrus_run *run)
 	/* Include the one bit. */
 	count++;
 
-	cedrus_h265_skip_bits(dev, 8 - count);
+	ret = cedrus_h265_skip_bits(dev, 8 - count);
+	if (ret)
+		return ret;
 
 	/* Bitstream parameters. */
 

-- 
2.55.0

