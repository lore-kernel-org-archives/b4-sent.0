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
Subject: [PATCH 2/2] drm/msm/dpu: fix transposed PCC matrix in
 _dpu_crtc_get_pcc_coeff()
Date: Wed, 30 Dec 2026 00:22:35 +0800
Message-Id: <20261229-dpu-ctm-pcc-fix-v1-2-87a29ea6a672@gmail.com>
In-Reply-To: <20261229-dpu-ctm-pcc-fix-v1-0-87a29ea6a672@gmail.com>
References: <20261229-dpu-ctm-pcc-fix-v1-0-87a29ea6a672@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798561353; l=1841;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=KRdSLK0ImmA4opnxqVHwPffPROGuccKj9MR7gN7s2iM=;
 b=Rj4t2dr2LjDkK6VCujATm0m6j75CnIiaGjQGgPKjrn9Sq999zjit+fF1DT0yZpHYJLF/WF2r3
 G49qqOSDF6bAgCaby2aYhxNMbxWi6NlSceq4+jL0WhEjOJUH8dmT+Ib
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dpu_setup_dspp_pcc() writes cfg->r.{r,g,b} to PCC_RED_{R,G,B}_OFF,
cfg->g.{r,g,b} to PCC_GREEN_{R,G,B}_OFF, and cfg->b.{r,g,b} to
PCC_BLUE_{R,G,B}_OFF, so struct dpu_hw_pcc_cfg is row-major by output
channel.

_dpu_crtc_get_pcc_coeff() previously assigned the row-major DRM CTM
array into columns (cfg->g.r = matrix[1], cfg->b.r = matrix[2], and so
on), programming the transposed matrix into hardware. Assign each row
of ctm->matrix to the matching output channel row in cfg.

Fixes: 4259ff7ae509 ("drm/msm/dpu: add support for pcc color block in dpu driver")
Cc: stable@vger.kernel.org
Signed-off-by: Jialin Yang <zeshimengxin71453@gmail.com>
---
 drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c | 16 ++++++++--------
 1 file changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c b/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
--- a/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
+++ b/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c
@@ -806,15 +806,15 @@
 		return;
 
 	cfg->r.r = dpu_crtc_convert_s3_15(ctm->matrix[0]);
-	cfg->g.r = dpu_crtc_convert_s3_15(ctm->matrix[1]);
-	cfg->b.r = dpu_crtc_convert_s3_15(ctm->matrix[2]);
-
-	cfg->r.g = dpu_crtc_convert_s3_15(ctm->matrix[3]);
+	cfg->r.g = dpu_crtc_convert_s3_15(ctm->matrix[1]);
+	cfg->r.b = dpu_crtc_convert_s3_15(ctm->matrix[2]);
+
+	cfg->g.r = dpu_crtc_convert_s3_15(ctm->matrix[3]);
 	cfg->g.g = dpu_crtc_convert_s3_15(ctm->matrix[4]);
-	cfg->b.g = dpu_crtc_convert_s3_15(ctm->matrix[5]);
-
-	cfg->r.b = dpu_crtc_convert_s3_15(ctm->matrix[6]);
-	cfg->g.b = dpu_crtc_convert_s3_15(ctm->matrix[7]);
+	cfg->g.b = dpu_crtc_convert_s3_15(ctm->matrix[5]);
+
+	cfg->b.r = dpu_crtc_convert_s3_15(ctm->matrix[6]);
+	cfg->b.g = dpu_crtc_convert_s3_15(ctm->matrix[7]);
 	cfg->b.b = dpu_crtc_convert_s3_15(ctm->matrix[8]);
 }
 

