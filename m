From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sat, 05 Dec 2026 09:24:32 +0000
Subject: [PATCH v2 3/4] media: v4l2-jpeg: skip the rest of a quantization
 table segment
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-v4l2-jpeg-dht-rewind-v2-3-45a4131c9c7a@gmail.com>
References: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
In-Reply-To: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Mirela Rabulea <mirela.rabulea@nxp.com>, Ming Qian <ming.qian@nxp.com>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462670; l=894;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=FiaQ0ltw//4tudEvxu2402lCwDj5x1om6bLEvhcrH9I=;
 b=b/CLheqF1wDWb/wYZfGbBCJIwsk/rQnGazjmCKQKsb8JnJo5knJkJqObVo1ZdRPXaiQLT9ay5
 lICF9d5ITS1BcpvOjxaY7eLwt8GF/6VWKGsv7g/IhrD1VseiQx1E+4a
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bytes left in the segment after the last table are not skipped, so the
next marker search scans them. A segment that ends in FF C4, for
example, fails with -EINVAL.

Fixes: 50733b5b9102 ("media: add v4l2 JPEG helpers")
Suggested-by: Philipp Zabel <p.zabel@pengutronix.de>
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/v4l2-core/v4l2-jpeg.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/v4l2-core/v4l2-jpeg.c b/drivers/media/v4l2-core/v4l2-jpeg.c
index f900e29f9a84d..3951e4b56a32f 100644
--- a/drivers/media/v4l2-core/v4l2-jpeg.c
+++ b/drivers/media/v4l2-core/v4l2-jpeg.c
@@ -470,7 +470,7 @@ static int jpeg_parse_quantization_tables(struct jpeg_stream *stream,
 		len -= pq ? 129 : 65;
 	}
 
-	return 0;
+	return jpeg_skip(stream, len);
 }
 
 /* B.2.4.2 Huffman table-specification syntax */

-- 
2.55.0

