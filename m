From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 12:08:02 -0800
Subject: [PATCH v2 5/5] media: tegra-vde: reject CABAC in the H.264 PPS
 control
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v2-5-e76a84b80847@proton.me>
References: <20261219-tegra-vde-fixes-v2-0-e76a84b80847@proton.me>
In-Reply-To: <20261219-tegra-vde-fixes-v2-0-e76a84b80847@proton.me>
To: Dmitry Osipenko <digetx@gmail.com>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Hans Verkuil <hverkuil@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2224;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=51xOhgdbY2sgKUCiE6/mtWJQZ25PTBswguXiiAADQVc=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNlqT9QlM0zj376ZOcXN6mvLHEXT3jcaKpUr/txND0rOc
 /d3OJjUUcrCIMbFICumyMLaYJg6/wRbQKH+vEMwc1iZQIYwcHEKwESyPzP8lWbV837t1WdQ8nZi
 uMs8rZNfJH445npOOf+zbir3wfWu/Ay/2VPd3QojJzWzT6xnfTBjWcilg8Z1ftPXPpR403Up1m8
 rNwA=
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

Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 drivers/media/platform/nvidia/tegra-vde/v4l2.c | 31 +++++++++++++++++++++++++-
 1 file changed, 30 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/nvidia/tegra-vde/v4l2.c b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
index 7df81b9739a3..57b9198e5b9c 100644
--- a/drivers/media/platform/nvidia/tegra-vde/v4l2.c
+++ b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
@@ -18,10 +18,39 @@
 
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

