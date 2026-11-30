From: Shigeaki Asai <y-asai.0816@docomonet.jp>
Date: Mon, 30 Nov 2026 22:02:34 +0900
Subject: [PATCH 3/7] media: s5p-mfc: report the supported H.264 decoder
 profiles
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-s5p-mfc-seek-v1-3-6787e278c1d1@docomonet.jp>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796043786; l=2526;
 i=y-asai.0816@docomonet.jp; s=20261004; h=from:subject:message-id;
 bh=k0JXthK8mv97YjWggSNsfoq/jkECuD6rbERXzQk686c=;
 b=kwwhY7BC0zivxCXw4B1JRKi/Ed750DV/YopDrob5BxwP/b+//m8hanzFl/fu7+iaIybBnP398
 9H3p1FLOM9ACygOiFG+7v2CHqAOBU+H+IylarkoQZ7hQeh4b5IIEyXt
X-Developer-Key: i=y-asai.0816@docomonet.jp; a=ed25519;
 pk=jkd95ViSn8i/X3oPMHYG1A8mae8IOwOKGE64kzLqC5c=
X-Endpoint-Received: by B4 Relay for y-asai.0816@docomonet.jp/20261004 with auth_id=1110
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MFC decodes H.264 up to the High profile only: it supports neither
more than 8 bits nor other chroma formats than 4:2:0. The firmware does
not reject such streams (e.g. High 10) either, but outputs corrupted
frames, so applications have no way to know that they should use
another decoder.

Add a read-only V4L2_CID_MPEG_VIDEO_H264_PROFILE menu control to the
decoder, listing the profiles that can be decoded (Baseline,
Constrained Baseline, Main and High), as other stateful decoders do.
The stateful decoder interface lets clients query the supported
profiles with this control.

Tested on an ODROID-XU4 (Exynos5422) with Kodi/FFmpeg on a 7.3.4
kernel (LibreELEC).

The problem was investigated and this patch was prepared with the help
of Claude (AI).

Signed-off-by: Shigeaki Asai <y-asai.0816@docomonet.jp>
---
 drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c | 20 ++++++++++++++++++++
 1 file changed, 20 insertions(+)

diff --git a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
index b46ccc0d9f3d..281bb733ffa8 100644
--- a/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
+++ b/drivers/media/platform/samsung/s5p-mfc/s5p_mfc_dec.c
@@ -1207,6 +1207,7 @@ const struct v4l2_ioctl_ops *get_dec_v4l2_ioctl_ops(void)
 int s5p_mfc_dec_ctrls_setup(struct s5p_mfc_ctx *ctx)
 {
 	struct v4l2_ctrl_config cfg;
+	struct v4l2_ctrl *ctrl;
 	int i;
 
 	v4l2_ctrl_handler_init(&ctx->ctrl_handler, NUM_CTRLS);
@@ -1245,6 +1246,25 @@ int s5p_mfc_dec_ctrls_setup(struct s5p_mfc_ctx *ctx)
 		if (controls[i].is_volatile && ctx->ctrls[i])
 			ctx->ctrls[i]->flags |= V4L2_CTRL_FLAG_VOLATILE;
 	}
+
+	/*
+	 * Report the H.264 profiles that can be decoded, so that applications
+	 * can use another decoder for the others: there is no support for
+	 * more than 8 bits or for other chroma formats than 4:2:0 (High 10,
+	 * High 4:2:2, High 4:4:4), and the firmware does not reject such
+	 * streams but outputs corrupted frames.
+	 */
+	ctrl = v4l2_ctrl_new_std_menu(&ctx->ctrl_handler, &s5p_mfc_dec_ctrl_ops,
+				      V4L2_CID_MPEG_VIDEO_H264_PROFILE,
+				      V4L2_MPEG_VIDEO_H264_PROFILE_HIGH,
+				      BIT(V4L2_MPEG_VIDEO_H264_PROFILE_EXTENDED),
+				      V4L2_MPEG_VIDEO_H264_PROFILE_HIGH);
+	if (ctx->ctrl_handler.error) {
+		mfc_err("Adding H264 profile control failed\n");
+		return ctx->ctrl_handler.error;
+	}
+	ctrl->flags |= V4L2_CTRL_FLAG_READ_ONLY;
+
 	return 0;
 }
 

-- 
2.43.0

