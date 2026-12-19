From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 14:18:12 -0800
Subject: [PATCH v3 5/5] media: tegra-vde: reject CABAC in the H.264 PPS
 control
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v3-5-4ea951c0f2e2@proton.me>
References: <20261219-tegra-vde-fixes-v3-0-4ea951c0f2e2@proton.me>
In-Reply-To: <20261219-tegra-vde-fixes-v3-0-4ea951c0f2e2@proton.me>
To: Dmitry Osipenko <digetx@gmail.com>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Hans Verkuil <hverkuil@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Mauro Carvalho Chehab <mchehab+huawei@kernel.org>, 
 Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2316;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=Jw8dyFUpAEjng0EropLjgKV6oOd9NhYVOATlA/Sd4FU=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNnqTMv3eay3SVty8rul14o7iQ9XMRx5mCK9ITVou81pb
 omLd9aLdZSyMIhxMciKKbKwNhimzj/BFlCoP+8QzBxWJqAhKxi4OAVgIs5mDP+rRab+uceuVS3z
 /WDP+gmf3z70XDXHICAq/KGe8F3h4It7GX4yujYa/r3T1v6OQ+GMW0/c6X4NqY8na9zuzzA3XbQ
 keyUvAA==
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tegra-vde does not support CABAC: the hardware needs the slice headers
of CABAC streams parsed in software, which the driver does not do. It
notices only when the decode job runs, and then completes the buffers
with an error. Stateless decoders in userspace (FFmpeg's V4L2 request
hwaccel, for one) queue the job asynchronously and do not look at the
buffer error flag, so a CABAC stream plays as broken frames.

Validate the PPS in a try_ctrl handler, as other stateless drivers do for
features they lack, so that setting the controls fails right away. Players
that handle that error fall back to software decoding (mpv does after a
few frames).

Fixes: 24d5d2bafb46 ("media: staging: tegra-vde: Support V4L stateless video decoder API")
Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 drivers/media/platform/nvidia/tegra-vde/v4l2.c | 31 +++++++++++++++++++++++++-
 1 file changed, 30 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/nvidia/tegra-vde/v4l2.c b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
index ed785adfc62a..2bd94bde0b4a 100644
--- a/drivers/media/platform/nvidia/tegra-vde/v4l2.c
+++ b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
@@ -17,10 +17,39 @@
 
 #include "vde.h"
 
+static int tegra_try_ctrl(struct v4l2_ctrl *ctrl)
+{
+	const struct v4l2_ctrl_h264_pps *pps;
+
+	switch (ctrl->id) {
+	case V4L2_CID_STATELESS_H264_PPS:
+		pps = ctrl->p_new.p_h264_pps;
+
+		/*
+		 * CABAC streams need their slice headers parsed in
+		 * software, which the driver does not do. Reject them here
+		 * rather than failing the decode job later, so that
+		 * userspace gets an error and can fall back to software.
+		 */
+		if (pps->flags & V4L2_H264_PPS_FLAG_ENTROPY_CODING_MODE)
+			return -EINVAL;
+		break;
+	}
+
+	return 0;
+}
+
+static const struct v4l2_ctrl_ops tegra_ctrl_ops = {
+	.try_ctrl = tegra_try_ctrl,
+};
+
 static const struct v4l2_ctrl_config ctrl_cfgs[] = {
 	{	.id = V4L2_CID_STATELESS_H264_DECODE_PARAMS,	},
 	{	.id = V4L2_CID_STATELESS_H264_SPS,		},
-	{	.id = V4L2_CID_STATELESS_H264_PPS,		},
+	{
+		.id = V4L2_CID_STATELESS_H264_PPS,
+		.ops = &tegra_ctrl_ops,
+	},
 	{
 		.id = V4L2_CID_STATELESS_H264_DECODE_MODE,
 		.min = V4L2_STATELESS_H264_DECODE_MODE_FRAME_BASED,

-- 
2.53.0

