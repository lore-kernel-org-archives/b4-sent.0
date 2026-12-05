From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sat, 05 Dec 2026 09:24:31 +0000
Subject: [PATCH v2 2/4] media: v4l2-jpeg: check the segment length for
 16-bit quantization tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-v4l2-jpeg-dht-rewind-v2-2-45a4131c9c7a@gmail.com>
References: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
In-Reply-To: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Mirela Rabulea <mirela.rabulea@nxp.com>, Ming Qian <ming.qian@nxp.com>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462670; l=916;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=mwwjXEGHWzhkUswMNfYb8Dkf0yLVAZJ6FH+PBg/jbBE=;
 b=yxPaifhiPYcpXjLQs0PzoJ0R4qx/Kqrux3Sfn8iGlwg0WjbZBq19DL10eQteUX337P/evEnQl
 fyKsTq0yynBBm9O8YLZffZ7zQyHWozWrel21j3BkKfORm1Cc9EaMd2n
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The table loop only makes sure that 65 bytes are left in the segment,
but a table with 16-bit elements takes 129. Such a table at the end of
a short segment is read past the end of the segment.

Fixes: 50733b5b9102 ("media: add v4l2 JPEG helpers")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/v4l2-core/v4l2-jpeg.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/media/v4l2-core/v4l2-jpeg.c b/drivers/media/v4l2-core/v4l2-jpeg.c
index ee2b4d91d6086..f900e29f9a84d 100644
--- a/drivers/media/v4l2-core/v4l2-jpeg.c
+++ b/drivers/media/v4l2-core/v4l2-jpeg.c
@@ -453,6 +453,9 @@ static int jpeg_parse_quantization_tables(struct jpeg_stream *stream,
 		if (tq > 3)
 			return -EINVAL;
 
+		if (len < (pq ? 129 : 65))
+			return -EINVAL;
+
 		/* quantization table element */
 		qk = stream->curr;
 		ret = jpeg_skip(stream, pq ? 128 : 64);

-- 
2.55.0

