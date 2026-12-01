From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 15:26:58 +0000
Subject: [PATCH 2/5] media: staging: cedrus: h264: reject a slice header
 larger than the slice
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-b4-cedrus-bitreader-v1-2-678ded51faf1@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796138816; l=963;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=T76nhLvJBZq9g8P1TbaUzzVZJrDUUzRLXIRhekpx50g=;
 b=3NcuFgycv+B/5Myd5Aj4wAD2buoFk3OcaRD0+pE53iZiPXXztafZxyD8MtK5xXLH0NMhVmWgI
 DGzeT0h5CfDBWB2tv/A/tAMarZQS4dgOMFnqhqgxHiPqw6qHqs602S1
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

header_bit_size comes from userspace and is not checked; skipping up to
2^31 bits takes seconds. Fail the job when it is larger than the slice.

Fixes: 61ad123318c2 ("media: cedrus: Fix decoding for some H264 videos")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/staging/media/sunxi/cedrus/cedrus_h264.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/staging/media/sunxi/cedrus/cedrus_h264.c b/drivers/staging/media/sunxi/cedrus/cedrus_h264.c
index c683f1261da7..5ff13fea9f55 100644
--- a/drivers/staging/media/sunxi/cedrus/cedrus_h264.c
+++ b/drivers/staging/media/sunxi/cedrus/cedrus_h264.c
@@ -384,6 +384,9 @@ static int cedrus_set_params(struct cedrus_ctx *ctx,
 	u32 reg;
 	int ret;
 
+	if (slice->header_bit_size > slice_bytes * 8)
+		return -EINVAL;
+
 	cedrus_write(dev, VE_H264_VLD_LEN, slice_bytes * 8);
 	cedrus_write(dev, VE_H264_VLD_OFFSET, 0);
 

-- 
2.55.0

