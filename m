From: Shigeaki Asai <y-asai.0816@docomonet.jp>
Date: Mon, 30 Nov 2026 22:02:36 +0900
Subject: [PATCH 5/7] media: s5p-mfc: support VIDIOC_TRY_DECODER_CMD
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-s5p-mfc-seek-v1-5-6787e278c1d1@docomonet.jp>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796043786; l=2256;
 i=y-asai.0816@docomonet.jp; s=20261004; h=from:subject:message-id;
 bh=CyodjPxFG3bPsJgwbSP9HlEjayq1l1ZxQsvja3z2Qz8=;
 b=vmvqdX8OhmnnecTagE10WINV1EuYUOBOMkfAtcqjkQA1gMDrIIOrJaWrJhgeNp8wltKPgmaXZ
 RpwkRsYuhyAAw6zN8fbpx0RGtWgQ4oZzct6HhWQB7t5aEbWk4k7ih1Q
X-Developer-Key: i=y-asai.0816@docomonet.jp; a=ed25519;
 pk=jkd95ViSn8i/X3oPMHYG1A8mae8IOwOKGE64kzLqC5c=
X-Endpoint-Received: by B4 Relay for y-asai.0816@docomonet.jp/20261004 with auth_id=1110
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The stateful decoder interface lets clients check a decoder command
with VIDIOC_TRY_DECODER_CMD, but the driver only implements
VIDIOC_DECODER_CMD, so v4l2-compliance reports:

  fail: v4l2-test-codecs.cpp(119): ret == ENOTTY
  test VIDIOC_(TRY_)DECODER_CMD: FAIL

Add a try_decoder_cmd handler that accepts V4L2_DEC_CMD_STOP and
V4L2_DEC_CMD_START and clears the fields the driver does not support,
like v4l2_m2m_ioctl_try_decoder_cmd() does for mem2mem drivers. The
driver does not use the mem2mem framework, so that helper cannot be
used directly.

Tested on an ODROID-XU4 (Exynos5422) with Kodi/FFmpeg and
v4l2-compliance 1.32.0 on a 7.3.4 kernel (LibreELEC).

The problem was investigated and this patch was prepared with the help
of Claude (AI).

Signed-off-by: Shigeaki Asai <y-asai.0816@docomonet.jp>
---
 drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c | 19 +++++++++++++++++++
 1 file changed, 19 insertions(+)

diff --git a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
index 281bb733ffa8..99df8f5e36c8 100644
--- a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
+++ b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
@@ -853,6 +853,24 @@ static int vidioc_g_selection(struct file *file, void *priv,
 	return 0;
 }
 
+static int vidioc_try_decoder_cmd(struct file *file, void *priv,
+				  struct v4l2_decoder_cmd *cmd)
+{
+	switch (cmd->cmd) {
+	case V4L2_DEC_CMD_STOP:
+		cmd->stop.pts = 0;
+		break;
+	case V4L2_DEC_CMD_START:
+		cmd->start.speed = 0;
+		cmd->start.format = V4L2_DEC_START_FMT_NONE;
+		break;
+	default:
+		return -EINVAL;
+	}
+	cmd->flags = 0;
+	return 0;
+}
+
 static int vidioc_decoder_cmd(struct file *file, void *priv,
 			      struct v4l2_decoder_cmd *cmd)
 {
@@ -946,6 +964,7 @@ static const struct v4l2_ioctl_ops s5p_mfc_dec_ioctl_ops = {
 	.vidioc_streamon = vidioc_streamon,
 	.vidioc_streamoff = vidioc_streamoff,
 	.vidioc_g_selection = vidioc_g_selection,
+	.vidioc_try_decoder_cmd = vidioc_try_decoder_cmd,
 	.vidioc_decoder_cmd = vidioc_decoder_cmd,
 	.vidioc_subscribe_event = vidioc_subscribe_event,
 	.vidioc_unsubscribe_event = v4l2_event_unsubscribe,

-- 
2.43.0

