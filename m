From: Jialin Yang <zeshimengxin71453@gmail.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 freedreno@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Jialin Yang <zeshimengxin71453@gmail.com>
Subject: [PATCH 0/2] drm/msm/dpu: fix CTM S31.32 conversion and PCC
 transpose
Date: Wed, 30 Dec 2026 00:22:33 +0800
Message-Id: <20261229-dpu-ctm-pcc-fix-v1-0-87a29ea6a672@gmail.com>
X-Mailer: b4 0.16.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798561353; l=1057;
 i=zeshimengxin71453@gmail.com; s=20261218; h=from:subject:message-id;
 bh=QjS3JekafcuyWMtqpXoFzIq3nn4GQ0Wm+SomjGuI1v4=;
 b=3reHpxAUEeS3IBpxCyu5QFiVVtTqi2CQA7B9BVUhHb3WFAuzTJ2Zw2vDTfKn7cMhNdBP2giET
 dp1nyGNqxSkCS1ybB2lD2RjyMhBohy/3T4QsU7u9EjhgI04Sq/M2962
X-Developer-Key: i=zeshimengxin71453@gmail.com; a=ed25519;
 pk=xGA/zC6CKBm/ULj4hGbl9eLGeKlmdx5kfHaEtEOCjVI=
X-Endpoint-Received: by B4 Relay for zeshimengxin71453@gmail.com/20261218 with auth_id=1923
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes two independent bugs in DPU CRTC CTM-to-PCC
programming in _dpu_crtc_get_pcc_coeff():

1. CONVERT_S3_15() masked off BIT_ULL(63) without negating negative
   struct drm_color_ctm entries, turning negative off-diagonal color
   matrix coefficients positive. Replace it with a helper calling
   drm_color_ctm_s31_32_to_qm_n(val, 3, 15).

2. _dpu_crtc_get_pcc_coeff() populated struct dpu_hw_pcc_cfg transposed
   relative to dpu_setup_dspp_pcc() (which maps cfg->r.{r,g,b} to the
   red output row registers PCC_RED_{R,G,B}_OFF).

Both bugs were encountered on Xiaomi Mi Pad 5 Pro (SM8250) when applying
a 3x3 color matrix with negative off-diagonal coefficients, and hardware
testing with both fixes restored accurate output colors.

Jialin Yang (2):
  drm/msm/dpu: convert CTM S31.32 sign-magnitude to Q3.15
  drm/msm/dpu: fix transposed PCC matrix in _dpu_crtc_get_pcc_coeff()

 drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c | 29 ++++++++++++++++-------------
 1 file changed, 16 insertions(+), 13 deletions(-)

