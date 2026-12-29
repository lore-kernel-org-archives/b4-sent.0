From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 freedreno@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Jialin Yang <zeshimengxin71453@gmail.com>, stable@vger.kernel.org
Subject: [PATCH 1/2] drm/msm/dpu: convert CTM S31.32 sign-magnitude to
 Q3.15
Date: Wed, 30 Dec 2026 00:22:34 +0800
Message-Id: <20261229-dpu-ctm-pcc-fix-v1-1-87a29ea6a672@gmail.com>
In-Reply-To: <20261229-dpu-ctm-pcc-fix-v1-0-87a29ea6a672@gmail.com>
References: <20261229-dpu-ctm-pcc-fix-v1-0-87a29ea6a672@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798561353; l=2599;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=qC0aXwRN3u0HhXtr9rjZdBqYP8jYGQem0EMeQssmUwc=;
 b=o/2GmsCgzsQMeNrteYUkZUWxVL/YpfO2mzEHag8Ezpoti+eeVNK/IelIfQ2YdrlMqi6dxsL6E
 ZUb/GcxUHQ4B3DSKWW0nsca9vedNfKeao3dpPuZkn+EhtY97nKGHONT
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CONVERT_S3_15() stripped BIT_ULL(63) from struct drm_color_ctm entries
without negating negative values or clamping magnitudes that exceed the
18-bit signed Q3.15 range. Any negative off-diagonal color correction
coefficient was therefore programmed as a positive coefficient.

Use drm_color_ctm_s31_32_to_qm_n(val, 3, 15) masked to 18 bits instead,
so sign-magnitude S31.32 inputs are properly clamped and converted to
two's-complement Q3.15 values.

Fixes: 4259ff7ae509 ("drm/msm/dpu: add support for pcc color block in dpu driver")
Cc: stable@vger.kernel.org
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
 drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c | 29 ++++++++++++++++-------------
 1 file changed, 16 insertions(+), 13 deletions(-)

diff --git a/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c b/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
--- a/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
+++ b/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
@@ -14,6 +14,7 @@
 
 #include <drm/drm_atomic.h>
 #include <drm/drm_blend.h>
+#include <drm/drm_color_mgmt.h>
 #include <drm/drm_crtc.h>
 #include <drm/drm_flip_work.h>
 #include <drm/drm_framebuffer.h>
@@ -41,8 +42,10 @@
 /* timeout in ms waiting for frame done */
 #define DPU_CRTC_FRAME_DONE_TIMEOUT_MS	60
 
-#define	CONVERT_S3_15(val) \
-	(((((u64)val) & ~BIT_ULL(63)) >> 17) & GENMASK_ULL(17, 0))
+static u32 dpu_crtc_convert_s3_15(u64 val)
+{
+	return drm_color_ctm_s31_32_to_qm_n(val, 3, 15) & GENMASK(17, 0);
+}
 
 static struct dpu_kms *_dpu_crtc_get_kms(struct drm_crtc *crtc)
 {
@@ -802,17 +805,17 @@
 	if (!ctm)
 		return;
 
-	cfg->r.r = CONVERT_S3_15(ctm->matrix[0]);
-	cfg->g.r = CONVERT_S3_15(ctm->matrix[1]);
-	cfg->b.r = CONVERT_S3_15(ctm->matrix[2]);
-
-	cfg->r.g = CONVERT_S3_15(ctm->matrix[3]);
-	cfg->g.g = CONVERT_S3_15(ctm->matrix[4]);
-	cfg->b.g = CONVERT_S3_15(ctm->matrix[5]);
-
-	cfg->r.b = CONVERT_S3_15(ctm->matrix[6]);
-	cfg->g.b = CONVERT_S3_15(ctm->matrix[7]);
-	cfg->b.b = CONVERT_S3_15(ctm->matrix[8]);
+	cfg->r.r = dpu_crtc_convert_s3_15(ctm->matrix[0]);
+	cfg->g.r = dpu_crtc_convert_s3_15(ctm->matrix[1]);
+	cfg->b.r = dpu_crtc_convert_s3_15(ctm->matrix[2]);
+
+	cfg->r.g = dpu_crtc_convert_s3_15(ctm->matrix[3]);
+	cfg->g.g = dpu_crtc_convert_s3_15(ctm->matrix[4]);
+	cfg->b.g = dpu_crtc_convert_s3_15(ctm->matrix[5]);
+
+	cfg->r.b = dpu_crtc_convert_s3_15(ctm->matrix[6]);
+	cfg->g.b = dpu_crtc_convert_s3_15(ctm->matrix[7]);
+	cfg->b.b = dpu_crtc_convert_s3_15(ctm->matrix[8]);
 }
 
 static void _dpu_crtc_get_gc_lut(struct drm_crtc_state *state,

