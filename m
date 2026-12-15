From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 14 Dec 2026 20:13:04 -0600
Subject: [PATCH] media: amphion: Limit the bytesperline requested by user
 space
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l2267-v1-1-88d59aabb8f1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAC+iIGsC/yXMQQ5AMBBA0avIrDXRQYmriAU1GARpVSTi7orlW
 /x/gSXDZKEILjB0sOV18ZBhAHqol54Et96AESqJMhFT43oxI6pMxHUb6TxL81gr8MFmqOPzm5X
 Vb+uakfT+HuC+HwPh3ERuAAAA
X-Change-ID: 20261214-kbug-l2267-3ad0c87583c6
To: Ming Qian <ming.qian@nxp.com>, Zhou Peng <eagle.zhou@nxp.com>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, Shijie Qin <shijie.qin@nxp.com>, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797300784; l=2556;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=KmrX8WSQ3oV1gUyWiENbFTLvIM1/deZMfxdj6GitWTA=;
 b=sOObariiC7wa+MqMJWeI7aRfOYCVtFhg5kdXBEorgbNpvk1srTMhjtWRlrDYrU99XsuBKjUdW
 uro/Vvu5yRBA4GMca3s/SUTe05x5nHYfSh0LVzQSeQ5fzpwBsmu0Owa
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vpu_calc_fmt_bytesperline() takes bytesperline from user space without
an upper limit, and the plane size helpers multiply it by the height in
u32. A large value makes the product wrap, so sizeimage and the vb2
buffers end up much smaller than the stride implies, while the encoder
still passes that stride to the firmware as src_stride.

Limit bytesperline to 64K, which is well above what the largest
supported width needs and keeps the plane sizes within u32.

Found by a static analysis tool.

Fixes: 3cd084519c6f ("media: amphion: add vpu v4l2 m2m support")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/media/platform/amphion/vpu_v4l2.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/media/platform/amphion/vpu_v4l2.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/amphion/vpu_v4l2.c b/drivers/media/platform/amphion/vpu_v4l2.c
index 7cccc994fc50..2fb462a0b685 100644
--- a/drivers/media/platform/amphion/vpu_v4l2.c
+++ b/drivers/media/platform/amphion/vpu_v4l2.c
@@ -24,6 +24,9 @@
 #include "vpu_msgs.h"
 #include "vpu_helpers.h"
 
+/* Keeps the plane size calculation within u32 for all supported heights */
+#define VPU_MAX_BYTESPERLINE	SZ_64K
+
 static char *vpu_type_name(u32 type)
 {
 	return V4L2_TYPE_IS_OUTPUT(type) ? "output" : "capture";
@@ -172,7 +175,8 @@ static int vpu_calc_fmt_bytesperline(struct v4l2_format *f, struct vpu_format *f
 	}
 	if (pixmp->num_planes == fmt->comp_planes) {
 		for (i = 0; i < fmt->comp_planes; i++)
-			fmt->bytesperline[i] = pixmp->plane_fmt[i].bytesperline;
+			fmt->bytesperline[i] = min(pixmp->plane_fmt[i].bytesperline,
+						   VPU_MAX_BYTESPERLINE);
 		return 0;
 	}
 	if (pixmp->num_planes > 1)
@@ -182,7 +186,8 @@ static int vpu_calc_fmt_bytesperline(struct v4l2_format *f, struct vpu_format *f
 	 * so the bytesperline of luma and chroma should be same
 	 */
 	for (i = 0; i < fmt->comp_planes; i++)
-		fmt->bytesperline[i] = pixmp->plane_fmt[0].bytesperline;
+		fmt->bytesperline[i] = min(pixmp->plane_fmt[0].bytesperline,
+					   VPU_MAX_BYTESPERLINE);
 
 	return 0;
 }

---
base-commit: 8fd1cd28e9f96e85d2381a046ba2519dbd46c606
change-id: 20261214-kbug-l2267-3ad0c87583c6

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

