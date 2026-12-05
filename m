From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sat, 05 Dec 2026 09:24:30 +0000
Subject: [PATCH v2 1/4] media: v4l2-jpeg: do not rewind the stream after
 Huffman tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-v4l2-jpeg-dht-rewind-v2-1-45a4131c9c7a@gmail.com>
References: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
In-Reply-To: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Mirela Rabulea <mirela.rabulea@nxp.com>, Ming Qian <ming.qian@nxp.com>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462670; l=1301;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=xJ/qixnhI5wSCtcmYN7vtEvxDC/fNBoLb5ol+O+jXac=;
 b=oM8l6tq5ZCLHUGz9FUSrVH/V4mvm+I3XjVq9bUqi71FwbHQkvwcxiONi7nm4tu9EfMiQh+8nD
 zMBM9a6vR0WDlpYOh3cO2skVXe+l8ZQeM80ECCc20cd0gavu5XFxQMj
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After the table loop len is the number of bytes left in the segment,
normally 0, so jpeg_skip(stream, len - 2) moves the stream back two
bytes and a table that ends in FF C4 fails with -EINVAL. Skip len
bytes instead, and reject a table that is longer than the segment,
which would leave len negative.

Fixes: 50733b5b9102 ("media: add v4l2 JPEG helpers")
Suggested-by: Philipp Zabel <p.zabel@pengutronix.de>
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/v4l2-core/v4l2-jpeg.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/media/v4l2-core/v4l2-jpeg.c b/drivers/media/v4l2-core/v4l2-jpeg.c
index 36a0f1a1b0d97..ee2b4d91d6086 100644
--- a/drivers/media/v4l2-core/v4l2-jpeg.c
+++ b/drivers/media/v4l2-core/v4l2-jpeg.c
@@ -514,6 +514,8 @@ static int jpeg_parse_huffman_tables(struct jpeg_stream *stream,
 
 			mt += li;
 		}
+		if (mt > len - 17)
+			return -EINVAL;
 		/* HUFFVAL - values associated with each Huffman code */
 		ret = jpeg_skip(stream, mt);
 		if (ret < 0)
@@ -525,7 +527,7 @@ static int jpeg_parse_huffman_tables(struct jpeg_stream *stream,
 		}
 	}
 
-	return jpeg_skip(stream, len - 2);
+	return jpeg_skip(stream, len);
 }
 
 /* B.2.4.4 Restart interval definition syntax */

-- 
2.55.0

