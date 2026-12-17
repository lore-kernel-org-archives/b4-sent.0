From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Date: Thu, 17 Dec 2026 15:25:11 +0100
Subject: [PATCH] staging: media: atomisp: rename uDIGIT_FITTING() to
 u_digit_fitting()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-kernel-fix-atomisp-u-digit-fitting-v1-1-1d015f77614e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMbwI2sC/yWN0Q6CMAxFf4X02SZsEZb4K8aHAWUUdZC1GBPCv
 1v18dycnLuDUGESuFQ7FHqx8JIN3KmCfoo5EfJgDL72rfMu4J1KpgeO/Maoy5NlxQ0HTqy2qXJ
 OeG66GEJN5rdgobWQ6b+T6+3PsnUz9fotw3F8AEO6t/6GAAAA
X-Change-ID: 20261217-kernel-fix-atomisp-u-digit-fitting-45ba770e1216
To: Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-staging@lists.linux.dev, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797517513; l=16260;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=rU3uOcX7MwjBvHt0YXDIxaFPcw9LgSrvG+xmfxEYrYs=;
 b=ZICNy5MSsbArFEPcJVUZxxO2JWujcrjS2cOPWCVczITi6hVIwVINLxzUaCQ85USzgH3z70opW
 LpyKe+ijcbiCVI6GUXvArcBrB/12D+FJyIy++PM8Xq4FZtU9czcYtdZ
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Rename uDIGIT_FITTING() to u_digit_fitting() across the atomisp driver
to follow the kernel coding style and avoid CamelCase warnings
reported by checkpatch.pl.

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
 .../pci/isp/kernels/bh/bh_2/ia_css_bh.host.c       |  6 ++---
 .../pci/isp/kernels/bnr/bnr_1.0/ia_css_bnr.host.c  |  8 +++---
 .../pci/isp/kernels/de/de_1.0/ia_css_de.host.c     | 12 ++++-----
 .../pci/isp/kernels/dp/dp_1.0/ia_css_dp.host.c     | 20 +++++++--------
 .../pci/isp/kernels/gc/gc_1.0/ia_css_gc.host.c     | 10 +++-----
 .../pci/isp/kernels/ob/ob2/ia_css_ob2.host.c       |  8 +++---
 .../pci/isp/kernels/s3a/s3a_1.0/ia_css_s3a.host.c  | 12 ++++-----
 .../pci/isp/kernels/tnr/tnr_1.0/ia_css_tnr.host.c  |  6 ++---
 .../pci/isp/kernels/wb/wb_1.0/ia_css_wb.host.c     | 20 ++++++---------
 .../pci/isp/kernels/xnr/xnr_1.0/ia_css_xnr.host.c  |  2 +-
 .../pci/isp/kernels/ynr/ynr_1.0/ia_css_ynr.host.c  | 29 +++++++++++-----------
 drivers/staging/media/atomisp/pci/sh_css_frac.h    |  2 +-
 12 files changed, 63 insertions(+), 72 deletions(-)

diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/bh/bh_2/ia_css_bh.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/bh/bh_2/ia_css_bh.host.c
index b87eb1a21b21..557a1edc08cd 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/bh/bh_2/ia_css_bh.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/bh/bh_2/ia_css_bh.host.c
@@ -42,10 +42,10 @@ void ia_css_bh_encode(struct sh_css_isp_bh_params *to,
 	(void)size;
 	/* coefficients to calculate Y */
 	to->y_coef_r =
-	    uDIGIT_FITTING(from->ae_y_coef_r, 16, SH_CSS_AE_YCOEF_SHIFT);
+	    u_digit_fitting(from->ae_y_coef_r, 16, SH_CSS_AE_YCOEF_SHIFT);
 	to->y_coef_g =
-	    uDIGIT_FITTING(from->ae_y_coef_g, 16, SH_CSS_AE_YCOEF_SHIFT);
+	    u_digit_fitting(from->ae_y_coef_g, 16, SH_CSS_AE_YCOEF_SHIFT);
 	to->y_coef_b =
-	    uDIGIT_FITTING(from->ae_y_coef_b, 16, SH_CSS_AE_YCOEF_SHIFT);
+	    u_digit_fitting(from->ae_y_coef_b, 16, SH_CSS_AE_YCOEF_SHIFT);
 }
 
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/bnr/bnr_1.0/ia_css_bnr.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/bnr/bnr_1.0/ia_css_bnr.host.c
index 0c08077c741b..27e4b8fc8a3c 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/bnr/bnr_1.0/ia_css_bnr.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/bnr/bnr_1.0/ia_css_bnr.host.c
@@ -20,15 +20,15 @@ ia_css_bnr_encode(
 	(void)size;
 	/* BNR (Bayer Noise Reduction) */
 	to->threshold_low =
-	    uDIGIT_FITTING(from->direction, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(from->direction, 16, SH_CSS_BAYER_BITS);
 	to->threshold_width_log2 = uFRACTION_BITS_FITTING(8);
 	to->threshold_width =
 	    1 << to->threshold_width_log2;
 	to->gain_all =
-	    uDIGIT_FITTING(from->bnr_gain, 16, SH_CSS_BNR_GAIN_SHIFT);
+	    u_digit_fitting(from->bnr_gain, 16, SH_CSS_BNR_GAIN_SHIFT);
 	to->gain_dir =
-	    uDIGIT_FITTING(from->bnr_gain, 16, SH_CSS_BNR_GAIN_SHIFT);
-	to->clip = uDIGIT_FITTING(16384U, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(from->bnr_gain, 16, SH_CSS_BNR_GAIN_SHIFT);
+	to->clip = u_digit_fitting(16384U, 16, SH_CSS_BAYER_BITS);
 }
 
 void
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/de/de_1.0/ia_css_de.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/de/de_1.0/ia_css_de.host.c
index 52a07feb48ec..179b6b85193a 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/de/de_1.0/ia_css_de.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/de/de_1.0/ia_css_de.host.c
@@ -24,13 +24,11 @@ ia_css_de_encode(
 {
 	(void)size;
 	to->pixelnoise =
-	    uDIGIT_FITTING(from->pixelnoise, 16, SH_CSS_BAYER_BITS);
-	to->c1_coring_threshold =
-	    uDIGIT_FITTING(from->c1_coring_threshold, 16,
-			   SH_CSS_BAYER_BITS);
-	to->c2_coring_threshold =
-	    uDIGIT_FITTING(from->c2_coring_threshold, 16,
-			   SH_CSS_BAYER_BITS);
+		u_digit_fitting(from->pixelnoise, 16, SH_CSS_BAYER_BITS);
+	to->c1_coring_threshold = u_digit_fitting(from->c1_coring_threshold, 16,
+						  SH_CSS_BAYER_BITS);
+	to->c2_coring_threshold = u_digit_fitting(from->c2_coring_threshold, 16,
+						  SH_CSS_BAYER_BITS);
 }
 
 void
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/dp/dp_1.0/ia_css_dp.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/dp/dp_1.0/ia_css_dp.host.c
index 98144a1a9db4..1d605fd78eb1 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/dp/dp_1.0/ia_css_dp.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/dp/dp_1.0/ia_css_dp.host.c
@@ -49,26 +49,26 @@ ia_css_dp_encode(
 	to->threshold_single =
 	    SH_CSS_BAYER_MAXVAL;
 	to->threshold_2adjacent =
-	    uDIGIT_FITTING(from->threshold, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(from->threshold, 16, SH_CSS_BAYER_BITS);
 	to->gain =
-	    uDIGIT_FITTING(from->gain, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(from->gain, 8, SH_CSS_DP_GAIN_SHIFT);
 
 	to->coef_rr_gr =
-	    uDIGIT_FITTING(gain * gr / r, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * gr / r, 8, SH_CSS_DP_GAIN_SHIFT);
 	to->coef_rr_gb =
-	    uDIGIT_FITTING(gain * gb / r, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * gb / r, 8, SH_CSS_DP_GAIN_SHIFT);
 	to->coef_bb_gb =
-	    uDIGIT_FITTING(gain * gb / b, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * gb / b, 8, SH_CSS_DP_GAIN_SHIFT);
 	to->coef_bb_gr =
-	    uDIGIT_FITTING(gain * gr / b, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * gr / b, 8, SH_CSS_DP_GAIN_SHIFT);
 	to->coef_gr_rr =
-	    uDIGIT_FITTING(gain * r / gr, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * r / gr, 8, SH_CSS_DP_GAIN_SHIFT);
 	to->coef_gr_bb =
-	    uDIGIT_FITTING(gain * b / gr, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * b / gr, 8, SH_CSS_DP_GAIN_SHIFT);
 	to->coef_gb_bb =
-	    uDIGIT_FITTING(gain * b / gb, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * b / gb, 8, SH_CSS_DP_GAIN_SHIFT);
 	to->coef_gb_rr =
-	    uDIGIT_FITTING(gain * r / gb, 8, SH_CSS_DP_GAIN_SHIFT);
+	    u_digit_fitting(gain * r / gb, 8, SH_CSS_DP_GAIN_SHIFT);
 }
 
 void
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/gc/gc_1.0/ia_css_gc.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/gc/gc_1.0/ia_css_gc.host.c
index afef48ebd818..815a02236d12 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/gc/gc_1.0/ia_css_gc.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/gc/gc_1.0/ia_css_gc.host.c
@@ -32,12 +32,10 @@ ia_css_gc_encode(
     unsigned int size)
 {
 	(void)size;
-	to->gain_k1 =
-	    uDIGIT_FITTING((int)from->gain_k1, 16,
-			   IA_CSS_GAMMA_GAIN_K_SHIFT);
-	to->gain_k2 =
-	    uDIGIT_FITTING((int)from->gain_k2, 16,
-			   IA_CSS_GAMMA_GAIN_K_SHIFT);
+	to->gain_k1 = u_digit_fitting((int)from->gain_k1, 16,
+				      IA_CSS_GAMMA_GAIN_K_SHIFT);
+	to->gain_k2 = u_digit_fitting((int)from->gain_k2, 16,
+				      IA_CSS_GAMMA_GAIN_K_SHIFT);
 }
 
 void
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/ob/ob2/ia_css_ob2.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/ob/ob2/ia_css_ob2.host.c
index 5c9e56a0bd59..57bec4b6d1b6 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/ob/ob2/ia_css_ob2.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/ob/ob2/ia_css_ob2.host.c
@@ -29,10 +29,10 @@ ia_css_ob2_encode(
 	(void)size;
 
 	/* Blacklevels types are u0_16 */
-	to->blacklevel_gr = uDIGIT_FITTING(from->level_gr, 16, SH_CSS_BAYER_BITS);
-	to->blacklevel_r  = uDIGIT_FITTING(from->level_r,  16, SH_CSS_BAYER_BITS);
-	to->blacklevel_b  = uDIGIT_FITTING(from->level_b,  16, SH_CSS_BAYER_BITS);
-	to->blacklevel_gb = uDIGIT_FITTING(from->level_gb, 16, SH_CSS_BAYER_BITS);
+	to->blacklevel_gr = u_digit_fitting(from->level_gr, 16, SH_CSS_BAYER_BITS);
+	to->blacklevel_r  = u_digit_fitting(from->level_r,  16, SH_CSS_BAYER_BITS);
+	to->blacklevel_b  = u_digit_fitting(from->level_b,  16, SH_CSS_BAYER_BITS);
+	to->blacklevel_gb = u_digit_fitting(from->level_gb, 16, SH_CSS_BAYER_BITS);
 }
 
 #ifndef IA_CSS_NO_DEBUG
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/s3a/s3a_1.0/ia_css_s3a.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/s3a/s3a_1.0/ia_css_s3a.host.c
index 823a1b0c0991..b2537e82c361 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/s3a/s3a_1.0/ia_css_s3a.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/s3a/s3a_1.0/ia_css_s3a.host.c
@@ -43,11 +43,11 @@ ia_css_ae_encode(
 	(void)size;
 	/* coefficients to calculate Y */
 	to->y_coef_r =
-	    uDIGIT_FITTING(from->ae_y_coef_r, 16, SH_CSS_AE_YCOEF_SHIFT);
+	    u_digit_fitting(from->ae_y_coef_r, 16, SH_CSS_AE_YCOEF_SHIFT);
 	to->y_coef_g =
-	    uDIGIT_FITTING(from->ae_y_coef_g, 16, SH_CSS_AE_YCOEF_SHIFT);
+	    u_digit_fitting(from->ae_y_coef_g, 16, SH_CSS_AE_YCOEF_SHIFT);
 	to->y_coef_b =
-	    uDIGIT_FITTING(from->ae_y_coef_b, 16, SH_CSS_AE_YCOEF_SHIFT);
+	    u_digit_fitting(from->ae_y_coef_b, 16, SH_CSS_AE_YCOEF_SHIFT);
 }
 
 static void
@@ -59,11 +59,11 @@ ia_css_awb_encode(
 	(void)size;
 	/* AWB level gate */
 	to->lg_high_raw =
-	    uDIGIT_FITTING(from->awb_lg_high_raw, 16, s3a_raw_bit_depth);
+	    u_digit_fitting(from->awb_lg_high_raw, 16, s3a_raw_bit_depth);
 	to->lg_low =
-	    uDIGIT_FITTING(from->awb_lg_low, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(from->awb_lg_low, 16, SH_CSS_BAYER_BITS);
 	to->lg_high =
-	    uDIGIT_FITTING(from->awb_lg_high, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(from->awb_lg_high, 16, SH_CSS_BAYER_BITS);
 }
 
 static void
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/tnr/tnr_1.0/ia_css_tnr.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/tnr/tnr_1.0/ia_css_tnr.host.c
index 31b96d93c3cc..e6fffca3740d 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/tnr/tnr_1.0/ia_css_tnr.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/tnr/tnr_1.0/ia_css_tnr.host.c
@@ -29,11 +29,11 @@ ia_css_tnr_encode(
 {
 	(void)size;
 	to->coef =
-	    uDIGIT_FITTING(from->gain, 16, SH_CSS_TNR_COEF_SHIFT);
+	    u_digit_fitting(from->gain, 16, SH_CSS_TNR_COEF_SHIFT);
 	to->threshold_Y =
-	    uDIGIT_FITTING(from->threshold_y, 16, SH_CSS_ISP_YUV_BITS);
+	    u_digit_fitting(from->threshold_y, 16, SH_CSS_ISP_YUV_BITS);
 	to->threshold_C =
-	    uDIGIT_FITTING(from->threshold_uv, 16, SH_CSS_ISP_YUV_BITS);
+	    u_digit_fitting(from->threshold_uv, 16, SH_CSS_ISP_YUV_BITS);
 }
 
 void
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/wb/wb_1.0/ia_css_wb.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/wb/wb_1.0/ia_css_wb.host.c
index bc18bdaaaf0d..abb8202fea71 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/wb/wb_1.0/ia_css_wb.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/wb/wb_1.0/ia_css_wb.host.c
@@ -30,18 +30,14 @@ ia_css_wb_encode(
 	(void)size;
 	to->gain_shift =
 	    uISP_REG_BIT - from->integer_bits;
-	to->gain_gr =
-	    uDIGIT_FITTING(from->gr, 16 - from->integer_bits,
-			   to->gain_shift);
-	to->gain_r =
-	    uDIGIT_FITTING(from->r, 16 - from->integer_bits,
-			   to->gain_shift);
-	to->gain_b =
-	    uDIGIT_FITTING(from->b, 16 - from->integer_bits,
-			   to->gain_shift);
-	to->gain_gb =
-	    uDIGIT_FITTING(from->gb, 16 - from->integer_bits,
-			   to->gain_shift);
+	to->gain_gr = u_digit_fitting(from->gr, 16 - from->integer_bits,
+				      to->gain_shift);
+	to->gain_r = u_digit_fitting(from->r, 16 - from->integer_bits,
+				     to->gain_shift);
+	to->gain_b = u_digit_fitting(from->b, 16 - from->integer_bits,
+				     to->gain_shift);
+	to->gain_gb = u_digit_fitting(from->gb, 16 - from->integer_bits,
+				      to->gain_shift);
 }
 
 #ifndef IA_CSS_NO_DEBUG
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/xnr/xnr_1.0/ia_css_xnr.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/xnr/xnr_1.0/ia_css_xnr.host.c
index 9f9f3af9fb41..3fbdde442924 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/xnr/xnr_1.0/ia_css_xnr.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/xnr/xnr_1.0/ia_css_xnr.host.c
@@ -35,7 +35,7 @@ ia_css_xnr_encode(
 	(void)size;
 
 	to->threshold =
-	    (uint16_t)uDIGIT_FITTING(from->threshold, 16, SH_CSS_ISP_YUV_BITS);
+	    (uint16_t)u_digit_fitting(from->threshold, 16, SH_CSS_ISP_YUV_BITS);
 }
 
 void
diff --git a/drivers/staging/media/atomisp/pci/isp/kernels/ynr/ynr_1.0/ia_css_ynr.host.c b/drivers/staging/media/atomisp/pci/isp/kernels/ynr/ynr_1.0/ia_css_ynr.host.c
index d43a3539c6d4..fad652274957 100644
--- a/drivers/staging/media/atomisp/pci/isp/kernels/ynr/ynr_1.0/ia_css_ynr.host.c
+++ b/drivers/staging/media/atomisp/pci/isp/kernels/ynr/ynr_1.0/ia_css_ynr.host.c
@@ -35,15 +35,15 @@ ia_css_nr_encode(
 	(void)size;
 	/* YNR (Y Noise Reduction) */
 	to->threshold =
-	    uDIGIT_FITTING(8192U, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(8192U, 16, SH_CSS_BAYER_BITS);
 	to->gain_all =
-	    uDIGIT_FITTING(from->ynr_gain, 16, SH_CSS_YNR_GAIN_SHIFT);
+	    u_digit_fitting(from->ynr_gain, 16, SH_CSS_YNR_GAIN_SHIFT);
 	to->gain_dir =
-	    uDIGIT_FITTING(from->ynr_gain, 16, SH_CSS_YNR_GAIN_SHIFT);
+	    u_digit_fitting(from->ynr_gain, 16, SH_CSS_YNR_GAIN_SHIFT);
 	to->threshold_cb =
-	    uDIGIT_FITTING(from->threshold_cb, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(from->threshold_cb, 16, SH_CSS_BAYER_BITS);
 	to->threshold_cr =
-	    uDIGIT_FITTING(from->threshold_cr, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(from->threshold_cr, 16, SH_CSS_BAYER_BITS);
 }
 
 void
@@ -59,25 +59,24 @@ ia_css_yee_encode(
 	(void)size;
 	/* YEE (Y Edge Enhancement) */
 	to->dirthreshold_s =
-	    min((uDIGIT_FITTING(from->nr.direction, 16, SH_CSS_BAYER_BITS)
+	    min((u_digit_fitting(from->nr.direction, 16, SH_CSS_BAYER_BITS)
 		 << 1),
 		SH_CSS_BAYER_MAXVAL);
 	to->dirthreshold_g =
-	    min((uDIGIT_FITTING(from->nr.direction, 16, SH_CSS_BAYER_BITS)
+	    min((u_digit_fitting(from->nr.direction, 16, SH_CSS_BAYER_BITS)
 		 << 4),
 		SH_CSS_BAYER_MAXVAL);
 	to->dirthreshold_width_log2 =
 	    uFRACTION_BITS_FITTING(8);
 	to->dirthreshold_width =
 	    1 << to->dirthreshold_width_log2;
-	to->detailgain =
-	    uDIGIT_FITTING(from->ee.detail_gain, 11,
-			   SH_CSS_YEE_DETAIL_GAIN_SHIFT);
+	to->detailgain = u_digit_fitting(from->ee.detail_gain, 11,
+					 SH_CSS_YEE_DETAIL_GAIN_SHIFT);
 	to->coring_s =
-	    (uDIGIT_FITTING(56U, 16, SH_CSS_BAYER_BITS) *
+	    (u_digit_fitting(56U, 16, SH_CSS_BAYER_BITS) *
 	     from->ee.threshold) >> 8;
 	to->coring_g =
-	    (uDIGIT_FITTING(224U, 16, SH_CSS_BAYER_BITS) *
+	    (u_digit_fitting(224U, 16, SH_CSS_BAYER_BITS) *
 	     from->ee.threshold) >> 8;
 	/* 8; // *1.125 ->[s4.8] */
 	to->scale_plus_s =
@@ -92,12 +91,12 @@ ia_css_yee_encode(
 	to->scale_minus_g =
 	    (asiWk3) >> (11 - SH_CSS_YEE_SCALE_SHIFT);
 	to->clip_plus_s =
-	    uDIGIT_FITTING(32760U, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(32760U, 16, SH_CSS_BAYER_BITS);
 	to->clip_plus_g = 0;
 	to->clip_minus_s =
-	    uDIGIT_FITTING(504U, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(504U, 16, SH_CSS_BAYER_BITS);
 	to->clip_minus_g =
-	    uDIGIT_FITTING(32256U, 16, SH_CSS_BAYER_BITS);
+	    u_digit_fitting(32256U, 16, SH_CSS_BAYER_BITS);
 	to->Yclip = SH_CSS_BAYER_MAXVAL;
 }
 
diff --git a/drivers/staging/media/atomisp/pci/sh_css_frac.h b/drivers/staging/media/atomisp/pci/sh_css_frac.h
index c2cf244ac06e..0bcd6aa9f644 100644
--- a/drivers/staging/media/atomisp/pci/sh_css_frac.h
+++ b/drivers/staging/media/atomisp/pci/sh_css_frac.h
@@ -34,7 +34,7 @@ static inline int sDIGIT_FITTING(int v, int a, int b)
 	return clamp_t(int, v, sISP_VAL_MIN, sISP_VAL_MAX);
 }
 
-static inline unsigned int uDIGIT_FITTING(unsigned int v, int a, int b)
+static inline unsigned int u_digit_fitting(unsigned int v, int a, int b)
 {
 	int fit_shift = uFRACTION_BITS_FITTING(a) - b;
 

---
base-commit: 75ac49dbd67ae4054bc6e9ec7174b1fa9f0372b2
change-id: 20261217-kernel-fix-atomisp-u-digit-fitting-45ba770e1216

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

