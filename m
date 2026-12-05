From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sat, 05 Dec 2026 09:24:33 +0000
Subject: [PATCH v2 4/4] media: v4l2-jpeg: reject APP14 segments that are
 too short
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-v4l2-jpeg-dht-rewind-v2-4-45a4131c9c7a@gmail.com>
References: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
In-Reply-To: <20261205-v4l2-jpeg-dht-rewind-v2-0-45a4131c9c7a@gmail.com>
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Mirela Rabulea <mirela.rabulea@nxp.com>, Ming Qian <ming.qian@nxp.com>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796462670; l=1228;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=7OzG51ieONq4kBeq1vecz3IwyN1HcpbWWB+7q/OG5do=;
 b=g3xWG269cI4lxay4fEKjxOoQHFj9bfZl7GqY7LFAiSWfOGDsNQb6HlEKWPR+S1FmenjCBjixu
 tI4zieiITlzAOYNah9zEvL2GRgfVX3l0UAaVvTWY9Iy1Ggbrf5VeWZm
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A length below 2, or below 14 in an Adobe segment, makes the skip
count negative, and jpeg_skip() then moves the stream backwards.
Return -EINVAL for both.

Fixes: b8035f7988a8 ("media: Add parsing for APP14 data segment in jpeg helpers")
Fixes: 251c0ea6efd3 ("media: v4l2-jpeg: ignore the unknown APP14 marker")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/v4l2-core/v4l2-jpeg.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/media/v4l2-core/v4l2-jpeg.c b/drivers/media/v4l2-core/v4l2-jpeg.c
index 3951e4b56a32f..e64e8674e0253 100644
--- a/drivers/media/v4l2-core/v4l2-jpeg.c
+++ b/drivers/media/v4l2-core/v4l2-jpeg.c
@@ -577,6 +577,8 @@ static int jpeg_parse_app14_data(struct jpeg_stream *stream,
 	lp = jpeg_get_word_be(stream);
 	if (lp < 0)
 		return lp;
+	if (lp < 2)
+		return -EINVAL;
 
 	/* Check for "Adobe\0" in Ap1..6 */
 	if (stream->curr + 6 > stream->end ||
@@ -596,6 +598,9 @@ static int jpeg_parse_app14_data(struct jpeg_stream *stream,
 
 	/* skip the rest of the segment, this ensures at least it is complete */
 	skip = lp - 2 - 11 - 1;
+	if (skip < 0)
+		return -EINVAL;
+
 	return jpeg_skip(stream, skip);
 }
 

-- 
2.55.0

