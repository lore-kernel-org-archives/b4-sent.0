From: Shigeaki Asai <y-asai.0816@docomonet.jp>
Date: Mon, 30 Nov 2026 22:02:38 +0900
Subject: [PATCH 7/7] media: s5p-mfc: do not fail V4L2_DEC_CMD_STOP when not
 streaming
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-s5p-mfc-seek-v1-7-6787e278c1d1@docomonet.jp>
References: <20261130-s5p-mfc-seek-v1-0-6787e278c1d1@docomonet.jp>
In-Reply-To: <20261130-s5p-mfc-seek-v1-0-6787e278c1d1@docomonet.jp>
To: Marek Szyprowski <m.szyprowski@samsung.com>, 
 Andrzej Hajda <andrzej.hajda@intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Kyngmin Park <kyungmin.park@samsung.com>, 
 Kamil Debski <k.debski@samsung.com>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-arm-kernel@lists.infradead.org, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Shigeaki Asai <y-asai.0816@docomonet.jp>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796043786; l=1464;
 i=y-asai.0816@docomonet.jp; s=20261004; h=from:subject:message-id;
 bh=32yxRqV/u/qwk5znMoYrDcAz5suMgPsyf9E314Ibof0=;
 b=DhrdoHkXvdb9C85K2RIe0J8be4vSkKn8aJn/IufC8q2f/XbHjDCJdvwtDweXx8mA1ONJsrROi
 xZeGSKqJG6fAID+78KzlB3SCr2zFL29Gy2aGphER32tJV4dZ/aZIaq8
X-Developer-Key: i=y-asai.0816@docomonet.jp; a=ed25519;
 pk=jkd95ViSn8i/X3oPMHYG1A8mae8IOwOKGE64kzLqC5c=
X-Endpoint-Received: by B4 Relay for y-asai.0816@docomonet.jp/20261004 with auth_id=1110
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The stateful decoder interface says that VIDIOC_DECODER_CMD with
V4L2_DEC_CMD_STOP does not fail if a queue is not streaming; it only
does not start the drain sequence. The driver returns -EINVAL when the
OUTPUT queue is not streaming, so v4l2-compliance reports:

  fail: v4l2-test-codecs.cpp(165): ret
  test VIDIOC_(TRY_)DECODER_CMD: FAIL

Return 0 in that case, without starting the drain sequence.

Tested on an ODROID-XU4 (Exynos5422) with Kodi/FFmpeg and
v4l2-compliance 1.32.0 on a 7.3.4 kernel (LibreELEC).

The problem was investigated and this patch was prepared with the help
of Claude (AI).

Fixes: a34026e75bd1 ("[media] s5p-mfc: Add support for EOS command and EOS event in video decoder")
Signed-off-by: Shigeaki Asai <y-asai.0816@docomonet.jp>
---
 drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
index 6b52617254d9..211301d902c3 100644
--- a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
+++ b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
@@ -885,7 +885,7 @@ static int vidioc_decoder_cmd(struct file *file, void *priv,
 			return -EINVAL;
 
 		if (!vb2_is_streaming(&ctx->vq_src))
-			return -EINVAL;
+			return 0;
 
 		spin_lock_irqsave(&dev->irqlock, flags);
 		if (list_empty(&ctx->src_queue)) {

-- 
2.43.0

