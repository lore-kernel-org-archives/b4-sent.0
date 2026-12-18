From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:48:10 +0000
Subject: [PATCH 19/20] drm/meson: integrate VPU pipeline with planes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-19-f693ed1dc1d9@amlogic.com>
References: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
In-Reply-To: <20261218-meson-vpu-pipeline-v1-0-f693ed1dc1d9@amlogic.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kevin Hilman <khilman@baylibre.com>, 
 Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: dri-devel@lists.freedesktop.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ao Xu <ao.xu@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=45381;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=hYIWrm6nhiJFp/L09NuCdZyMny0s2Wm0tyhlAwYXNlY=;
 b=kqQsvO1XdHRd4F8jtVx3y/9EseP0AjpNslDdaV98aKZvwj7kVHOfKo9ctaAJqCYxYOedOiRaQ
 w07hzYEkoDyBCsqvtbTwxrFwK7QQQ/9c3+BNGancqKgTlEaE3OIGZ41
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Integrate the VPU pipeline framework into the DRM plane implementation.

Update plane state handling to pass plane configuration to the
corresponding VPU pipeline blocks.

Move hardware configuration and update handling from the legacy plane
and overlay paths into the pipeline framework.

Remove obsolete overlay code that is no longer required.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/meson_overlay.c | 738 +++-------------------------------
 drivers/gpu/drm/meson/meson_plane.c   | 458 ++++-----------------
 2 files changed, 138 insertions(+), 1058 deletions(-)

diff --git a/drivers/gpu/drm/meson/meson_overlay.c b/drivers/gpu/drm/meson/meson_overlay.c
index 8a13b4ee3332..dbcf2fae16df 100644
--- a/drivers/gpu/drm/meson/meson_overlay.c
+++ b/drivers/gpu/drm/meson/meson_overlay.c
@@ -22,141 +22,8 @@
 #include "meson_registers.h"
 #include "meson_viu.h"
 #include "meson_vpp.h"
-
-/* VD1_IF0_GEN_REG */
-#define VD_URGENT_CHROMA		BIT(28)
-#define VD_URGENT_LUMA			BIT(27)
-#define VD_HOLD_LINES(lines)		FIELD_PREP(GENMASK(24, 19), lines)
-#define VD_DEMUX_MODE_RGB		BIT(16)
-#define VD_BYTES_PER_PIXEL(val)		FIELD_PREP(GENMASK(15, 14), val)
-#define VD_CHRO_RPT_LASTL_CTRL		BIT(6)
-#define VD_LITTLE_ENDIAN		BIT(4)
-#define VD_SEPARATE_EN			BIT(1)
-#define VD_ENABLE			BIT(0)
-
-/* VD1_IF0_CANVAS0 */
-#define CANVAS_ADDR2(addr)		FIELD_PREP(GENMASK(23, 16), addr)
-#define CANVAS_ADDR1(addr)		FIELD_PREP(GENMASK(15, 8), addr)
-#define CANVAS_ADDR0(addr)		FIELD_PREP(GENMASK(7, 0), addr)
-
-/* VD1_IF0_LUMA_X0 VD1_IF0_CHROMA_X0 */
-#define VD_X_START(value)		FIELD_PREP(GENMASK(14, 0), value)
-#define VD_X_END(value)			FIELD_PREP(GENMASK(30, 16), value)
-
-/* VD1_IF0_LUMA_Y0 VD1_IF0_CHROMA_Y0 */
-#define VD_Y_START(value)		FIELD_PREP(GENMASK(12, 0), value)
-#define VD_Y_END(value)			FIELD_PREP(GENMASK(28, 16), value)
-
-/* VD1_IF0_GEN_REG2 */
-#define VD_COLOR_MAP(value)		FIELD_PREP(GENMASK(1, 0), value)
-
-/* VIU_VD1_FMT_CTRL */
-#define VD_HORZ_Y_C_RATIO(value)	FIELD_PREP(GENMASK(22, 21), value)
-#define VD_HORZ_FMT_EN			BIT(20)
-#define VD_VERT_RPT_LINE0		BIT(16)
-#define VD_VERT_INITIAL_PHASE(value)	FIELD_PREP(GENMASK(11, 8), value)
-#define VD_VERT_PHASE_STEP(value)	FIELD_PREP(GENMASK(7, 1), value)
-#define VD_VERT_FMT_EN			BIT(0)
-
-/* VPP_POSTBLEND_VD1_H_START_END */
-#define VD_H_END(value)			FIELD_PREP(GENMASK(11, 0), value)
-#define VD_H_START(value)		FIELD_PREP(GENMASK(27, 16), \
-						   ((value) & GENMASK(13, 0)))
-
-/* VPP_POSTBLEND_VD1_V_START_END */
-#define VD_V_END(value)			FIELD_PREP(GENMASK(11, 0), value)
-#define VD_V_START(value)		FIELD_PREP(GENMASK(27, 16), value)
-
-/* VPP_BLEND_VD2_V_START_END */
-#define VD2_V_END(value)		FIELD_PREP(GENMASK(11, 0), value)
-#define VD2_V_START(value)		FIELD_PREP(GENMASK(27, 16), value)
-
-/* VIU_VD1_FMT_W */
-#define VD_V_WIDTH(value)		FIELD_PREP(GENMASK(11, 0), value)
-#define VD_H_WIDTH(value)		FIELD_PREP(GENMASK(27, 16), value)
-
-/* VPP_HSC_REGION12_STARTP VPP_HSC_REGION34_STARTP */
-#define VD_REGION24_START(value)	FIELD_PREP(GENMASK(11, 0), value)
-#define VD_REGION13_END(value)		FIELD_PREP(GENMASK(27, 16), value)
-
-/* AFBC_ENABLE */
-#define AFBC_DEC_ENABLE			BIT(8)
-#define AFBC_FRM_START			BIT(0)
-
-/* AFBC_MODE */
-#define AFBC_HORZ_SKIP_UV(value)	FIELD_PREP(GENMASK(1, 0), value)
-#define AFBC_VERT_SKIP_UV(value)	FIELD_PREP(GENMASK(3, 2), value)
-#define AFBC_HORZ_SKIP_Y(value)		FIELD_PREP(GENMASK(5, 4), value)
-#define AFBC_VERT_SKIP_Y(value)		FIELD_PREP(GENMASK(7, 6), value)
-#define AFBC_COMPBITS_YUV(value)	FIELD_PREP(GENMASK(13, 8), value)
-#define AFBC_COMPBITS_8BIT		0
-#define AFBC_COMPBITS_10BIT		(2 | (2 << 2) | (2 << 4))
-#define AFBC_BURST_LEN(value)		FIELD_PREP(GENMASK(15, 14), value)
-#define AFBC_HOLD_LINE_NUM(value)	FIELD_PREP(GENMASK(22, 16), value)
-#define AFBC_MIF_URGENT(value)		FIELD_PREP(GENMASK(25, 24), value)
-#define AFBC_REV_MODE(value)		FIELD_PREP(GENMASK(27, 26), value)
-#define AFBC_BLK_MEM_MODE		BIT(28)
-#define AFBC_SCATTER_MODE		BIT(29)
-#define AFBC_SOFT_RESET			BIT(31)
-
-/* AFBC_SIZE_IN */
-#define AFBC_HSIZE_IN(value)		FIELD_PREP(GENMASK(28, 16), value)
-#define AFBC_VSIZE_IN(value)		FIELD_PREP(GENMASK(12, 0), value)
-
-/* AFBC_DEC_DEF_COLOR */
-#define AFBC_DEF_COLOR_Y(value)		FIELD_PREP(GENMASK(29, 20), value)
-#define AFBC_DEF_COLOR_U(value)		FIELD_PREP(GENMASK(19, 10), value)
-#define AFBC_DEF_COLOR_V(value)		FIELD_PREP(GENMASK(9, 0), value)
-
-/* AFBC_CONV_CTRL */
-#define AFBC_CONV_LBUF_LEN(value)	FIELD_PREP(GENMASK(11, 0), value)
-
-/* AFBC_LBUF_DEPTH */
-#define AFBC_DEC_LBUF_DEPTH(value)	FIELD_PREP(GENMASK(27, 16), value)
-#define AFBC_MIF_LBUF_DEPTH(value)	FIELD_PREP(GENMASK(11, 0), value)
-
-/* AFBC_OUT_XSCOPE/AFBC_SIZE_OUT */
-#define AFBC_HSIZE_OUT(value)		FIELD_PREP(GENMASK(28, 16), value)
-#define AFBC_VSIZE_OUT(value)		FIELD_PREP(GENMASK(12, 0), value)
-#define AFBC_OUT_HORZ_BGN(value)	FIELD_PREP(GENMASK(28, 16), value)
-#define AFBC_OUT_HORZ_END(value)	FIELD_PREP(GENMASK(12, 0), value)
-
-/* AFBC_OUT_YSCOPE */
-#define AFBC_OUT_VERT_BGN(value)	FIELD_PREP(GENMASK(28, 16), value)
-#define AFBC_OUT_VERT_END(value)	FIELD_PREP(GENMASK(12, 0), value)
-
-/* AFBC_VD_CFMT_CTRL */
-#define AFBC_HORZ_RPT_PIXEL0		BIT(23)
-#define AFBC_HORZ_Y_C_RATIO(value)	FIELD_PREP(GENMASK(22, 21), value)
-#define AFBC_HORZ_FMT_EN		BIT(20)
-#define AFBC_VERT_RPT_LINE0		BIT(16)
-#define AFBC_VERT_INITIAL_PHASE(value)	FIELD_PREP(GENMASK(11, 8), value)
-#define AFBC_VERT_PHASE_STEP(value)	FIELD_PREP(GENMASK(7, 1), value)
-#define AFBC_VERT_FMT_EN		BIT(0)
-
-/* AFBC_VD_CFMT_W */
-#define AFBC_VD_V_WIDTH(value)		FIELD_PREP(GENMASK(11, 0), value)
-#define AFBC_VD_H_WIDTH(value)		FIELD_PREP(GENMASK(27, 16), value)
-
-/* AFBC_MIF_HOR_SCOPE */
-#define AFBC_MIF_BLK_BGN_H(value)	FIELD_PREP(GENMASK(25, 16), value)
-#define AFBC_MIF_BLK_END_H(value)	FIELD_PREP(GENMASK(9, 0), value)
-
-/* AFBC_MIF_VER_SCOPE */
-#define AFBC_MIF_BLK_BGN_V(value)	FIELD_PREP(GENMASK(27, 16), value)
-#define AFBC_MIF_BLK_END_V(value)	FIELD_PREP(GENMASK(11, 0), value)
-
-/* AFBC_PIXEL_HOR_SCOPE */
-#define AFBC_DEC_PIXEL_BGN_H(value)	FIELD_PREP(GENMASK(28, 16), \
-						   ((value) & GENMASK(12, 0)))
-#define AFBC_DEC_PIXEL_END_H(value)	FIELD_PREP(GENMASK(12, 0), value)
-
-/* AFBC_PIXEL_VER_SCOPE */
-#define AFBC_DEC_PIXEL_BGN_V(value)	FIELD_PREP(GENMASK(28, 16), value)
-#define AFBC_DEC_PIXEL_END_V(value)	FIELD_PREP(GENMASK(12, 0), value)
-
-/* AFBC_VD_CFMT_H */
-#define AFBC_VD_HEIGHT(value)		FIELD_PREP(GENMASK(12, 0), value)
+#include "meson_crtc.h"
+#include "meson_pipeline.h"
 
 struct meson_overlay {
 	struct drm_plane base;
@@ -172,6 +39,9 @@ static int meson_overlay_atomic_check(struct drm_plane *plane,
 	struct drm_plane_state *new_plane_state = drm_atomic_get_new_plane_state(state,
 										 plane);
 	struct drm_crtc_state *crtc_state;
+	struct meson_crtc_state *meson_crtc_state;
+	struct meson_vpu_pipeline_state *pipe_st;
+	struct meson_vpu_plane_info *info;
 
 	if (!new_plane_state->crtc)
 		return 0;
@@ -181,6 +51,34 @@ static int meson_overlay_atomic_check(struct drm_plane *plane,
 	if (IS_ERR(crtc_state))
 		return PTR_ERR(crtc_state);
 
+	meson_crtc_state = to_meson_crtc_state(crtc_state);
+	pipe_st = &meson_crtc_state->pipe_st;
+	info = &pipe_st->plane_info[drm_plane_index(plane)];
+	info->fb = new_plane_state->fb;
+	info->enable = !!new_plane_state->fb;
+	if (new_plane_state->fb) {
+		info->fb_w = new_plane_state->fb->width;
+		info->fb_h = new_plane_state->fb->height;
+	}
+	info->dst_x = new_plane_state->crtc_x;
+	info->dst_y = new_plane_state->crtc_y;
+	info->dst_w = new_plane_state->crtc_w;
+	info->dst_h = new_plane_state->crtc_h;
+	info->src_x = new_plane_state->src_x;
+	info->src_y = new_plane_state->src_y;
+	info->src_w = new_plane_state->src_w;
+	info->src_h = new_plane_state->src_h;
+	info->mode_width = crtc_state->mode.hdisplay;
+	info->mode_height = crtc_state->mode.vdisplay;
+	info->global_alpha = new_plane_state->alpha >> 8;
+	info->pixel_blend = new_plane_state->pixel_blend_mode;
+	info->zorder = new_plane_state->zpos;
+
+	if (new_plane_state->fb) {
+		info->enable = true;
+		pipe_st->plane_mask |= BIT(drm_plane_index(plane));
+	}
+
 	return drm_atomic_helper_check_plane_state(new_plane_state,
 						   crtc_state,
 						   FRAC_16_16(1, 5),
@@ -188,564 +86,44 @@ static int meson_overlay_atomic_check(struct drm_plane *plane,
 						   true, true);
 }
 
-/* Takes a fixed 16.16 number and converts it to integer. */
-static inline int64_t fixed16_to_int(int64_t value)
-{
-	return value >> 16;
-}
-
-static const uint8_t skip_tab[6] = {
-	0x24, 0x04, 0x68, 0x48, 0x28, 0x08,
-};
-
-static void meson_overlay_get_vertical_phase(unsigned int ratio_y, int *phase,
-					     int *repeat, bool interlace)
-{
-	int offset_in = 0;
-	int offset_out = 0;
-	int repeat_skip = 0;
-
-	if (!interlace && ratio_y > (1 << 18))
-		offset_out = (1 * ratio_y) >> 10;
-
-	while ((offset_in + (4 << 8)) <= offset_out) {
-		repeat_skip++;
-		offset_in += 4 << 8;
-	}
-
-	*phase = (offset_out - offset_in) >> 2;
-
-	if (*phase > 0x100)
-		repeat_skip++;
-
-	*phase = *phase & 0xff;
-
-	if (repeat_skip > 5)
-		repeat_skip = 5;
-
-	*repeat = skip_tab[repeat_skip];
-}
-
-static void meson_overlay_setup_scaler_params(struct meson_drm *priv,
-					      struct drm_plane *plane,
-					      bool interlace_mode)
-{
-	struct drm_crtc_state *crtc_state = priv->crtc->state;
-	int video_top, video_left, video_width, video_height;
-	struct drm_plane_state *state = plane->state;
-	unsigned int vd_start_lines, vd_end_lines;
-	unsigned int hd_start_lines, hd_end_lines;
-	unsigned int crtc_height, crtc_width;
-	unsigned int vsc_startp, vsc_endp;
-	unsigned int hsc_startp, hsc_endp;
-	unsigned int crop_top, crop_left;
-	int vphase, vphase_repeat_skip;
-	unsigned int ratio_x, ratio_y;
-	int temp_height, temp_width;
-	unsigned int w_in, h_in;
-	int afbc_left, afbc_right;
-	int afbc_top_src, afbc_bottom_src;
-	int afbc_top, afbc_bottom;
-	int temp, start, end;
-
-	if (!crtc_state) {
-		DRM_ERROR("Invalid crtc_state\n");
-		return;
-	}
-
-	crtc_height = crtc_state->mode.vdisplay;
-	crtc_width = crtc_state->mode.hdisplay;
-
-	w_in = fixed16_to_int(state->src_w);
-	h_in = fixed16_to_int(state->src_h);
-	crop_top = fixed16_to_int(state->src_y);
-	crop_left = fixed16_to_int(state->src_x);
-
-	video_top = state->crtc_y;
-	video_left = state->crtc_x;
-	video_width = state->crtc_w;
-	video_height = state->crtc_h;
-
-	DRM_DEBUG("crtc_width %d crtc_height %d interlace %d\n",
-		  crtc_width, crtc_height, interlace_mode);
-	DRM_DEBUG("w_in %d h_in %d crop_top %d crop_left %d\n",
-		  w_in, h_in, crop_top, crop_left);
-	DRM_DEBUG("video top %d left %d width %d height %d\n",
-		  video_top, video_left, video_width, video_height);
-
-	ratio_x = (w_in << 18) / video_width;
-	ratio_y = (h_in << 18) / video_height;
-
-	if (ratio_x * video_width < (w_in << 18))
-		ratio_x++;
-
-	DRM_DEBUG("ratio x 0x%x y 0x%x\n", ratio_x, ratio_y);
-
-	meson_overlay_get_vertical_phase(ratio_y, &vphase, &vphase_repeat_skip,
-					 interlace_mode);
-
-	DRM_DEBUG("vphase 0x%x skip %d\n", vphase, vphase_repeat_skip);
-
-	/* Vertical */
-
-	start = video_top + video_height / 2 - ((h_in << 17) / ratio_y);
-	end = (h_in << 18) / ratio_y + start - 1;
-
-	if (video_top < 0 && start < 0)
-		vd_start_lines = (-(start) * ratio_y) >> 18;
-	else if (start < video_top)
-		vd_start_lines = ((video_top - start) * ratio_y) >> 18;
-	else
-		vd_start_lines = 0;
-
-	if (video_top < 0)
-		temp_height = min_t(unsigned int,
-				    video_top + video_height - 1,
-				    crtc_height - 1);
-	else
-		temp_height = min_t(unsigned int,
-				    video_top + video_height - 1,
-				    crtc_height - 1) - video_top + 1;
-
-	temp = vd_start_lines + (temp_height * ratio_y >> 18);
-	vd_end_lines = (temp <= (h_in - 1)) ? temp : (h_in - 1);
-
-	vd_start_lines += crop_left;
-	vd_end_lines += crop_left;
-
-	/*
-	 * TOFIX: Input frames are handled and scaled like progressive frames,
-	 * proper handling of interlaced field input frames need to be figured
-	 * out using the proper framebuffer flags set by userspace.
-	 */
-	if (interlace_mode) {
-		start >>= 1;
-		end >>= 1;
-	}
-
-	vsc_startp = max_t(int, start,
-			   max_t(int, 0, video_top));
-	vsc_endp = min_t(int, end,
-			 min_t(int, crtc_height - 1,
-			       video_top + video_height - 1));
-
-	DRM_DEBUG("vsc startp %d endp %d start_lines %d end_lines %d\n",
-		 vsc_startp, vsc_endp, vd_start_lines, vd_end_lines);
-
-	afbc_top = round_down(vd_start_lines, 4);
-	afbc_bottom = round_up(vd_end_lines + 1, 4);
-	afbc_top_src = 0;
-	afbc_bottom_src = round_up(h_in + 1, 4);
-
-	DRM_DEBUG("afbc top %d (src %d) bottom %d (src %d)\n",
-		  afbc_top, afbc_top_src, afbc_bottom, afbc_bottom_src);
-
-	/* Horizontal */
-
-	start = video_left + video_width / 2 - ((w_in << 17) / ratio_x);
-	end = (w_in << 18) / ratio_x + start - 1;
-
-	if (video_left < 0 && start < 0)
-		hd_start_lines = (-(start) * ratio_x) >> 18;
-	else if (start < video_left)
-		hd_start_lines = ((video_left - start) * ratio_x) >> 18;
-	else
-		hd_start_lines = 0;
-
-	if (video_left < 0)
-		temp_width = min_t(unsigned int,
-				   video_left + video_width - 1,
-				   crtc_width - 1);
-	else
-		temp_width = min_t(unsigned int,
-				   video_left + video_width - 1,
-				   crtc_width - 1) - video_left + 1;
-
-	temp = hd_start_lines + (temp_width * ratio_x >> 18);
-	hd_end_lines = (temp <= (w_in - 1)) ? temp : (w_in - 1);
-
-	priv->viu.vpp_line_in_length = hd_end_lines - hd_start_lines + 1;
-	hsc_startp = max_t(int, start, max_t(int, 0, video_left));
-	hsc_endp = min_t(int, end, min_t(int, crtc_width - 1,
-					 video_left + video_width - 1));
-
-	hd_start_lines += crop_top;
-	hd_end_lines += crop_top;
-
-	DRM_DEBUG("hsc startp %d endp %d start_lines %d end_lines %d\n",
-		 hsc_startp, hsc_endp, hd_start_lines, hd_end_lines);
-
-	if (hd_start_lines > 0 || (hd_end_lines < w_in)) {
-		afbc_left = 0;
-		afbc_right = round_up(w_in, 32);
-	} else {
-		afbc_left = round_down(hd_start_lines, 32);
-		afbc_right = round_up(hd_end_lines + 1, 32);
-	}
-
-	DRM_DEBUG("afbc left %d right %d\n", afbc_left, afbc_right);
-
-	priv->viu.vpp_vsc_start_phase_step = ratio_y << 6;
-
-	priv->viu.vpp_vsc_ini_phase = vphase << 8;
-	priv->viu.vpp_vsc_phase_ctrl = (1 << 13) | (4 << 8) |
-				       vphase_repeat_skip;
-
-	priv->viu.vd1_if0_luma_x0 = VD_X_START(hd_start_lines) |
-				    VD_X_END(hd_end_lines);
-	priv->viu.vd1_if0_chroma_x0 = VD_X_START(hd_start_lines >> 1) |
-				      VD_X_END(hd_end_lines >> 1);
-
-	priv->viu.viu_vd1_fmt_w =
-			VD_H_WIDTH(hd_end_lines - hd_start_lines + 1) |
-			VD_V_WIDTH(hd_end_lines/2 - hd_start_lines/2 + 1);
-
-	priv->viu.vd1_afbc_vd_cfmt_w =
-			AFBC_VD_H_WIDTH(afbc_right - afbc_left) |
-			AFBC_VD_V_WIDTH(afbc_right / 2 - afbc_left / 2);
-
-	priv->viu.vd1_afbc_vd_cfmt_h =
-			AFBC_VD_HEIGHT((afbc_bottom - afbc_top) / 2);
-
-	priv->viu.vd1_afbc_mif_hor_scope = AFBC_MIF_BLK_BGN_H(afbc_left / 32) |
-				AFBC_MIF_BLK_END_H((afbc_right / 32) - 1);
-
-	priv->viu.vd1_afbc_mif_ver_scope = AFBC_MIF_BLK_BGN_V(afbc_top / 4) |
-				AFBC_MIF_BLK_END_H((afbc_bottom / 4) - 1);
-
-	priv->viu.vd1_afbc_size_out =
-			AFBC_HSIZE_OUT(afbc_right - afbc_left) |
-			AFBC_VSIZE_OUT(afbc_bottom - afbc_top);
-
-	priv->viu.vd1_afbc_pixel_hor_scope =
-			AFBC_DEC_PIXEL_BGN_H(hd_start_lines - afbc_left) |
-			AFBC_DEC_PIXEL_END_H(hd_end_lines - afbc_left);
-
-	priv->viu.vd1_afbc_pixel_ver_scope =
-			AFBC_DEC_PIXEL_BGN_V(vd_start_lines - afbc_top) |
-			AFBC_DEC_PIXEL_END_V(vd_end_lines - afbc_top);
-
-	priv->viu.vd1_afbc_size_in =
-				AFBC_HSIZE_IN(afbc_right - afbc_left) |
-				AFBC_VSIZE_IN(afbc_bottom_src - afbc_top_src);
-
-	priv->viu.vd1_if0_luma_y0 = VD_Y_START(vd_start_lines) |
-				    VD_Y_END(vd_end_lines);
-
-	priv->viu.vd1_if0_chroma_y0 = VD_Y_START(vd_start_lines >> 1) |
-				      VD_Y_END(vd_end_lines >> 1);
-
-	priv->viu.vpp_pic_in_height = h_in;
-
-	priv->viu.vpp_postblend_vd1_h_start_end = VD_H_START(hsc_startp) |
-						  VD_H_END(hsc_endp);
-	priv->viu.vpp_blend_vd2_h_start_end = VD_H_START(hd_start_lines) |
-					      VD_H_END(hd_end_lines);
-	priv->viu.vpp_hsc_region12_startp = VD_REGION13_END(0) |
-					    VD_REGION24_START(hsc_startp);
-	priv->viu.vpp_hsc_region34_startp =
-				VD_REGION13_END(hsc_startp) |
-				VD_REGION24_START(hsc_endp - hsc_startp);
-	priv->viu.vpp_hsc_region4_endp = hsc_endp - hsc_startp;
-	priv->viu.vpp_hsc_start_phase_step = ratio_x << 6;
-	priv->viu.vpp_hsc_region1_phase_slope = 0;
-	priv->viu.vpp_hsc_region3_phase_slope = 0;
-	priv->viu.vpp_hsc_phase_ctrl = (1 << 21) | (4 << 16);
-
-	priv->viu.vpp_line_in_length = hd_end_lines - hd_start_lines + 1;
-	priv->viu.vpp_preblend_h_size = hd_end_lines - hd_start_lines + 1;
-
-	priv->viu.vpp_postblend_vd1_v_start_end = VD_V_START(vsc_startp) |
-						  VD_V_END(vsc_endp);
-	priv->viu.vpp_blend_vd2_v_start_end =
-				VD2_V_START((vd_end_lines + 1) >> 1) |
-				VD2_V_END(vd_end_lines);
-
-	priv->viu.vpp_vsc_region12_startp = 0;
-	priv->viu.vpp_vsc_region34_startp =
-				VD_REGION13_END(vsc_endp - vsc_startp) |
-				VD_REGION24_START(vsc_endp - vsc_startp);
-	priv->viu.vpp_vsc_region4_endp = vsc_endp - vsc_startp;
-	priv->viu.vpp_vsc_start_phase_step = ratio_y << 6;
-}
-
 static void meson_overlay_atomic_update(struct drm_plane *plane,
 					struct drm_atomic_commit *state)
 {
-	struct meson_overlay *meson_overlay = to_meson_overlay(plane);
-	struct drm_plane_state *new_state = drm_atomic_get_new_plane_state(state,
-									   plane);
-	struct drm_framebuffer *fb = new_state->fb;
-	struct meson_drm *priv = meson_overlay->priv;
-	struct drm_gem_dma_object *gem;
-	unsigned long flags;
-	bool interlace_mode;
-
-	DRM_DEBUG_DRIVER("\n");
-
-	interlace_mode = new_state->crtc->mode.flags & DRM_MODE_FLAG_INTERLACE;
-
-	spin_lock_irqsave(&priv->drm->event_lock, flags);
-
-	if ((fb->modifier & DRM_FORMAT_MOD_AMLOGIC_FBC(0, 0)) ==
-			    DRM_FORMAT_MOD_AMLOGIC_FBC(0, 0)) {
-		priv->viu.vd1_afbc = true;
-
-		priv->viu.vd1_afbc_mode = AFBC_MIF_URGENT(3) |
-					  AFBC_HOLD_LINE_NUM(8) |
-					  AFBC_BURST_LEN(2);
-
-		if (fb->modifier & DRM_FORMAT_MOD_AMLOGIC_FBC(0,
-						AMLOGIC_FBC_OPTION_MEM_SAVING))
-			priv->viu.vd1_afbc_mode |= AFBC_BLK_MEM_MODE;
-
-		if ((fb->modifier & __fourcc_mod_amlogic_layout_mask) ==
-				AMLOGIC_FBC_LAYOUT_SCATTER)
-			priv->viu.vd1_afbc_mode |= AFBC_SCATTER_MODE;
-
-		priv->viu.vd1_afbc_en = 0x1600 | AFBC_DEC_ENABLE;
-
-		priv->viu.vd1_afbc_conv_ctrl = AFBC_CONV_LBUF_LEN(256);
-
-		priv->viu.vd1_afbc_dec_def_color = AFBC_DEF_COLOR_Y(1023);
-
-		/* 420: horizontal / 2, vertical / 4 */
-		priv->viu.vd1_afbc_vd_cfmt_ctrl = AFBC_HORZ_RPT_PIXEL0 |
-						  AFBC_HORZ_Y_C_RATIO(1) |
-						  AFBC_HORZ_FMT_EN |
-						  AFBC_VERT_RPT_LINE0 |
-						  AFBC_VERT_INITIAL_PHASE(12) |
-						  AFBC_VERT_PHASE_STEP(8) |
-						  AFBC_VERT_FMT_EN;
-
-		switch (fb->format->format) {
-		/* AFBC Only formats */
-		case DRM_FORMAT_YUV420_10BIT:
-			priv->viu.vd1_afbc_mode |=
-				AFBC_COMPBITS_YUV(AFBC_COMPBITS_10BIT);
-			priv->viu.vd1_afbc_dec_def_color |=
-					AFBC_DEF_COLOR_U(512) |
-					AFBC_DEF_COLOR_V(512);
-			break;
-		case DRM_FORMAT_YUV420_8BIT:
-			priv->viu.vd1_afbc_dec_def_color |=
-					AFBC_DEF_COLOR_U(128) |
-					AFBC_DEF_COLOR_V(128);
-			break;
-		}
-
-		priv->viu.vd1_if0_gen_reg = 0;
-		priv->viu.vd1_if0_canvas0 = 0;
-		priv->viu.viu_vd1_fmt_ctrl = 0;
-	} else {
-		priv->viu.vd1_afbc = false;
-
-		priv->viu.vd1_if0_gen_reg = VD_URGENT_CHROMA |
-					    VD_URGENT_LUMA |
-					    VD_HOLD_LINES(9) |
-					    VD_CHRO_RPT_LASTL_CTRL |
-					    VD_ENABLE;
-	}
-
-	/* Setup scaler params */
-	meson_overlay_setup_scaler_params(priv, plane, interlace_mode);
-
-	priv->viu.vd1_if0_repeat_loop = 0;
-	priv->viu.vd1_if0_luma0_rpt_pat = interlace_mode ? 8 : 0;
-	priv->viu.vd1_if0_chroma0_rpt_pat = interlace_mode ? 8 : 0;
-	priv->viu.vd1_range_map_y = 0;
-	priv->viu.vd1_range_map_cb = 0;
-	priv->viu.vd1_range_map_cr = 0;
-
-	/* Default values for RGB888/YUV444 */
-	priv->viu.vd1_if0_gen_reg2 = 0;
-	priv->viu.viu_vd1_fmt_ctrl = 0;
-
-	/* None will match for AFBC Only formats */
-	switch (fb->format->format) {
-	/* TOFIX DRM_FORMAT_RGB888 should be supported */
-	case DRM_FORMAT_YUYV:
-		priv->viu.vd1_if0_gen_reg |= VD_BYTES_PER_PIXEL(1);
-		priv->viu.vd1_if0_canvas0 =
-					CANVAS_ADDR2(priv->canvas_id_vd1_0) |
-					CANVAS_ADDR1(priv->canvas_id_vd1_0) |
-					CANVAS_ADDR0(priv->canvas_id_vd1_0);
-		priv->viu.viu_vd1_fmt_ctrl = VD_HORZ_Y_C_RATIO(1) | /* /2 */
-					     VD_HORZ_FMT_EN |
-					     VD_VERT_RPT_LINE0 |
-					     VD_VERT_INITIAL_PHASE(12) |
-					     VD_VERT_PHASE_STEP(16) | /* /2 */
-					     VD_VERT_FMT_EN;
-		break;
-	case DRM_FORMAT_NV12:
-	case DRM_FORMAT_NV21:
-		priv->viu.vd1_if0_gen_reg |= VD_SEPARATE_EN;
-		priv->viu.vd1_if0_canvas0 =
-					CANVAS_ADDR2(priv->canvas_id_vd1_1) |
-					CANVAS_ADDR1(priv->canvas_id_vd1_1) |
-					CANVAS_ADDR0(priv->canvas_id_vd1_0);
-		if (fb->format->format == DRM_FORMAT_NV12)
-			priv->viu.vd1_if0_gen_reg2 = VD_COLOR_MAP(1);
-		else
-			priv->viu.vd1_if0_gen_reg2 = VD_COLOR_MAP(2);
-		priv->viu.viu_vd1_fmt_ctrl = VD_HORZ_Y_C_RATIO(1) | /* /2 */
-					     VD_HORZ_FMT_EN |
-					     VD_VERT_RPT_LINE0 |
-					     VD_VERT_INITIAL_PHASE(12) |
-					     VD_VERT_PHASE_STEP(8) | /* /4 */
-					     VD_VERT_FMT_EN;
-		break;
-	case DRM_FORMAT_YUV444:
-	case DRM_FORMAT_YUV422:
-	case DRM_FORMAT_YUV420:
-	case DRM_FORMAT_YUV411:
-	case DRM_FORMAT_YUV410:
-		priv->viu.vd1_if0_gen_reg |= VD_SEPARATE_EN;
-		priv->viu.vd1_if0_canvas0 =
-					CANVAS_ADDR2(priv->canvas_id_vd1_2) |
-					CANVAS_ADDR1(priv->canvas_id_vd1_1) |
-					CANVAS_ADDR0(priv->canvas_id_vd1_0);
-		switch (fb->format->format) {
-		case DRM_FORMAT_YUV422:
-			priv->viu.viu_vd1_fmt_ctrl =
-					VD_HORZ_Y_C_RATIO(1) | /* /2 */
-					VD_HORZ_FMT_EN |
-					VD_VERT_RPT_LINE0 |
-					VD_VERT_INITIAL_PHASE(12) |
-					VD_VERT_PHASE_STEP(16) | /* /2 */
-					VD_VERT_FMT_EN;
-			break;
-		case DRM_FORMAT_YUV420:
-			priv->viu.viu_vd1_fmt_ctrl =
-					VD_HORZ_Y_C_RATIO(1) | /* /2 */
-					VD_HORZ_FMT_EN |
-					VD_VERT_RPT_LINE0 |
-					VD_VERT_INITIAL_PHASE(12) |
-					VD_VERT_PHASE_STEP(8) | /* /4 */
-					VD_VERT_FMT_EN;
-			break;
-		case DRM_FORMAT_YUV411:
-			priv->viu.viu_vd1_fmt_ctrl =
-					VD_HORZ_Y_C_RATIO(2) | /* /4 */
-					VD_HORZ_FMT_EN |
-					VD_VERT_RPT_LINE0 |
-					VD_VERT_INITIAL_PHASE(12) |
-					VD_VERT_PHASE_STEP(16) | /* /2 */
-					VD_VERT_FMT_EN;
-			break;
-		case DRM_FORMAT_YUV410:
-			priv->viu.viu_vd1_fmt_ctrl =
-					VD_HORZ_Y_C_RATIO(2) | /* /4 */
-					VD_HORZ_FMT_EN |
-					VD_VERT_RPT_LINE0 |
-					VD_VERT_INITIAL_PHASE(12) |
-					VD_VERT_PHASE_STEP(8) | /* /4 */
-					VD_VERT_FMT_EN;
-			break;
-		}
-		break;
-	}
-
-	/* Update Canvas with buffer address */
-	priv->viu.vd1_planes = fb->format->num_planes;
-
-	switch (priv->viu.vd1_planes) {
-	case 3:
-		gem = drm_fb_dma_get_gem_obj(fb, 2);
-		priv->viu.vd1_addr2 = gem->dma_addr + fb->offsets[2];
-		priv->viu.vd1_stride2 = fb->pitches[2];
-		priv->viu.vd1_height2 =
-			drm_format_info_plane_height(fb->format,
-						fb->height, 2);
-		DRM_DEBUG("plane 2 addr 0x%x stride %d height %d\n",
-			 priv->viu.vd1_addr2,
-			 priv->viu.vd1_stride2,
-			 priv->viu.vd1_height2);
-		fallthrough;
-	case 2:
-		gem = drm_fb_dma_get_gem_obj(fb, 1);
-		priv->viu.vd1_addr1 = gem->dma_addr + fb->offsets[1];
-		priv->viu.vd1_stride1 = fb->pitches[1];
-		priv->viu.vd1_height1 =
-			drm_format_info_plane_height(fb->format,
-						fb->height, 1);
-		DRM_DEBUG("plane 1 addr 0x%x stride %d height %d\n",
-			 priv->viu.vd1_addr1,
-			 priv->viu.vd1_stride1,
-			 priv->viu.vd1_height1);
-		fallthrough;
-	case 1:
-		gem = drm_fb_dma_get_gem_obj(fb, 0);
-		priv->viu.vd1_addr0 = gem->dma_addr + fb->offsets[0];
-		priv->viu.vd1_stride0 = fb->pitches[0];
-		priv->viu.vd1_height0 =
-			drm_format_info_plane_height(fb->format,
-						     fb->height, 0);
-		DRM_DEBUG("plane 0 addr 0x%x stride %d height %d\n",
-			 priv->viu.vd1_addr0,
-			 priv->viu.vd1_stride0,
-			 priv->viu.vd1_height0);
-	}
-
-	if (priv->viu.vd1_afbc) {
-		if (priv->viu.vd1_afbc_mode & AFBC_SCATTER_MODE) {
-			/*
-			 * In Scatter mode, the header contains the physical
-			 * body content layout, thus the body content
-			 * size isn't needed.
-			 */
-			priv->viu.vd1_afbc_head_addr = priv->viu.vd1_addr0 >> 4;
-			priv->viu.vd1_afbc_body_addr = 0;
-		} else {
-			/* Default mode is 4k per superblock */
-			unsigned long block_size = 4096;
-			unsigned long body_size;
-
-			/* 8bit mem saving mode is 3072bytes per superblock */
-			if (priv->viu.vd1_afbc_mode & AFBC_BLK_MEM_MODE)
-				block_size = 3072;
-
-			body_size = (ALIGN(priv->viu.vd1_stride0, 64) / 64) *
-				    (ALIGN(priv->viu.vd1_height0, 32) / 32) *
-				    block_size;
-
-			priv->viu.vd1_afbc_body_addr = priv->viu.vd1_addr0 >> 4;
-			/* Header is after body content */
-			priv->viu.vd1_afbc_head_addr = (priv->viu.vd1_addr0 +
-							body_size) >> 4;
-		}
-	}
+	struct drm_plane_state *new_state;
+	struct drm_crtc_state *crtc_state;
+	struct meson_crtc_state *meson_crtc_state;
 
-	priv->viu.vd1_enabled = true;
+	new_state = drm_atomic_get_new_plane_state(state, plane);
+	if (!new_state || !new_state->crtc)
+		return;
 
-	spin_unlock_irqrestore(&priv->drm->event_lock, flags);
+	crtc_state = drm_atomic_get_new_crtc_state(state, new_state->crtc);
+	if (!crtc_state)
+		return;
 
-	DRM_DEBUG_DRIVER("\n");
+	meson_crtc_state = to_meson_crtc_state(crtc_state);
+	meson_vpu_pipeline_plane_update(&meson_crtc_state->pipe_st,
+					drm_plane_index(plane));
 }
 
 static void meson_overlay_atomic_disable(struct drm_plane *plane,
 				       struct drm_atomic_commit *state)
 {
-	struct meson_overlay *meson_overlay = to_meson_overlay(plane);
-	struct meson_drm *priv = meson_overlay->priv;
-	unsigned long flags;
+	struct drm_plane_state *old_state;
+	struct drm_crtc_state *crtc_state;
+	struct meson_crtc_state *meson_crtc_state;
 
-	DRM_DEBUG_DRIVER("\n");
+	old_state = drm_atomic_get_old_plane_state(state, plane);
+	if (!old_state || !old_state->crtc)
+		return;
+
+	crtc_state = drm_atomic_get_new_crtc_state(state, old_state->crtc);
+	if (!crtc_state)
+		return;
 
-	spin_lock_irqsave(&priv->drm->event_lock, flags);
-	priv->viu.vd1_enabled = false;
-	priv->viu.vd1_commit = false;
-
-	/* Disable VD1 */
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		writel_relaxed(0, priv->io_base + _REG(VD1_BLEND_SRC_CTRL));
-		writel_relaxed(0, priv->io_base + _REG(VD2_BLEND_SRC_CTRL));
-		writel_relaxed(0, priv->io_base + _REG(VD1_IF0_GEN_REG + 0x17b0));
-		writel_relaxed(0, priv->io_base + _REG(VD2_IF0_GEN_REG + 0x17b0));
-	} else
-		writel_bits_relaxed(VPP_VD1_POSTBLEND | VPP_VD1_PREBLEND, 0,
-				    priv->io_base + _REG(VPP_MISC));
-	spin_unlock_irqrestore(&priv->drm->event_lock, flags);
+	meson_crtc_state = to_meson_crtc_state(crtc_state);
+	meson_vpu_pipeline_plane_disable(&meson_crtc_state->pipe_st,
+					 drm_plane_index(plane));
 }
 
 static const struct drm_plane_helper_funcs meson_overlay_helper_funcs = {
diff --git a/drivers/gpu/drm/meson/meson_plane.c b/drivers/gpu/drm/meson/meson_plane.c
index e9f3ff3755fb..be4371ed8820 100644
--- a/drivers/gpu/drm/meson/meson_plane.c
+++ b/drivers/gpu/drm/meson/meson_plane.c
@@ -25,45 +25,10 @@
 #include <drm/drm_print.h>
 
 #include "meson_plane.h"
+#include "meson_crtc.h"
 #include "meson_registers.h"
 #include "meson_viu.h"
-#include "meson_osd_afbcd.h"
-
-/* OSD_SCI_WH_M1 */
-#define SCI_WH_M1_W(w)			FIELD_PREP(GENMASK(28, 16), w)
-#define SCI_WH_M1_H(h)			FIELD_PREP(GENMASK(12, 0), h)
-
-/* OSD_SCO_H_START_END */
-/* OSD_SCO_V_START_END */
-#define SCO_HV_START(start)		FIELD_PREP(GENMASK(27, 16), start)
-#define SCO_HV_END(end)			FIELD_PREP(GENMASK(11, 0), end)
-
-/* OSD_SC_CTRL0 */
-#define SC_CTRL0_PATH_EN		BIT(3)
-#define SC_CTRL0_SEL_OSD1		BIT(2)
-
-/* OSD_VSC_CTRL0 */
-#define VSC_BANK_LEN(value)		FIELD_PREP(GENMASK(2, 0), value)
-#define VSC_TOP_INI_RCV_NUM(value)	FIELD_PREP(GENMASK(6, 3), value)
-#define VSC_TOP_RPT_L0_NUM(value)	FIELD_PREP(GENMASK(9, 8), value)
-#define VSC_BOT_INI_RCV_NUM(value)	FIELD_PREP(GENMASK(14, 11), value)
-#define VSC_BOT_RPT_L0_NUM(value)	FIELD_PREP(GENMASK(17, 16), value)
-#define VSC_PROG_INTERLACE		BIT(23)
-#define VSC_VERTICAL_SCALER_EN		BIT(24)
-
-/* OSD_VSC_INI_PHASE */
-#define VSC_INI_PHASE_BOT(bottom)	FIELD_PREP(GENMASK(31, 16), bottom)
-#define VSC_INI_PHASE_TOP(top)		FIELD_PREP(GENMASK(15, 0), top)
-
-/* OSD_HSC_CTRL0 */
-#define HSC_BANK_LENGTH(value)		FIELD_PREP(GENMASK(2, 0), value)
-#define HSC_INI_RCV_NUM0(value)		FIELD_PREP(GENMASK(6, 3), value)
-#define HSC_RPT_P0_NUM0(value)		FIELD_PREP(GENMASK(9, 8), value)
-#define HSC_HORIZ_SCALER_EN		BIT(22)
-
-/* VPP_OSD_VSC_PHASE_STEP */
-/* VPP_OSD_HSC_PHASE_STEP */
-#define SC_PHASE_STEP(value)		FIELD_PREP(GENMASK(27, 0), value)
+#include "meson_pipeline.h"
 
 struct meson_plane {
 	struct drm_plane base;
@@ -75,6 +40,12 @@ struct meson_plane {
 
 #define FRAC_16_16(mult, div)    (((mult) << 16) / (div))
 
+#define MESON_MOD_AFBC_VALID_BITS (AFBC_FORMAT_MOD_BLOCK_SIZE_16x16 |   \
+				   AFBC_FORMAT_MOD_BLOCK_SIZE_32x8 |    \
+				   AFBC_FORMAT_MOD_YTR |                \
+				   AFBC_FORMAT_MOD_SPARSE |             \
+				   AFBC_FORMAT_MOD_SPLIT)
+
 static int meson_plane_atomic_check(struct drm_plane *plane,
 				    struct drm_atomic_commit *state)
 {
@@ -82,8 +53,11 @@ static int meson_plane_atomic_check(struct drm_plane *plane,
 										 plane);
 	struct meson_plane *meson_plane = to_meson_plane(plane);
 	struct drm_framebuffer *fb = new_plane_state->fb;
-	struct drm_gem_dma_object *gem;
 	struct drm_crtc_state *crtc_state;
+	struct meson_crtc_state *meson_crtc_state;
+	struct meson_vpu_pipeline_state *pipe_st;
+	struct meson_vpu_plane_info *info;
+	struct drm_gem_dma_object *gem;
 	u32 alignment = 8;
 	int ret;
 
@@ -95,6 +69,38 @@ static int meson_plane_atomic_check(struct drm_plane *plane,
 	if (IS_ERR(crtc_state))
 		return PTR_ERR(crtc_state);
 
+	meson_crtc_state = to_meson_crtc_state(crtc_state);
+	pipe_st = &meson_crtc_state->pipe_st;
+	info = &pipe_st->plane_info[drm_plane_index(plane)];
+	info->fb = new_plane_state->fb;
+	info->enable = !!new_plane_state->fb;
+	if (new_plane_state->fb) {
+		info->fb_w = new_plane_state->fb->width;
+		info->fb_h = new_plane_state->fb->height;
+	}
+	info->dst_x = new_plane_state->crtc_x;
+	info->dst_y = new_plane_state->crtc_y;
+	info->dst_w = new_plane_state->crtc_w;
+	info->dst_h = new_plane_state->crtc_h;
+	info->src_x = new_plane_state->src_x >> 16;
+	info->src_y = new_plane_state->src_y >> 16;
+	info->src_w = new_plane_state->src_w >> 16;
+	info->src_h = new_plane_state->src_h >> 16;
+	info->mode_width = crtc_state->mode.hdisplay;
+	info->mode_height = crtc_state->mode.vdisplay;
+	info->global_alpha = new_plane_state->alpha >> 8;
+	info->pixel_blend = new_plane_state->pixel_blend_mode;
+	info->zorder = new_plane_state->zpos;
+
+	if (new_plane_state->fb) {
+		gem = drm_fb_dma_get_gem_obj(new_plane_state->fb, 0);
+		if (!gem)
+			return -EINVAL;
+		info->phy_addr = gem->dma_addr;
+		info->enable = true;
+		pipe_st->plane_mask |= BIT(drm_plane_index(plane));
+	}
+
 	if (meson_plane->index &&
 	    crtc_state->adjusted_mode.flags & DRM_MODE_FLAG_INTERLACE)
 		return -EINVAL;
@@ -133,359 +139,44 @@ static int meson_plane_atomic_check(struct drm_plane *plane,
 	return 0;
 }
 
-#define MESON_MOD_AFBC_VALID_BITS (AFBC_FORMAT_MOD_BLOCK_SIZE_16x16 |	\
-				   AFBC_FORMAT_MOD_BLOCK_SIZE_32x8 |	\
-				   AFBC_FORMAT_MOD_YTR |		\
-				   AFBC_FORMAT_MOD_SPARSE |		\
-				   AFBC_FORMAT_MOD_SPLIT)
-
-/* Takes a fixed 16.16 number and converts it to integer. */
-static inline int64_t fixed16_to_int(int64_t value)
-{
-	return value >> 16;
-}
-
-static u32 meson_g12a_afbcd_line_stride(struct meson_drm *priv)
-{
-	u32 line_stride = 0;
-
-	switch (priv->afbcd.format) {
-	case DRM_FORMAT_RGB565:
-		line_stride = ((priv->viu.osd[0].width << 4) + 127) >> 7;
-		break;
-	case DRM_FORMAT_RGB888:
-	case DRM_FORMAT_XRGB8888:
-	case DRM_FORMAT_ARGB8888:
-	case DRM_FORMAT_XBGR8888:
-	case DRM_FORMAT_ABGR8888:
-		line_stride = ((priv->viu.osd[0].width << 5) + 127) >> 7;
-		break;
-	}
-
-	return ((line_stride + 1) >> 1) << 1;
-}
-
-static void meson_plane_setup_scaler(struct meson_drm *priv,
-				     struct drm_plane_state *new_state,
-				     struct drm_rect *dest)
-{
-	int vsc_ini_rcv_num, vsc_ini_rpt_p0_num;
-	int vsc_bot_rcv_num, vsc_bot_rpt_p0_num;
-	int hsc_ini_rcv_num, hsc_ini_rpt_p0_num;
-	int hf_phase_step, vf_phase_step;
-	int src_w, src_h, dst_w, dst_h;
-	int bot_ini_phase;
-	int hf_bank_len;
-	int vf_bank_len;
-
-	/* Default scaler parameters */
-	vsc_bot_rcv_num = 0;
-	vsc_bot_rpt_p0_num = 0;
-	hf_bank_len = 4;
-	vf_bank_len = 4;
-
-	if (new_state->crtc->mode.flags & DRM_MODE_FLAG_INTERLACE) {
-		vsc_bot_rcv_num = 6;
-		vsc_bot_rpt_p0_num = 2;
-	}
-
-	hsc_ini_rcv_num = hf_bank_len;
-	vsc_ini_rcv_num = vf_bank_len;
-	hsc_ini_rpt_p0_num = (hf_bank_len / 2) - 1;
-	vsc_ini_rpt_p0_num = (vf_bank_len / 2) - 1;
-
-	src_w = fixed16_to_int(new_state->src_w);
-	src_h = fixed16_to_int(new_state->src_h);
-	dst_w = new_state->crtc_w;
-	dst_h = new_state->crtc_h;
-
-	/*
-	 * When the output is interlaced, the OSD must switch between
-	 * each field using the INTERLACE_SEL_ODD (0) of VIU_OSD1_BLK0_CFG_W0
-	 * at each vsync.
-	 * But the vertical scaler can provide such funtionnality if
-	 * is configured for 2:1 scaling with interlace options enabled.
-	 */
-	if (new_state->crtc->mode.flags & DRM_MODE_FLAG_INTERLACE) {
-		dest->y1 /= 2;
-		dest->y2 /= 2;
-		dst_h /= 2;
-	}
-
-	hf_phase_step = ((src_w << 18) / dst_w) << 6;
-	vf_phase_step = (src_h << 20) / dst_h;
-
-	if (new_state->crtc->mode.flags & DRM_MODE_FLAG_INTERLACE)
-		bot_ini_phase = ((vf_phase_step / 2) >> 4);
-	else
-		bot_ini_phase = 0;
-
-	vf_phase_step = (vf_phase_step << 4);
-
-	/* In interlaced mode, scaler is always active */
-	if (src_h != dst_h || src_w != dst_w) {
-		priv->viu.osd_sc_i_wh_m1 = SCI_WH_M1_W(src_w - 1) |
-					   SCI_WH_M1_H(src_h - 1);
-		priv->viu.osd_sc_o_h_start_end = SCO_HV_START(dest->x1) |
-						 SCO_HV_END(dest->x2 - 1);
-		priv->viu.osd_sc_o_v_start_end = SCO_HV_START(dest->y1) |
-						 SCO_HV_END(dest->y2 - 1);
-		/* Enable OSD Scaler */
-		priv->viu.osd_sc_ctrl0 = SC_CTRL0_PATH_EN | SC_CTRL0_SEL_OSD1;
-	} else {
-		priv->viu.osd_sc_i_wh_m1 = 0;
-		priv->viu.osd_sc_o_h_start_end = 0;
-		priv->viu.osd_sc_o_v_start_end = 0;
-		priv->viu.osd_sc_ctrl0 = 0;
-	}
-
-	/* In interlaced mode, vertical scaler is always active */
-	if (src_h != dst_h) {
-		priv->viu.osd_sc_v_ctrl0 =
-					VSC_BANK_LEN(vf_bank_len) |
-					VSC_TOP_INI_RCV_NUM(vsc_ini_rcv_num) |
-					VSC_TOP_RPT_L0_NUM(vsc_ini_rpt_p0_num) |
-					VSC_VERTICAL_SCALER_EN;
-
-		if (new_state->crtc->mode.flags & DRM_MODE_FLAG_INTERLACE)
-			priv->viu.osd_sc_v_ctrl0 |=
-					VSC_BOT_INI_RCV_NUM(vsc_bot_rcv_num) |
-					VSC_BOT_RPT_L0_NUM(vsc_bot_rpt_p0_num) |
-					VSC_PROG_INTERLACE;
-
-		priv->viu.osd_sc_v_phase_step = SC_PHASE_STEP(vf_phase_step);
-		priv->viu.osd_sc_v_ini_phase = VSC_INI_PHASE_BOT(bot_ini_phase);
-	} else {
-		priv->viu.osd_sc_v_ctrl0 = 0;
-		priv->viu.osd_sc_v_phase_step = 0;
-		priv->viu.osd_sc_v_ini_phase = 0;
-	}
-
-	/* Horizontal scaler is only used if width does not match */
-	if (src_w != dst_w) {
-		priv->viu.osd_sc_h_ctrl0 =
-					HSC_BANK_LENGTH(hf_bank_len) |
-					HSC_INI_RCV_NUM0(hsc_ini_rcv_num) |
-					HSC_RPT_P0_NUM0(hsc_ini_rpt_p0_num) |
-					HSC_HORIZ_SCALER_EN;
-		priv->viu.osd_sc_h_phase_step = SC_PHASE_STEP(hf_phase_step);
-		priv->viu.osd_sc_h_ini_phase = 0;
-	} else {
-		priv->viu.osd_sc_h_ctrl0 = 0;
-		priv->viu.osd_sc_h_phase_step = 0;
-		priv->viu.osd_sc_h_ini_phase = 0;
-	}
-}
-
 static void meson_plane_atomic_update(struct drm_plane *plane,
 				      struct drm_atomic_commit *state)
 {
-	struct meson_plane *meson_plane = to_meson_plane(plane);
-	struct drm_plane_state *new_state = drm_atomic_get_new_plane_state(state,
-									   plane);
-	struct drm_rect dest = drm_plane_state_dest(new_state);
-	struct meson_drm *priv = meson_plane->priv;
-	struct drm_framebuffer *fb = new_state->fb;
-	struct drm_gem_dma_object *gem;
-	unsigned long flags;
-	unsigned int index = meson_plane->index;
-	struct meson_osd_state *osd = &priv->viu.osd[index];
-	bool afbcd = false;
-
-	/*
-	 * Update Coordinates
-	 * Update Formats
-	 * Update Buffer
-	 * Enable Plane
-	 */
-	spin_lock_irqsave(&priv->drm->event_lock, flags);
+	struct drm_plane_state *new_state;
+	struct drm_crtc_state *crtc_state;
+	struct meson_crtc_state *meson_crtc_state;
 
-	if (index && !new_state->visible) {
-		osd->enabled = false;
-		spin_unlock_irqrestore(&priv->drm->event_lock, flags);
+	new_state = drm_atomic_get_new_plane_state(state, plane);
+	if (!new_state || !new_state->crtc)
 		return;
-	}
 
-	if (index) {
-		dest = new_state->dst;
-	} else {
-		/* Only OSD1 has an AFBC decoder in this pipeline. */
-		if ((meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		     meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) &&
-		    drm_is_afbc(fb->modifier))
-			afbcd = true;
-		priv->viu.osd1_afbcd = afbcd;
-	}
-
-	/* Enable OSD and BLK0. */
-	osd->ctrl_stat = OSD_ENABLE | OSD_BLK0_ENABLE |
-		((index ? DIV_ROUND_CLOSEST(new_state->alpha * 256, 0xffff) :
-		  0x100) << OSD_GLOBAL_ALPHA_SHIFT);
-
-	osd->ctrl_stat2 = readl(priv->io_base +
-					  _REG(index ? VIU_OSD2_CTRL_STAT2 : VIU_OSD1_CTRL_STAT2));
-
-	/* Set up BLK0 to point to the right canvas */
-	osd->blk0_cfg[0] = priv->canvas_id_osd[index] << OSD_CANVAS_SEL;
-
-	if (afbcd) {
-		if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-			/* This is the internal decoding memory address */
-			priv->viu.osd1_blk1_cfg4 = MESON_G12A_AFBCD_OUT_ADDR;
-			osd->blk0_cfg[0] |= OSD_ENDIANNESS_BE;
-			osd->ctrl_stat2 |= OSD_PENDING_STAT_CLEAN;
-			osd->ctrl_stat |= VIU_OSD1_CFG_SYN_EN;
-		}
-
-		if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM)) {
-			osd->blk0_cfg[0] |= OSD_ENDIANNESS_LE;
-			osd->ctrl_stat2 |= OSD_DPATH_MALI_AFBCD;
-		}
-	} else {
-		osd->blk0_cfg[0] |= OSD_ENDIANNESS_LE;
-
-		if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM))
-			osd->ctrl_stat2 &= ~OSD_DPATH_MALI_AFBCD;
-	}
-
-	/* On GXBB, Use the old non-HDR RGB2YUV converter */
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXBB))
-		osd->blk0_cfg[0] |= OSD_OUTPUT_COLOR_RGB;
-
-	if (afbcd &&
-	    meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		osd->blk0_cfg[0] |= OSD_MALI_SRC_EN |
-			priv->afbcd.ops->fmt_to_blk_mode(fb->modifier,
-							  fb->format->format);
-	} else {
-		switch (fb->format->format) {
-		case DRM_FORMAT_XRGB8888:
-		case DRM_FORMAT_ARGB8888:
-			osd->blk0_cfg[0] |= OSD_BLK_MODE_32 |
-						OSD_COLOR_MATRIX_32_ARGB;
-			break;
-		case DRM_FORMAT_XBGR8888:
-		case DRM_FORMAT_ABGR8888:
-			osd->blk0_cfg[0] |= OSD_BLK_MODE_32 |
-						OSD_COLOR_MATRIX_32_ABGR;
-			break;
-		case DRM_FORMAT_RGB888:
-			osd->blk0_cfg[0] |= OSD_BLK_MODE_24 |
-						OSD_COLOR_MATRIX_24_RGB;
-			break;
-		case DRM_FORMAT_RGB565:
-			osd->blk0_cfg[0] |= OSD_BLK_MODE_16 |
-						OSD_COLOR_MATRIX_16_RGB565;
-			break;
-		}
-	}
-
-	if (!fb->format->has_alpha ||
-	    new_state->pixel_blend_mode == DRM_MODE_BLEND_PIXEL_NONE)
-		/* Ignore the pixel's alpha */
-		osd->ctrl_stat2 |= OSD_REPLACE_EN;
-	else
-		/* Use the pixel's alpha */
-		osd->ctrl_stat2 &= ~OSD_REPLACE_EN;
-
-	if (index) {
-		/* The RGB-to-YUV CSC requires straight RGB components. */
-		osd->alpha_div = fb->format->has_alpha &&
-			new_state->pixel_blend_mode == DRM_MODE_BLEND_PREMULTI;
-	}
-
-	if (!index)
-		meson_plane_setup_scaler(priv, new_state, &dest);
-
-	/*
-	 * The format of these registers is (x2 << 16 | x1),
-	 * where x2 is exclusive.
-	 * e.g. +30x1920 would be (1919 << 16) | 30
-	 */
-	osd->blk0_cfg[1] =
-				((fixed16_to_int(new_state->src.x2) - 1) << 16) |
-				fixed16_to_int(new_state->src.x1);
-	osd->blk0_cfg[2] =
-				((fixed16_to_int(new_state->src.y2) - 1) << 16) |
-				fixed16_to_int(new_state->src.y1);
-	osd->blk0_cfg[3] = ((dest.x2 - 1) << 16) | dest.x1;
-	osd->blk0_cfg[4] = ((dest.y2 - 1) << 16) | dest.y1;
-
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		int dst_w = new_state->crtc_w;
-		int dst_h = new_state->crtc_h;
-
-		if (index) {
-			dst_w = drm_rect_width(&dest);
-			dst_h = drm_rect_height(&dest);
-		} else if (new_state->crtc->mode.flags & DRM_MODE_FLAG_INTERLACE) {
-			dst_h /= 2;
-		}
-
-		osd->blend_size = dst_h << 16 | dst_w;
-	}
-
-	/* Update Canvas with buffer address */
-	gem = drm_fb_dma_get_gem_obj(fb, 0);
-
-	osd->addr = gem->dma_addr + fb->offsets[0];
-	osd->stride = fb->pitches[0];
-	osd->height = fb->height;
-	osd->width = fb->width;
-
-	if (afbcd) {
-		priv->afbcd.modifier = fb->modifier;
-		priv->afbcd.format = fb->format->format;
-		priv->afbcd.aligned_height = fb_to_afbc_fb(fb)->aligned_height;
-
-		/* Calculate decoder write stride */
-		if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-			priv->viu.osd1_blk2_cfg4 =
-				meson_g12a_afbcd_line_stride(priv);
-	}
-
-	if (!index && !meson_plane->enabled) {
-		/* Reset OSD1 before enabling it on GXL+ SoCs */
-		if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM) ||
-		    meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXL))
-			meson_viu_osd1_reset(priv);
-
-		meson_plane->enabled = true;
-	}
-
-	osd->enabled = true;
+	crtc_state = drm_atomic_get_new_crtc_state(state, new_state->crtc);
+	if (!crtc_state)
+		return;
 
-	spin_unlock_irqrestore(&priv->drm->event_lock, flags);
+	meson_crtc_state = to_meson_crtc_state(crtc_state);
+	meson_vpu_pipeline_plane_update(&meson_crtc_state->pipe_st,
+					drm_plane_index(plane));
 }
 
 static void meson_plane_atomic_disable(struct drm_plane *plane,
 				       struct drm_atomic_commit *state)
 {
-	struct meson_plane *meson_plane = to_meson_plane(plane);
-	struct meson_drm *priv = meson_plane->priv;
-	unsigned long flags;
-
-	spin_lock_irqsave(&priv->drm->event_lock, flags);
-	meson_plane->enabled = false;
-	priv->viu.osd[meson_plane->index].enabled = false;
-	priv->viu.osd[meson_plane->index].commit = false;
-	spin_unlock_irqrestore(&priv->drm->event_lock, flags);
+	struct drm_plane_state *old_state;
+	struct drm_crtc_state *crtc_state;
+	struct meson_crtc_state *meson_crtc_state;
 
-	if (meson_plane->index)
+	old_state = drm_atomic_get_old_plane_state(state, plane);
+	if (!old_state || !old_state->crtc)
 		return;
 
-	if (priv->afbcd.ops) {
-		priv->afbcd.ops->reset(priv);
-		priv->afbcd.ops->disable(priv);
-	}
+	crtc_state = drm_atomic_get_new_crtc_state(state, old_state->crtc);
+	if (!crtc_state)
+		return;
 
-	/* Disable OSD1 */
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-		writel_bits_relaxed(VIU_OSD1_POSTBLD_SRC_OSD1, 0,
-				    priv->io_base + _REG(OSD1_BLEND_SRC_CTRL));
-	else
-		writel_bits_relaxed(VPP_OSD1_POSTBLEND, 0,
-				    priv->io_base + _REG(VPP_MISC));
+	meson_crtc_state = to_meson_crtc_state(crtc_state);
+	meson_vpu_pipeline_plane_disable(&meson_crtc_state->pipe_st,
+					 drm_plane_index(plane));
 }
 
 static const struct drm_plane_helper_funcs meson_plane_helper_funcs = {
@@ -499,6 +190,7 @@ static bool meson_plane_format_mod_supported(struct drm_plane *plane,
 {
 	struct meson_plane *meson_plane = to_meson_plane(plane);
 	struct meson_drm *priv = meson_plane->priv;
+	struct meson_vpu_pipeline *pipe;
 	int i;
 
 	if (modifier == DRM_FORMAT_MOD_INVALID)
@@ -526,10 +218,20 @@ static bool meson_plane_format_mod_supported(struct drm_plane *plane,
 		return false;
 	}
 
-	if (priv->afbcd.ops && priv->afbcd.ops->supported_fmt)
-		return priv->afbcd.ops->supported_fmt(modifier, format);
+	if (!priv->num_pipelines)
+		return false;
+
+	for (i = 0; i < priv->num_pipelines; i++) {
+		if (!(plane->possible_crtcs & BIT(i)))
+			continue;
+
+		pipe = &priv->pipelines[i];
+
+		if (meson_vpu_pipeline_format_mod_supported(pipe,
+							    format, modifier))
+			return true;
+	}
 
-	DRM_DEBUG_KMS("AFBC Unsupported\n");
 	return false;
 }
 

-- 
2.53.0

