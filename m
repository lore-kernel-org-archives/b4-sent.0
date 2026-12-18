From: Ao Xu <ao.xu@amlogic.com>
Date: Fri, 18 Dec 2026 13:48:11 +0000
Subject: [PATCH 20/20] drm/meson: integrate VPU pipeline with CRTC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-meson-vpu-pipeline-v1-20-f693ed1dc1d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797601674; l=49072;
 i=ao.xu@amlogic.com; s=20261218; h=from:subject:message-id;
 bh=p7YLlIWKkslcSyGyXEHsVNqAiDcQ3V2vuEEr0P5ujy4=;
 b=51tGuyoxx+goIIbkUFCCND4fR/M7ZJoRyNoKfl81kSn62WrtjMjdqXI0qLkj5viMIWisHFVFB
 DzdaaKHKyxACMQf8+Iyfz421sZqkhe8gyM+nhBMXEAMDaRYP8WY77p7
X-Developer-Key: i=ao.xu@amlogic.com; a=ed25519;
 pk=duGfCOpxaKU6Z7ie8DKxuMHm87VSiFTXpNSxnh6xZbQ=
X-Endpoint-Received: by B4 Relay for ao.xu@amlogic.com/20261218 with auth_id=1920
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Integrate the VPU pipeline framework into the DRM CRTC implementation.

Manage pipeline state through the CRTC atomic state lifecycle and invoke
pipeline atomic check and commit operations.

Initialize and destroy VPU pipelines as part of the DRM device lifecycle.

This completes the integration of the VPU pipeline framework with the
existing Meson DRM driver.

Signed-off-by: Ao Xu <ao.xu@amlogic.com>
---
 drivers/gpu/drm/meson/Makefile     |  10 +-
 drivers/gpu/drm/meson/meson_crtc.c | 736 ++++++++-----------------------------
 drivers/gpu/drm/meson/meson_crtc.h |  12 +
 drivers/gpu/drm/meson/meson_drv.c  |  98 ++---
 drivers/gpu/drm/meson/meson_drv.h  | 102 +----
 drivers/gpu/drm/meson/meson_viu.c  |  97 -----
 6 files changed, 202 insertions(+), 853 deletions(-)

diff --git a/drivers/gpu/drm/meson/Makefile b/drivers/gpu/drm/meson/Makefile
index 43071bdbd4b9..9c1c51136e6c 100644
--- a/drivers/gpu/drm/meson/Makefile
+++ b/drivers/gpu/drm/meson/Makefile
@@ -1,7 +1,15 @@
 # SPDX-License-Identifier: GPL-2.0-only
+
+ccflags-y += -I$(src)
+
 meson-drm-y := meson_drv.o meson_plane.o meson_crtc.o meson_encoder_cvbs.o
 meson-drm-y += meson_viu.o meson_vpp.o meson_venc.o meson_vclk.o meson_overlay.o
-meson-drm-y += meson_rdma.o meson_osd_afbcd.o
+meson-drm-y += meson_rdma.o
+meson-drm-y += meson_pipeline.o meson_vpu_data.o
+meson-drm-y += blocks/meson_osd_mif.o blocks/meson_osd_afbc.o
+meson-drm-y += blocks/meson_osd_scaler.o blocks/meson_osd_blend.o
+meson-drm-y += blocks/meson_video_mif.o blocks/meson_video_afbc.o
+meson-drm-y += blocks/meson_video_scaler.o blocks/meson_vpp_blend.o
 meson-drm-y += meson_encoder_hdmi.o meson_encoder_dsi.o
 
 obj-$(CONFIG_DRM_MESON) += meson-drm.o
diff --git a/drivers/gpu/drm/meson/meson_crtc.c b/drivers/gpu/drm/meson/meson_crtc.c
index ad25a2d0cf83..1965201bbdc0 100644
--- a/drivers/gpu/drm/meson/meson_crtc.c
+++ b/drivers/gpu/drm/meson/meson_crtc.c
@@ -26,9 +26,7 @@
 #include "meson_viu.h"
 #include "meson_rdma.h"
 #include "meson_vpp.h"
-#include "meson_osd_afbcd.h"
-
-#define MESON_G12A_VIU_OFFSET	0x5ec0
+#include "meson_block.h"
 
 /* CRTC definition */
 
@@ -70,60 +68,92 @@ static void meson_crtc_disable_vblank(struct drm_crtc *crtc)
 	}
 }
 
-static const struct drm_crtc_funcs meson_crtc_funcs = {
-	.atomic_destroy_state	= drm_atomic_helper_crtc_destroy_state,
-	.atomic_duplicate_state = drm_atomic_helper_crtc_duplicate_state,
-	.destroy		= drm_crtc_cleanup,
-	.page_flip		= drm_atomic_helper_page_flip,
-	.atomic_create_state = drm_atomic_helper_crtc_create_state,
-	.set_config             = drm_atomic_helper_set_config,
-	.enable_vblank		= meson_crtc_enable_vblank,
-	.disable_vblank		= meson_crtc_disable_vblank,
+static struct drm_crtc_state *
+meson_crtc_atomic_duplicate_state(struct drm_crtc *crtc)
+{
+	int crtc_index;
+	struct meson_crtc_state *old_state;
+	struct meson_crtc_state *new_state;
+	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
+	struct meson_drm *priv = meson_crtc->priv;
 
-};
+	old_state = to_meson_crtc_state(crtc->state);
 
-static void meson_g12a_crtc_atomic_enable(struct drm_crtc *crtc,
-					  struct drm_atomic_commit *state)
+	new_state = kzalloc_obj(*new_state);
+	if (!new_state)
+		return NULL;
+
+	/* duplicate drm core state */
+	__drm_atomic_helper_crtc_duplicate_state(crtc, &new_state->base);
+
+	/* copy pipeline state */
+	memcpy(&new_state->pipe_st,
+	       &old_state->pipe_st,
+	       sizeof(struct meson_vpu_pipeline_state));
+	new_state->pipe_st.plane_mask = 0;
+	new_state->pipe_st.block_mask = 0;
+	new_state->pipe_st.updated_planes = 0;
+	new_state->pipe_st.disabled_planes = 0;
+	new_state->pipe_st.committed = false;
+	crtc_index = drm_crtc_index(crtc);
+	new_state->pipe_st.pipeline = &priv->pipelines[crtc_index];
+
+	return &new_state->base;
+}
+
+static void meson_crtc_atomic_destroy_state(struct drm_crtc *crtc,
+					    struct drm_crtc_state *state)
+{
+	struct meson_crtc_state *mstate =
+		to_meson_crtc_state(state);
+
+	__drm_atomic_helper_crtc_destroy_state(state);
+
+	kfree(mstate);
+}
+
+static struct drm_crtc_state *
+meson_crtc_atomic_create_state(struct drm_crtc *crtc)
 {
+	struct meson_crtc_state *state;
 	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
-	struct drm_crtc_state *crtc_state = crtc->state;
 	struct meson_drm *priv = meson_crtc->priv;
 
-	DRM_DEBUG_DRIVER("\n");
+	state = kzalloc_obj(*state);
+	if (!state)
+		return ERR_PTR(-ENOMEM);
 
-	if (!crtc_state) {
-		DRM_ERROR("Invalid crtc_state\n");
-		return;
-	}
+	__drm_atomic_helper_crtc_state_init(&state->base, crtc);
+	state->pipe_st.pipeline = &priv->pipelines[drm_crtc_index(crtc)];
+
+	return &state->base;
+}
 
-	/* VD1 Preblend vertical start/end */
-	writel(FIELD_PREP(GENMASK(11, 0), 2303),
-	       priv->io_base + _REG(VPP_PREBLEND_VD1_V_START_END));
-
-	/* Setup Blender */
-	writel(crtc_state->mode.hdisplay |
-	       crtc_state->mode.vdisplay << 16,
-	       priv->io_base + _REG(VPP_POSTBLEND_H_SIZE));
-
-	writel_relaxed(0 << 16 |
-			(crtc_state->mode.hdisplay - 1),
-			priv->io_base + _REG(VPP_OSD1_BLD_H_SCOPE));
-	writel_relaxed(0 << 16 |
-			(crtc_state->mode.vdisplay - 1),
-			priv->io_base + _REG(VPP_OSD1_BLD_V_SCOPE));
-	writel_relaxed(crtc_state->mode.hdisplay << 16 |
-			crtc_state->mode.vdisplay,
-			priv->io_base + _REG(VPP_OUT_H_V_SIZE));
+static void meson_crtc_destroy(struct drm_crtc *crtc)
+{
+	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
+	struct meson_drm *priv = meson_crtc->priv;
 
-	drm_crtc_vblank_on(crtc);
+	meson_vpu_pipeline_destroy(&priv->pipelines[drm_crtc_index(crtc)]);
+	drm_crtc_cleanup(crtc);
 }
 
+static const struct drm_crtc_funcs meson_crtc_funcs = {
+	.atomic_destroy_state	= meson_crtc_atomic_destroy_state,
+	.atomic_duplicate_state = meson_crtc_atomic_duplicate_state,
+	.destroy		= meson_crtc_destroy,
+	.page_flip		= drm_atomic_helper_page_flip,
+	.atomic_create_state = meson_crtc_atomic_create_state,
+	.set_config             = drm_atomic_helper_set_config,
+	.enable_vblank		= meson_crtc_enable_vblank,
+	.disable_vblank		= meson_crtc_disable_vblank,
+
+};
+
 static void meson_crtc_atomic_enable(struct drm_crtc *crtc,
-				     struct drm_atomic_commit *state)
+					  struct drm_atomic_commit *state)
 {
-	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
 	struct drm_crtc_state *crtc_state = crtc->state;
-	struct meson_drm *priv = meson_crtc->priv;
 
 	DRM_DEBUG_DRIVER("\n");
 
@@ -132,88 +162,33 @@ static void meson_crtc_atomic_enable(struct drm_crtc *crtc,
 		return;
 	}
 
-	/* Enable VPP Postblend */
-	writel(crtc_state->mode.hdisplay,
-	       priv->io_base + _REG(VPP_POSTBLEND_H_SIZE));
-
-	/* VD1 Preblend vertical start/end */
-	writel(FIELD_PREP(GENMASK(11, 0), 2303),
-			priv->io_base + _REG(VPP_PREBLEND_VD1_V_START_END));
-
-	writel_bits_relaxed(VPP_POSTBLEND_ENABLE, VPP_POSTBLEND_ENABLE,
-			    priv->io_base + _REG(VPP_MISC));
-
 	drm_crtc_vblank_on(crtc);
 }
 
-static void meson_crtc_flush_osd(struct meson_drm *priv, unsigned int index)
+static void meson_crtc_pipeline_commit(struct drm_crtc *crtc,
+				       struct drm_atomic_commit *state)
 {
-	struct meson_osd_state *osd = &priv->viu.osd[index];
-	u32 ctrl_stat = index ? VIU_OSD2_CTRL_STAT : VIU_OSD1_CTRL_STAT;
-	u32 ctrl_stat2 = index ? VIU_OSD2_CTRL_STAT2 : VIU_OSD1_CTRL_STAT2;
-	u32 blk0_cfg = index ? VIU_OSD2_BLK0_CFG_W0 : VIU_OSD1_BLK0_CFG_W0;
-	u32 blk0_cfg4 = index ? VIU_OSD2_BLK0_CFG_W4 : VIU_OSD1_BLK0_CFG_W4;
-	unsigned int i;
-
-	if (!osd->enabled) {
-		writel_bits_relaxed(OSD_ENABLE | OSD_BLK0_ENABLE, 0,
-				    priv->io_base + _REG(ctrl_stat));
-		if (index) {
-			writel_bits_relaxed(OSD_BLEND_POSTBLD_SRC_MASK, 0,
-					    priv->io_base + _REG(OSD2_BLEND_SRC_CTRL));
-			writel_bits_relaxed(VIU_OSD_BLEND_DIN_EN(8), 0,
-					    priv->io_base + _REG(VIU_OSD_BLEND_CTRL));
-		}
-		return;
-	}
-
-	if (!index)
-		writel_relaxed(osd->ctrl_stat, priv->io_base + _REG(ctrl_stat));
-	writel_relaxed(osd->ctrl_stat2, priv->io_base + _REG(ctrl_stat2));
-	for (i = 0; i < 4; i++)
-		writel_relaxed(osd->blk0_cfg[i],
-			       priv->io_base + _REG(blk0_cfg + i));
+	struct drm_crtc_state *new_crtc_state;
+	struct drm_crtc_state *old_crtc_state;
+	struct meson_crtc_state *new_state;
+	struct meson_crtc_state *old_state;
+	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
+	struct meson_drm *priv = meson_crtc->priv;
 
-	writel_relaxed(osd->blk0_cfg[4], priv->io_base + _REG(blk0_cfg4));
+	new_crtc_state = drm_atomic_get_new_crtc_state(state, crtc);
+	old_crtc_state = drm_atomic_get_old_crtc_state(state, crtc);
+	if (!new_crtc_state || !old_crtc_state)
+		return;
 
-	if (!index)
+	new_state = to_meson_crtc_state(new_crtc_state);
+	if (new_state->pipe_st.committed)
 		return;
 
-	meson_canvas_config(priv->canvas, priv->canvas_id_osd[index],
-			    osd->addr, osd->stride, osd->height,
-			    MESON_CANVAS_WRAP_NONE,
-			    MESON_CANVAS_BLKMODE_LINEAR, 0);
-
-	writel_bits_relaxed(OSD_MALI_ALPHA_DIV_EN,
-			    osd->alpha_div ? OSD_MALI_ALPHA_DIV_EN : 0,
-			    priv->io_base + _REG(VIU_OSD2_MALI_UNPACK_CTRL));
-	writel_relaxed(osd->blk0_cfg[3],
-		       priv->io_base + _REG(VIU_OSD_BLEND_DIN3_SCOPE_H));
-	writel_relaxed(osd->blk0_cfg[4],
-		       priv->io_base + _REG(VIU_OSD_BLEND_DIN3_SCOPE_V));
-	/*
-	 * DIN0 and DIN3 feed DOUT0 and DOUT1 directly. The BLEND1-to-BLEND2
-	 * route stays configured but is outside both bypass paths. DIN3 and
-	 * VPP scopes stay in CRTC coordinates; BLEND1_SIZE is the clipped
-	 * OSD2 raster size without the CRTC offset.
-	 */
-	writel_relaxed(osd->blend_size,
-		       priv->io_base + _REG(VIU_OSD_BLEND_BLEND1_SIZE));
-	writel_relaxed((osd->blk0_cfg[3] << 16) | (osd->blk0_cfg[3] >> 16),
-		       priv->io_base + _REG(VPP_OSD2_BLD_H_SCOPE));
-	writel_relaxed((osd->blk0_cfg[4] << 16) | (osd->blk0_cfg[4] >> 16),
-		       priv->io_base + _REG(VPP_OSD2_BLD_V_SCOPE));
-	writel_bits_relaxed(VIU_OSD_BLEND_REORDER(3, 0xf) |
-			    VIU_OSD_BLEND_DIN_EN(8),
-			    VIU_OSD_BLEND_REORDER(3, 2) |
-			    VIU_OSD_BLEND_DIN_EN(8),
-			    priv->io_base + _REG(VIU_OSD_BLEND_CTRL));
-	writel_relaxed(osd->ctrl_stat, priv->io_base + _REG(ctrl_stat));
-	/* DIN3 bypasses the OSD blender, so VPP receives straight alpha. */
-	writel_bits_relaxed(OSD_BLEND_POSTBLD_SRC_MASK |
-			    OSD_BLEND_POSTBLD_PREMULT_EN,
-			    OSD_BLEND_POSTBLD_SRC_OSD2,
-			    priv->io_base + _REG(OSD2_BLEND_SRC_CTRL));
+	old_state = to_meson_crtc_state(old_crtc_state);
+	meson_vpu_pipeline_atomic_commit(
+		&priv->pipelines[drm_crtc_index(crtc)],
+		&old_state->pipe_st, &new_state->pipe_st);
+	new_state->pipe_st.committed = true;
 }
 
 static void meson_crtc_send_pending_event(struct drm_crtc *crtc)
@@ -228,8 +203,8 @@ static void meson_crtc_send_pending_event(struct drm_crtc *crtc)
 	meson_crtc->event = NULL;
 }
 
-static void meson_g12a_crtc_atomic_disable(struct drm_crtc *crtc,
-					   struct drm_atomic_commit *state)
+static void meson_crtc_atomic_disable(struct drm_crtc *crtc,
+				      struct drm_atomic_commit *state)
 {
 	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
 	struct meson_drm *priv = meson_crtc->priv;
@@ -237,17 +212,10 @@ static void meson_g12a_crtc_atomic_disable(struct drm_crtc *crtc,
 
 	DRM_DEBUG_DRIVER("\n");
 
+	meson_crtc_pipeline_commit(crtc, state);
 	drm_crtc_vblank_off(crtc);
 
 	spin_lock_irqsave(&priv->drm->event_lock, flags);
-	priv->viu.osd[0].enabled = false;
-	priv->viu.osd[0].commit = false;
-	priv->viu.osd[1].enabled = false;
-	priv->viu.osd[1].commit = false;
-	meson_crtc_flush_osd(priv, 1);
-
-	priv->viu.vd1_enabled = false;
-	priv->viu.vd1_commit = false;
 	meson_crtc_send_pending_event(crtc);
 	spin_unlock_irqrestore(&priv->drm->event_lock, flags);
 
@@ -260,40 +228,26 @@ static void meson_g12a_crtc_atomic_disable(struct drm_crtc *crtc,
 	}
 }
 
-static void meson_crtc_atomic_disable(struct drm_crtc *crtc,
-				      struct drm_atomic_commit *state)
+static int meson_crtc_atomic_check(struct drm_crtc *crtc,
+				   struct drm_atomic_commit *state)
 {
-	struct meson_crtc *meson_crtc = to_meson_crtc(crtc);
-	struct meson_drm *priv = meson_crtc->priv;
-	unsigned long flags;
-
-	DRM_DEBUG_DRIVER("\n");
-
-	drm_crtc_vblank_off(crtc);
+	struct drm_crtc_state *crtc_state;
+	struct meson_crtc_state *meson_crtc_state;
+	struct meson_vpu_pipeline_state *pipe_st;
 
-	spin_lock_irqsave(&priv->drm->event_lock, flags);
-	priv->viu.osd[0].enabled = false;
-	priv->viu.osd[0].commit = false;
-	priv->viu.osd[1].enabled = false;
-	priv->viu.osd[1].commit = false;
-
-	priv->viu.vd1_enabled = false;
-	priv->viu.vd1_commit = false;
-
-	/* Disable VPP Postblend */
-	writel_bits_relaxed(VPP_OSD1_POSTBLEND | VPP_VD1_POSTBLEND |
-			    VPP_VD1_PREBLEND | VPP_POSTBLEND_ENABLE, 0,
-			    priv->io_base + _REG(VPP_MISC));
-	meson_crtc_send_pending_event(crtc);
-	spin_unlock_irqrestore(&priv->drm->event_lock, flags);
+	crtc_state = drm_atomic_get_new_crtc_state(state, crtc);
+	if (!crtc_state)
+		return -EINVAL;
 
-	if (crtc->state->event && !crtc->state->active) {
-		spin_lock_irq(&crtc->dev->event_lock);
-		drm_crtc_send_vblank_event(crtc, crtc->state->event);
-		spin_unlock_irq(&crtc->dev->event_lock);
+	meson_crtc_state = to_meson_crtc_state(crtc_state);
+	pipe_st = &meson_crtc_state->pipe_st;
 
-		crtc->state->event = NULL;
+	if (!crtc_state->enable) {
+		pipe_st->block_mask = 0;
+		return 0;
 	}
+
+	return meson_vpu_pipeline_atomic_check(pipe_st->pipeline, pipe_st, state);
 }
 
 static void meson_crtc_atomic_flush(struct drm_crtc *crtc,
@@ -307,101 +261,22 @@ static void meson_crtc_atomic_flush(struct drm_crtc *crtc,
 		WARN_ON(drm_crtc_vblank_get(crtc) != 0);
 
 	spin_lock_irqsave(&priv->drm->event_lock, flags);
-	priv->viu.osd[0].commit = priv->viu.osd[0].enabled;
-	if (priv->osd2_plane &&
-	    drm_atomic_get_new_plane_state(state, priv->osd2_plane))
-		priv->viu.osd[1].commit = true;
-	priv->viu.vd1_commit = priv->viu.vd1_enabled;
 	if (crtc->state->event) {
 		meson_crtc->event = crtc->state->event;
 		crtc->state->event = NULL;
 	}
 	spin_unlock_irqrestore(&priv->drm->event_lock, flags);
+
+	meson_crtc_pipeline_commit(crtc, state);
 }
 
 static const struct drm_crtc_helper_funcs meson_crtc_helper_funcs = {
+	.atomic_check   = meson_crtc_atomic_check,
 	.atomic_flush	= meson_crtc_atomic_flush,
 	.atomic_enable	= meson_crtc_atomic_enable,
 	.atomic_disable	= meson_crtc_atomic_disable,
 };
 
-static const struct drm_crtc_helper_funcs meson_g12a_crtc_helper_funcs = {
-	.atomic_flush	= meson_crtc_atomic_flush,
-	.atomic_enable	= meson_g12a_crtc_atomic_enable,
-	.atomic_disable	= meson_g12a_crtc_atomic_disable,
-};
-
-static void meson_crtc_enable_osd1(struct meson_drm *priv)
-{
-	writel_bits_relaxed(VPP_OSD1_POSTBLEND, VPP_OSD1_POSTBLEND,
-			    priv->io_base + _REG(VPP_MISC));
-}
-
-static void meson_crtc_g12a_enable_osd1_afbc(struct meson_drm *priv)
-{
-	writel_relaxed(priv->viu.osd1_blk2_cfg4,
-		       priv->io_base + _REG(VIU_OSD1_BLK2_CFG_W4));
-
-	writel_bits_relaxed(OSD_MEM_LINEAR_ADDR, OSD_MEM_LINEAR_ADDR,
-			    priv->io_base + _REG(VIU_OSD1_CTRL_STAT));
-
-	writel_relaxed(priv->viu.osd1_blk1_cfg4,
-		       priv->io_base + _REG(VIU_OSD1_BLK1_CFG_W4));
-
-	meson_viu_g12a_enable_osd1_afbc(priv);
-
-	writel_bits_relaxed(OSD_MEM_LINEAR_ADDR, OSD_MEM_LINEAR_ADDR,
-			    priv->io_base + _REG(VIU_OSD1_CTRL_STAT));
-
-	writel_bits_relaxed(OSD_MALI_SRC_EN, OSD_MALI_SRC_EN,
-			    priv->io_base + _REG(VIU_OSD1_BLK0_CFG_W0));
-}
-
-static void meson_g12a_crtc_enable_osd1(struct meson_drm *priv)
-{
-	writel_relaxed(priv->viu.osd[0].blk0_cfg[3],
-		       priv->io_base +
-		       _REG(VIU_OSD_BLEND_DIN0_SCOPE_H));
-	writel_relaxed(priv->viu.osd[0].blk0_cfg[4],
-		       priv->io_base +
-		       _REG(VIU_OSD_BLEND_DIN0_SCOPE_V));
-	writel_relaxed(priv->viu.osd[0].blend_size,
-		       priv->io_base +
-		       _REG(VIU_OSD_BLEND_BLEND0_SIZE));
-	writel_relaxed(priv->viu.osd[1].enabled ? priv->viu.osd[1].blend_size :
-		       priv->viu.osd[0].blend_size,
-		       priv->io_base +
-		       _REG(VIU_OSD_BLEND_BLEND1_SIZE));
-	writel_bits_relaxed(3 << 8, 3 << 8,
-			    priv->io_base + _REG(OSD1_BLEND_SRC_CTRL));
-}
-
-static void meson_crtc_enable_vd1(struct meson_drm *priv)
-{
-	writel_bits_relaxed(VPP_VD1_PREBLEND | VPP_VD1_POSTBLEND |
-			    VPP_COLOR_MNG_ENABLE,
-			    VPP_VD1_PREBLEND | VPP_VD1_POSTBLEND |
-			    VPP_COLOR_MNG_ENABLE,
-			    priv->io_base + _REG(VPP_MISC));
-
-	writel_bits_relaxed(VIU_CTRL0_AFBC_TO_VD1,
-			    priv->viu.vd1_afbc ? VIU_CTRL0_AFBC_TO_VD1 : 0,
-			    priv->io_base + _REG(VIU_MISC_CTRL0));
-}
-
-static void meson_g12a_crtc_enable_vd1(struct meson_drm *priv)
-{
-	writel_relaxed(VD_BLEND_PREBLD_SRC_VD1 |
-		       VD_BLEND_PREBLD_PREMULT_EN |
-		       VD_BLEND_POSTBLD_SRC_VD1 |
-		       VD_BLEND_POSTBLD_PREMULT_EN,
-		       priv->io_base + _REG(VD1_BLEND_SRC_CTRL));
-
-	writel_relaxed(priv->viu.vd1_afbc ?
-		       (VD1_AXI_SEL_AFBC | AFBC_VD1_SEL) : 0,
-		       priv->io_base + _REG(VD1_AFBCD0_MISC_CTRL));
-}
-
 void meson_crtc_irq(struct meson_drm *priv)
 {
 	struct meson_crtc *meson_crtc = to_meson_crtc(priv->crtc);
@@ -411,340 +286,6 @@ void meson_crtc_irq(struct meson_drm *priv)
 
 	spin_lock_irqsave(&priv->drm->event_lock, flags);
 
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A) &&
-	    priv->viu.osd[1].commit) {
-		meson_crtc_flush_osd(priv, 1);
-		priv->viu.osd[1].commit = false;
-	}
-
-	/* Update the OSD registers */
-	if (priv->viu.osd[0].enabled && priv->viu.osd[0].commit) {
-		meson_crtc_flush_osd(priv, 0);
-
-		if (priv->viu.osd1_afbcd) {
-			if (meson_crtc->enable_osd1_afbc)
-				meson_crtc->enable_osd1_afbc(priv);
-		} else {
-			if (meson_crtc->disable_osd1_afbc)
-				meson_crtc->disable_osd1_afbc(priv);
-			if (priv->afbcd.ops) {
-				priv->afbcd.ops->reset(priv);
-				priv->afbcd.ops->disable(priv);
-			}
-			meson_crtc->vsync_forced = false;
-		}
-
-		writel_relaxed(priv->viu.osd_sc_ctrl0,
-				priv->io_base + _REG(VPP_OSD_SC_CTRL0));
-		writel_relaxed(priv->viu.osd_sc_i_wh_m1,
-				priv->io_base + _REG(VPP_OSD_SCI_WH_M1));
-		writel_relaxed(priv->viu.osd_sc_o_h_start_end,
-				priv->io_base + _REG(VPP_OSD_SCO_H_START_END));
-		writel_relaxed(priv->viu.osd_sc_o_v_start_end,
-				priv->io_base + _REG(VPP_OSD_SCO_V_START_END));
-		writel_relaxed(priv->viu.osd_sc_v_ini_phase,
-				priv->io_base + _REG(VPP_OSD_VSC_INI_PHASE));
-		writel_relaxed(priv->viu.osd_sc_v_phase_step,
-				priv->io_base + _REG(VPP_OSD_VSC_PHASE_STEP));
-		writel_relaxed(priv->viu.osd_sc_h_ini_phase,
-				priv->io_base + _REG(VPP_OSD_HSC_INI_PHASE));
-		writel_relaxed(priv->viu.osd_sc_h_phase_step,
-				priv->io_base + _REG(VPP_OSD_HSC_PHASE_STEP));
-		writel_relaxed(priv->viu.osd_sc_h_ctrl0,
-				priv->io_base + _REG(VPP_OSD_HSC_CTRL0));
-		writel_relaxed(priv->viu.osd_sc_v_ctrl0,
-				priv->io_base + _REG(VPP_OSD_VSC_CTRL0));
-
-		if (!priv->viu.osd1_afbcd)
-			meson_canvas_config(priv->canvas, priv->canvas_id_osd[0],
-					    priv->viu.osd[0].addr,
-					    priv->viu.osd[0].stride,
-					    priv->viu.osd[0].height,
-					    MESON_CANVAS_WRAP_NONE,
-					    MESON_CANVAS_BLKMODE_LINEAR, 0);
-
-		/* Enable OSD1 */
-		if (meson_crtc->enable_osd1)
-			meson_crtc->enable_osd1(priv);
-
-		if (priv->viu.osd1_afbcd) {
-			priv->afbcd.ops->reset(priv);
-			priv->afbcd.ops->setup(priv);
-			priv->afbcd.ops->enable(priv);
-			meson_crtc->vsync_forced = true;
-		}
-	}
-	priv->viu.osd[0].commit = false;
-
-	/* Update the VD1 registers */
-	if (priv->viu.vd1_enabled && priv->viu.vd1_commit) {
-
-		if (priv->viu.vd1_afbc) {
-			writel_relaxed(priv->viu.vd1_afbc_head_addr,
-				       priv->io_base +
-				       _REG(AFBC_HEAD_BADDR));
-			writel_relaxed(priv->viu.vd1_afbc_body_addr,
-				       priv->io_base +
-				       _REG(AFBC_BODY_BADDR));
-			writel_relaxed(priv->viu.vd1_afbc_en,
-				       priv->io_base +
-				       _REG(AFBC_ENABLE));
-			writel_relaxed(priv->viu.vd1_afbc_mode,
-				       priv->io_base +
-				       _REG(AFBC_MODE));
-			writel_relaxed(priv->viu.vd1_afbc_size_in,
-				       priv->io_base +
-				       _REG(AFBC_SIZE_IN));
-			writel_relaxed(priv->viu.vd1_afbc_dec_def_color,
-				       priv->io_base +
-				       _REG(AFBC_DEC_DEF_COLOR));
-			writel_relaxed(priv->viu.vd1_afbc_conv_ctrl,
-				       priv->io_base +
-				       _REG(AFBC_CONV_CTRL));
-			writel_relaxed(priv->viu.vd1_afbc_size_out,
-				       priv->io_base +
-				       _REG(AFBC_SIZE_OUT));
-			writel_relaxed(priv->viu.vd1_afbc_vd_cfmt_ctrl,
-				       priv->io_base +
-				       _REG(AFBC_VD_CFMT_CTRL));
-			writel_relaxed(priv->viu.vd1_afbc_vd_cfmt_w,
-				       priv->io_base +
-				       _REG(AFBC_VD_CFMT_W));
-			writel_relaxed(priv->viu.vd1_afbc_mif_hor_scope,
-				       priv->io_base +
-				       _REG(AFBC_MIF_HOR_SCOPE));
-			writel_relaxed(priv->viu.vd1_afbc_mif_ver_scope,
-				       priv->io_base +
-				       _REG(AFBC_MIF_VER_SCOPE));
-			writel_relaxed(priv->viu.vd1_afbc_pixel_hor_scope,
-				       priv->io_base+
-				       _REG(AFBC_PIXEL_HOR_SCOPE));
-			writel_relaxed(priv->viu.vd1_afbc_pixel_ver_scope,
-				       priv->io_base +
-				       _REG(AFBC_PIXEL_VER_SCOPE));
-			writel_relaxed(priv->viu.vd1_afbc_vd_cfmt_h,
-				       priv->io_base +
-				       _REG(AFBC_VD_CFMT_H));
-		} else {
-			switch (priv->viu.vd1_planes) {
-			case 3:
-				meson_canvas_config(priv->canvas,
-						    priv->canvas_id_vd1_2,
-						    priv->viu.vd1_addr2,
-						    priv->viu.vd1_stride2,
-						    priv->viu.vd1_height2,
-						    MESON_CANVAS_WRAP_NONE,
-						    MESON_CANVAS_BLKMODE_LINEAR,
-						    MESON_CANVAS_ENDIAN_SWAP64);
-				fallthrough;
-			case 2:
-				meson_canvas_config(priv->canvas,
-						    priv->canvas_id_vd1_1,
-						    priv->viu.vd1_addr1,
-						    priv->viu.vd1_stride1,
-						    priv->viu.vd1_height1,
-						    MESON_CANVAS_WRAP_NONE,
-						    MESON_CANVAS_BLKMODE_LINEAR,
-						    MESON_CANVAS_ENDIAN_SWAP64);
-				fallthrough;
-			case 1:
-				meson_canvas_config(priv->canvas,
-						    priv->canvas_id_vd1_0,
-						    priv->viu.vd1_addr0,
-						    priv->viu.vd1_stride0,
-						    priv->viu.vd1_height0,
-						    MESON_CANVAS_WRAP_NONE,
-						    MESON_CANVAS_BLKMODE_LINEAR,
-						    MESON_CANVAS_ENDIAN_SWAP64);
-			}
-
-			writel_relaxed(0, priv->io_base + _REG(AFBC_ENABLE));
-		}
-
-		writel_relaxed(priv->viu.vd1_if0_gen_reg,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_GEN_REG));
-		writel_relaxed(priv->viu.vd1_if0_gen_reg,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_GEN_REG));
-		writel_relaxed(priv->viu.vd1_if0_gen_reg2,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_GEN_REG2));
-		writel_relaxed(priv->viu.viu_vd1_fmt_ctrl,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VIU_VD1_FMT_CTRL));
-		writel_relaxed(priv->viu.viu_vd1_fmt_ctrl,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VIU_VD2_FMT_CTRL));
-		writel_relaxed(priv->viu.viu_vd1_fmt_w,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VIU_VD1_FMT_W));
-		writel_relaxed(priv->viu.viu_vd1_fmt_w,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VIU_VD2_FMT_W));
-		writel_relaxed(priv->viu.vd1_if0_canvas0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CANVAS0));
-		writel_relaxed(priv->viu.vd1_if0_canvas0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CANVAS1));
-		writel_relaxed(priv->viu.vd1_if0_canvas0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CANVAS0));
-		writel_relaxed(priv->viu.vd1_if0_canvas0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CANVAS1));
-		writel_relaxed(priv->viu.vd1_if0_luma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_LUMA_X0));
-		writel_relaxed(priv->viu.vd1_if0_luma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_LUMA_X1));
-		writel_relaxed(priv->viu.vd1_if0_luma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_LUMA_X0));
-		writel_relaxed(priv->viu.vd1_if0_luma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_LUMA_X1));
-		writel_relaxed(priv->viu.vd1_if0_luma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_LUMA_Y0));
-		writel_relaxed(priv->viu.vd1_if0_luma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_LUMA_Y1));
-		writel_relaxed(priv->viu.vd1_if0_luma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_LUMA_Y0));
-		writel_relaxed(priv->viu.vd1_if0_luma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_LUMA_Y1));
-		writel_relaxed(priv->viu.vd1_if0_chroma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CHROMA_X0));
-		writel_relaxed(priv->viu.vd1_if0_chroma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CHROMA_X1));
-		writel_relaxed(priv->viu.vd1_if0_chroma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CHROMA_X0));
-		writel_relaxed(priv->viu.vd1_if0_chroma_x0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CHROMA_X1));
-		writel_relaxed(priv->viu.vd1_if0_chroma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CHROMA_Y0));
-		writel_relaxed(priv->viu.vd1_if0_chroma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CHROMA_Y1));
-		writel_relaxed(priv->viu.vd1_if0_chroma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CHROMA_Y0));
-		writel_relaxed(priv->viu.vd1_if0_chroma_y0,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CHROMA_Y1));
-		writel_relaxed(priv->viu.vd1_if0_repeat_loop,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_RPT_LOOP));
-		writel_relaxed(priv->viu.vd1_if0_repeat_loop,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_RPT_LOOP));
-		writel_relaxed(priv->viu.vd1_if0_luma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_LUMA0_RPT_PAT));
-		writel_relaxed(priv->viu.vd1_if0_luma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_LUMA0_RPT_PAT));
-		writel_relaxed(priv->viu.vd1_if0_luma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_LUMA1_RPT_PAT));
-		writel_relaxed(priv->viu.vd1_if0_luma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_LUMA1_RPT_PAT));
-		writel_relaxed(priv->viu.vd1_if0_chroma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CHROMA0_RPT_PAT));
-		writel_relaxed(priv->viu.vd1_if0_chroma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CHROMA0_RPT_PAT));
-		writel_relaxed(priv->viu.vd1_if0_chroma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CHROMA1_RPT_PAT));
-		writel_relaxed(priv->viu.vd1_if0_chroma0_rpt_pat,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CHROMA1_RPT_PAT));
-		writel_relaxed(0, priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_LUMA_PSEL));
-		writel_relaxed(0, priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_CHROMA_PSEL));
-		writel_relaxed(0, priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_LUMA_PSEL));
-		writel_relaxed(0, priv->io_base + meson_crtc->viu_offset +
-				_REG(VD2_IF0_CHROMA_PSEL));
-		writel_relaxed(priv->viu.vd1_range_map_y,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_RANGE_MAP_Y));
-		writel_relaxed(priv->viu.vd1_range_map_cb,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_RANGE_MAP_CB));
-		writel_relaxed(priv->viu.vd1_range_map_cr,
-				priv->io_base + meson_crtc->viu_offset +
-				_REG(VD1_IF0_RANGE_MAP_CR));
-		writel_relaxed(VPP_VSC_BANK_LENGTH(4) |
-			       VPP_HSC_BANK_LENGTH(4) |
-			       VPP_SC_VD_EN_ENABLE |
-			       VPP_SC_TOP_EN_ENABLE |
-			       VPP_SC_HSC_EN_ENABLE |
-			       VPP_SC_VSC_EN_ENABLE,
-				priv->io_base + _REG(VPP_SC_MISC));
-		writel_relaxed(priv->viu.vpp_pic_in_height,
-				priv->io_base + _REG(VPP_PIC_IN_HEIGHT));
-		writel_relaxed(priv->viu.vpp_postblend_vd1_h_start_end,
-			priv->io_base + _REG(VPP_POSTBLEND_VD1_H_START_END));
-		writel_relaxed(priv->viu.vpp_blend_vd2_h_start_end,
-			priv->io_base + _REG(VPP_BLEND_VD2_H_START_END));
-		writel_relaxed(priv->viu.vpp_postblend_vd1_v_start_end,
-			priv->io_base + _REG(VPP_POSTBLEND_VD1_V_START_END));
-		writel_relaxed(priv->viu.vpp_blend_vd2_v_start_end,
-			priv->io_base + _REG(VPP_BLEND_VD2_V_START_END));
-		writel_relaxed(priv->viu.vpp_hsc_region12_startp,
-				priv->io_base + _REG(VPP_HSC_REGION12_STARTP));
-		writel_relaxed(priv->viu.vpp_hsc_region34_startp,
-				priv->io_base + _REG(VPP_HSC_REGION34_STARTP));
-		writel_relaxed(priv->viu.vpp_hsc_region4_endp,
-				priv->io_base + _REG(VPP_HSC_REGION4_ENDP));
-		writel_relaxed(priv->viu.vpp_hsc_start_phase_step,
-				priv->io_base + _REG(VPP_HSC_START_PHASE_STEP));
-		writel_relaxed(priv->viu.vpp_hsc_region1_phase_slope,
-			priv->io_base + _REG(VPP_HSC_REGION1_PHASE_SLOPE));
-		writel_relaxed(priv->viu.vpp_hsc_region3_phase_slope,
-			priv->io_base + _REG(VPP_HSC_REGION3_PHASE_SLOPE));
-		writel_relaxed(priv->viu.vpp_line_in_length,
-				priv->io_base + _REG(VPP_LINE_IN_LENGTH));
-		writel_relaxed(priv->viu.vpp_preblend_h_size,
-				priv->io_base + _REG(VPP_PREBLEND_H_SIZE));
-		writel_relaxed(priv->viu.vpp_vsc_region12_startp,
-				priv->io_base + _REG(VPP_VSC_REGION12_STARTP));
-		writel_relaxed(priv->viu.vpp_vsc_region34_startp,
-				priv->io_base + _REG(VPP_VSC_REGION34_STARTP));
-		writel_relaxed(priv->viu.vpp_vsc_region4_endp,
-				priv->io_base + _REG(VPP_VSC_REGION4_ENDP));
-		writel_relaxed(priv->viu.vpp_vsc_start_phase_step,
-				priv->io_base + _REG(VPP_VSC_START_PHASE_STEP));
-		writel_relaxed(priv->viu.vpp_vsc_ini_phase,
-				priv->io_base + _REG(VPP_VSC_INI_PHASE));
-		writel_relaxed(priv->viu.vpp_vsc_phase_ctrl,
-				priv->io_base + _REG(VPP_VSC_PHASE_CTRL));
-		writel_relaxed(priv->viu.vpp_hsc_phase_ctrl,
-				priv->io_base + _REG(VPP_HSC_PHASE_CTRL));
-		writel_relaxed(0x42, priv->io_base + _REG(VPP_SCALE_COEF_IDX));
-
-		/* Enable VD1 */
-		if (meson_crtc->enable_vd1)
-			meson_crtc->enable_vd1(priv);
-
-	}
-	priv->viu.vd1_commit = false;
-
 	vsync_disabled = READ_ONCE(meson_crtc->vsync_disabled);
 	/* Complete only the event associated with the updates just applied. */
 	if (!vsync_disabled) {
@@ -771,6 +312,9 @@ int meson_crtc_create(struct meson_drm *priv)
 {
 	struct meson_crtc *meson_crtc;
 	struct drm_crtc *crtc;
+	struct meson_vpu_pipeline *pipe;
+	const struct meson_vpu_data *vpu_data;
+	int crtc_index;
 	int ret;
 
 	meson_crtc = devm_kzalloc_obj(priv->drm->dev, *meson_crtc);
@@ -787,28 +331,36 @@ int meson_crtc_create(struct meson_drm *priv)
 		return ret;
 	}
 
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		meson_crtc->enable_osd1 = meson_g12a_crtc_enable_osd1;
-		meson_crtc->enable_vd1 = meson_g12a_crtc_enable_vd1;
-		meson_crtc->viu_offset = MESON_G12A_VIU_OFFSET;
-		meson_crtc->enable_osd1_afbc =
-					meson_crtc_g12a_enable_osd1_afbc;
-		meson_crtc->disable_osd1_afbc =
-					meson_viu_g12a_disable_osd1_afbc;
-		drm_crtc_helper_add(crtc, &meson_g12a_crtc_helper_funcs);
-	} else {
-		meson_crtc->enable_osd1 = meson_crtc_enable_osd1;
-		meson_crtc->enable_vd1 = meson_crtc_enable_vd1;
-		if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM)) {
-			meson_crtc->enable_osd1_afbc =
-					meson_viu_gxm_enable_osd1_afbc;
-			meson_crtc->disable_osd1_afbc =
-					meson_viu_gxm_disable_osd1_afbc;
-		}
-		drm_crtc_helper_add(crtc, &meson_crtc_helper_funcs);
-	}
+	drm_crtc_helper_add(crtc, &meson_crtc_helper_funcs);
 
 	priv->crtc = crtc;
+	crtc_index = drm_crtc_index(crtc);
+	pipe = &priv->pipelines[crtc_index];
+	vpu_data = priv->match_data->vpu_data;
+	ret = meson_vpu_pipeline_init(priv->drm->dev, pipe,
+			     &vpu_data->pipelines[crtc_index], vpu_data);
+	if (ret)
+		return ret;
+
+	pipe->crtc = crtc;
+	pipe->canvas = priv->canvas;
+
+	pipe->rdma_handle = meson_rdma_channel_register(priv);
+	if (IS_ERR(pipe->rdma_handle)) {
+		ret = PTR_ERR(pipe->rdma_handle);
+		pipe->rdma_handle = NULL;
+		goto err_pipeline;
+	}
+
+	ret = meson_vpu_pipeline_init_block(pipe);
+	if (ret)
+		goto err_pipeline;
 
 	return 0;
+
+err_pipeline:
+	meson_vpu_pipeline_destroy(pipe);
+	drm_crtc_cleanup(crtc);
+
+	return ret;
 }
diff --git a/drivers/gpu/drm/meson/meson_crtc.h b/drivers/gpu/drm/meson/meson_crtc.h
index 8e3998cabf14..e7cc524c3a06 100644
--- a/drivers/gpu/drm/meson/meson_crtc.h
+++ b/drivers/gpu/drm/meson/meson_crtc.h
@@ -12,6 +12,18 @@
 #define __MESON_CRTC_H
 
 #include "meson_drv.h"
+#include "meson_pipeline.h"
+
+struct meson_crtc_state {
+	struct drm_crtc_state base;
+	struct meson_vpu_pipeline_state pipe_st;
+};
+
+static inline struct meson_crtc_state *
+to_meson_crtc_state(struct drm_crtc_state *state)
+{
+	return container_of(state, struct meson_crtc_state, base);
+}
 
 int meson_crtc_create(struct meson_drm *priv);
 
diff --git a/drivers/gpu/drm/meson/meson_drv.c b/drivers/gpu/drm/meson/meson_drv.c
index d6742e857644..9310e03e2f61 100644
--- a/drivers/gpu/drm/meson/meson_drv.c
+++ b/drivers/gpu/drm/meson/meson_drv.c
@@ -34,7 +34,6 @@
 #include "meson_drv.h"
 #include "meson_overlay.h"
 #include "meson_plane.h"
-#include "meson_osd_afbcd.h"
 #include "meson_registers.h"
 #include "meson_encoder_cvbs.h"
 #include "meson_encoder_hdmi.h"
@@ -42,6 +41,7 @@
 #include "meson_viu.h"
 #include "meson_vpp.h"
 #include "meson_rdma.h"
+#include "meson_block.h"
 
 #define DRIVER_NAME "meson"
 #define DRIVER_DESC "Amlogic Meson DRM driver"
@@ -305,7 +305,15 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 	priv->drm = drm;
 	priv->dev = dev;
 	priv->compat = match->compat;
-	priv->afbcd.ops = match->afbcd_ops;
+	priv->match_data = match;
+
+	priv->pipelines = devm_kzalloc_objs(dev, *priv->pipelines,
+					    match->vpu_data->num_pipelines);
+	if (!priv->pipelines) {
+		ret = -ENOMEM;
+		goto free_drm;
+	}
+	priv->num_pipelines = match->vpu_data->num_pipelines;
 
 	regs = devm_platform_ioremap_resource_byname(pdev, "vpu");
 	if (IS_ERR(regs)) {
@@ -341,29 +349,15 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 		goto free_drm;
 	}
 
-	ret = meson_canvas_alloc(priv->canvas, &priv->canvas_id_osd[0]);
-	if (ret)
-		goto free_drm;
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
-		ret = meson_canvas_alloc(priv->canvas, &priv->canvas_id_osd[1]);
-		if (ret)
-			goto free_canvas_osd1;
-	}
-	ret = meson_canvas_alloc(priv->canvas, &priv->canvas_id_vd1_0);
-	if (ret)
-		goto free_canvas_osd2;
-	ret = meson_canvas_alloc(priv->canvas, &priv->canvas_id_vd1_1);
-	if (ret)
-		goto free_canvas_vd1_0;
-	ret = meson_canvas_alloc(priv->canvas, &priv->canvas_id_vd1_2);
-	if (ret)
-		goto free_canvas_vd1_1;
-
 	priv->vsync_irq = platform_get_irq(pdev, 0);
 
 	ret = drm_vblank_init(drm, 1);
 	if (ret)
-		goto free_canvas_vd1_2;
+		goto free_drm;
+
+	ret = meson_rdma_manager_init(priv);
+	if (ret)
+		goto free_drm;
 
 	/* Assign limits per soc revision/package */
 	for (i = 0 ; i < ARRAY_SIZE(meson_drm_soc_attrs) ; ++i) {
@@ -379,11 +373,11 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 	 */
 	ret = aperture_remove_all_conflicting_devices(meson_driver.name);
 	if (ret)
-		goto free_canvas_vd1_2;
+		goto free_drm;
 
 	ret = drmm_mode_config_init(drm);
 	if (ret)
-		goto free_canvas_vd1_2;
+		goto free_drm;
 	drm->mode_config.max_width = 3840;
 	drm->mode_config.max_height = 2160;
 	drm->mode_config.funcs = &meson_mode_config_funcs;
@@ -395,17 +389,12 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 	meson_venc_init(priv);
 	meson_vpp_init(priv);
 	meson_viu_init(priv);
-	if (priv->afbcd.ops) {
-		ret = priv->afbcd.ops->init(priv);
-		if (ret)
-			goto free_canvas_vd1_2;
-	}
 
 	/* Encoder Initialization */
 
 	ret = meson_encoder_cvbs_probe(priv);
 	if (ret)
-		goto exit_afbcd;
+		goto free_drm;
 
 	if (has_components) {
 		ret = component_bind_all(dev, drm);
@@ -413,40 +402,40 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 			dev_err(drm->dev, "Couldn't bind all components\n");
 			/* Do not try to unbind */
 			has_components = false;
-			goto exit_afbcd;
+			goto free_drm;
 		}
 	}
 
 	ret = meson_encoder_hdmi_probe(priv);
 	if (ret)
-		goto exit_afbcd;
+		goto free_drm;
 
 	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
 		ret = meson_encoder_dsi_probe(priv);
 		if (ret)
-			goto exit_afbcd;
+			goto free_drm;
 	}
 
 	ret = meson_plane_create(priv, 0);
 	if (ret)
-		goto exit_afbcd;
+		goto free_drm;
 
 	ret = meson_overlay_create(priv);
 	if (ret)
-		goto exit_afbcd;
+		goto free_drm;
 	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A)) {
 		ret = meson_plane_create(priv, 1);
 		if (ret)
-			goto exit_afbcd;
+			goto free_drm;
 	}
 
 	ret = meson_crtc_create(priv);
 	if (ret)
-		goto exit_afbcd;
+		goto free_drm;
 
 	ret = request_irq(priv->vsync_irq, meson_irq, 0, drm->driver->name, drm);
 	if (ret)
-		goto exit_afbcd;
+		goto free_drm;
 
 	ret = drm_mode_config_create_initial_state(drm);
 	if (ret)
@@ -466,20 +455,6 @@ static int meson_drv_bind_master(struct device *dev, bool has_components)
 
 uninstall_irq:
 	free_irq(priv->vsync_irq, drm);
-exit_afbcd:
-	if (priv->afbcd.ops)
-		priv->afbcd.ops->exit(priv);
-free_canvas_vd1_2:
-	meson_canvas_free(priv->canvas, priv->canvas_id_vd1_2);
-free_canvas_vd1_1:
-	meson_canvas_free(priv->canvas, priv->canvas_id_vd1_1);
-free_canvas_vd1_0:
-	meson_canvas_free(priv->canvas, priv->canvas_id_vd1_0);
-free_canvas_osd2:
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-		meson_canvas_free(priv->canvas, priv->canvas_id_osd[1]);
-free_canvas_osd1:
-	meson_canvas_free(priv->canvas, priv->canvas_id_osd[0]);
 free_drm:
 	drm_dev_put(drm);
 
@@ -507,16 +482,6 @@ static void meson_drv_unbind(struct device *dev)
 	drm_kms_helper_poll_fini(drm);
 	drm_atomic_helper_shutdown(drm);
 	free_irq(priv->vsync_irq, drm);
-
-	if (priv->canvas) {
-		meson_canvas_free(priv->canvas, priv->canvas_id_osd[0]);
-		if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_G12A))
-			meson_canvas_free(priv->canvas, priv->canvas_id_osd[1]);
-		meson_canvas_free(priv->canvas, priv->canvas_id_vd1_0);
-		meson_canvas_free(priv->canvas, priv->canvas_id_vd1_1);
-		meson_canvas_free(priv->canvas, priv->canvas_id_vd1_2);
-	}
-
 	drm_dev_put(drm);
 
 	meson_encoder_dsi_remove(priv);
@@ -525,8 +490,6 @@ static void meson_drv_unbind(struct device *dev)
 
 	component_unbind_all(dev, drm);
 
-	if (priv->afbcd.ops)
-		priv->afbcd.ops->exit(priv);
 }
 
 static const struct component_master_ops meson_drv_master_ops = {
@@ -555,9 +518,6 @@ static int __maybe_unused meson_drv_pm_resume(struct device *dev)
 	meson_venc_init(priv);
 	meson_vpp_init(priv);
 	meson_viu_init(priv);
-	if (priv->afbcd.ops)
-		priv->afbcd.ops->init(priv);
-
 	return drm_mode_config_helper_resume(priv->drm);
 }
 
@@ -635,20 +595,22 @@ static void meson_drv_remove(struct platform_device *pdev)
 
 static struct meson_drm_match_data meson_drm_gxbb_data = {
 	.compat = VPU_COMPATIBLE_GXBB,
+	.vpu_data = &gxbb_vpu_data,
 };
 
 static struct meson_drm_match_data meson_drm_gxl_data = {
 	.compat = VPU_COMPATIBLE_GXL,
+	.vpu_data = &gxbb_vpu_data,
 };
 
 static struct meson_drm_match_data meson_drm_gxm_data = {
 	.compat = VPU_COMPATIBLE_GXM,
-	.afbcd_ops = &meson_afbcd_gxm_ops,
+	.vpu_data = &gxm_vpu_data,
 };
 
 static struct meson_drm_match_data meson_drm_g12a_data = {
 	.compat = VPU_COMPATIBLE_G12A,
-	.afbcd_ops = &meson_afbcd_g12a_ops,
+	.vpu_data = &g12_vpu_data,
 };
 
 static const struct of_device_id dt_match[] = {
diff --git a/drivers/gpu/drm/meson/meson_drv.h b/drivers/gpu/drm/meson/meson_drv.h
index 5436d43d965b..bdf24f9d7fdd 100644
--- a/drivers/gpu/drm/meson/meson_drv.h
+++ b/drivers/gpu/drm/meson/meson_drv.h
@@ -15,8 +15,9 @@ struct drm_crtc;
 struct drm_device;
 struct drm_plane;
 struct meson_drm;
-struct meson_afbcd_ops;
 struct meson_rdma_dev;
+struct meson_vpu_data;
+struct meson_vpu_pipeline;
 
 enum vpu_compatible {
 	VPU_COMPATIBLE_GXBB = 0,
@@ -34,7 +35,7 @@ enum {
 
 struct meson_drm_match_data {
 	enum vpu_compatible compat;
-	struct meson_afbcd_ops *afbcd_ops;
+	const struct meson_vpu_data *vpu_data;
 };
 
 struct meson_drm_soc_limits {
@@ -72,16 +73,13 @@ struct meson_osd_state {
 struct meson_drm {
 	struct device *dev;
 	enum vpu_compatible compat;
+	const struct meson_drm_match_data *match_data;
 	void __iomem *io_base;
 	struct regmap *hhi;
 	int vsync_irq;
 
 	struct meson_rdma_dev *rdma_dev;
 	struct meson_canvas *canvas;
-	u8 canvas_id_osd[2];
-	u8 canvas_id_vd1_0;
-	u8 canvas_id_vd1_1;
-	u8 canvas_id_vd1_2;
 
 	struct drm_device *drm;
 	struct drm_crtc *crtc;
@@ -92,89 +90,10 @@ struct meson_drm {
 
 	const struct meson_drm_soc_limits *limits;
 
-	/* Components Data */
-	struct {
-		struct meson_osd_state osd[2];
-		bool osd1_interlace;
-		bool osd1_afbcd;
-		uint32_t osd1_blk1_cfg4;
-		uint32_t osd1_blk2_cfg4;
-		uint32_t osd_sc_ctrl0;
-		uint32_t osd_sc_i_wh_m1;
-		uint32_t osd_sc_o_h_start_end;
-		uint32_t osd_sc_o_v_start_end;
-		uint32_t osd_sc_v_ini_phase;
-		uint32_t osd_sc_v_phase_step;
-		uint32_t osd_sc_h_ini_phase;
-		uint32_t osd_sc_h_phase_step;
-		uint32_t osd_sc_h_ctrl0;
-		uint32_t osd_sc_v_ctrl0;
-
-		bool vd1_enabled;
-		bool vd1_commit;
-		bool vd1_afbc;
-		unsigned int vd1_planes;
-		uint32_t vd1_if0_gen_reg;
-		uint32_t vd1_if0_luma_x0;
-		uint32_t vd1_if0_luma_y0;
-		uint32_t vd1_if0_chroma_x0;
-		uint32_t vd1_if0_chroma_y0;
-		uint32_t vd1_if0_repeat_loop;
-		uint32_t vd1_if0_luma0_rpt_pat;
-		uint32_t vd1_if0_chroma0_rpt_pat;
-		uint32_t vd1_range_map_y;
-		uint32_t vd1_range_map_cb;
-		uint32_t vd1_range_map_cr;
-		uint32_t viu_vd1_fmt_w;
-		uint32_t vd1_if0_canvas0;
-		uint32_t vd1_if0_gen_reg2;
-		uint32_t viu_vd1_fmt_ctrl;
-		uint32_t vd1_addr0;
-		uint32_t vd1_addr1;
-		uint32_t vd1_addr2;
-		uint32_t vd1_stride0;
-		uint32_t vd1_stride1;
-		uint32_t vd1_stride2;
-		uint32_t vd1_height0;
-		uint32_t vd1_height1;
-		uint32_t vd1_height2;
-		uint32_t vd1_afbc_mode;
-		uint32_t vd1_afbc_en;
-		uint32_t vd1_afbc_head_addr;
-		uint32_t vd1_afbc_body_addr;
-		uint32_t vd1_afbc_conv_ctrl;
-		uint32_t vd1_afbc_dec_def_color;
-		uint32_t vd1_afbc_vd_cfmt_ctrl;
-		uint32_t vd1_afbc_vd_cfmt_w;
-		uint32_t vd1_afbc_vd_cfmt_h;
-		uint32_t vd1_afbc_mif_hor_scope;
-		uint32_t vd1_afbc_mif_ver_scope;
-		uint32_t vd1_afbc_size_out;
-		uint32_t vd1_afbc_pixel_hor_scope;
-		uint32_t vd1_afbc_pixel_ver_scope;
-		uint32_t vd1_afbc_size_in;
-		uint32_t vpp_pic_in_height;
-		uint32_t vpp_postblend_vd1_h_start_end;
-		uint32_t vpp_postblend_vd1_v_start_end;
-		uint32_t vpp_hsc_region12_startp;
-		uint32_t vpp_hsc_region34_startp;
-		uint32_t vpp_hsc_region4_endp;
-		uint32_t vpp_hsc_start_phase_step;
-		uint32_t vpp_hsc_region1_phase_slope;
-		uint32_t vpp_hsc_region3_phase_slope;
-		uint32_t vpp_line_in_length;
-		uint32_t vpp_preblend_h_size;
-		uint32_t vpp_vsc_region12_startp;
-		uint32_t vpp_vsc_region34_startp;
-		uint32_t vpp_vsc_region4_endp;
-		uint32_t vpp_vsc_start_phase_step;
-		uint32_t vpp_vsc_ini_phase;
-		uint32_t vpp_vsc_phase_ctrl;
-		uint32_t vpp_hsc_phase_ctrl;
-		uint32_t vpp_blend_vd2_h_start_end;
-		uint32_t vpp_blend_vd2_v_start_end;
-	} viu;
+	struct meson_vpu_pipeline *pipelines;
+	u32 num_pipelines;
 
+	/* Components Data */
 	struct {
 		unsigned int current_mode;
 		bool hdmi_repeat;
@@ -187,13 +106,6 @@ struct meson_drm {
 		uint32_t *addr;
 		unsigned int offset;
 	} rdma;
-
-	struct {
-		struct meson_afbcd_ops *ops;
-		u64 modifier;
-		u32 format;
-		u32 aligned_height;
-	} afbcd;
 };
 
 static inline int meson_vpu_is_compatible(struct meson_drm *priv,
diff --git a/drivers/gpu/drm/meson/meson_viu.c b/drivers/gpu/drm/meson/meson_viu.c
index 29562da3efa1..e4fe786d86ad 100644
--- a/drivers/gpu/drm/meson/meson_viu.c
+++ b/drivers/gpu/drm/meson/meson_viu.c
@@ -340,79 +340,6 @@ void meson_viu_osd1_reset(struct meson_drm *priv)
 	meson_viu_load_matrix(priv);
 }
 
-#define OSD1_MALI_ORDER_ABGR				\
-	(FIELD_PREP(VIU_OSD1_MALI_AFBCD_A_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_A) |		\
-	 FIELD_PREP(VIU_OSD1_MALI_AFBCD_B_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_B) |		\
-	 FIELD_PREP(VIU_OSD1_MALI_AFBCD_G_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_G) |		\
-	 FIELD_PREP(VIU_OSD1_MALI_AFBCD_R_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_R))
-
-#define OSD1_MALI_ORDER_ARGB				\
-	(FIELD_PREP(VIU_OSD1_MALI_AFBCD_A_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_A) |		\
-	 FIELD_PREP(VIU_OSD1_MALI_AFBCD_B_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_R) |		\
-	 FIELD_PREP(VIU_OSD1_MALI_AFBCD_G_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_G) |		\
-	 FIELD_PREP(VIU_OSD1_MALI_AFBCD_R_REORDER,	\
-		    VIU_OSD1_MALI_REORDER_B))
-
-void meson_viu_g12a_enable_osd1_afbc(struct meson_drm *priv)
-{
-	u32 afbc_order = OSD1_MALI_ORDER_ARGB;
-
-	/* Enable Mali AFBC Unpack */
-	writel_bits_relaxed(VIU_OSD1_MALI_UNPACK_EN,
-			    VIU_OSD1_MALI_UNPACK_EN,
-			    priv->io_base + _REG(VIU_OSD1_MALI_UNPACK_CTRL));
-
-	switch (priv->afbcd.format) {
-	case DRM_FORMAT_XBGR8888:
-	case DRM_FORMAT_ABGR8888:
-		afbc_order = OSD1_MALI_ORDER_ABGR;
-		break;
-	}
-
-	/* Setup RGBA Reordering */
-	writel_bits_relaxed(VIU_OSD1_MALI_AFBCD_A_REORDER |
-			    VIU_OSD1_MALI_AFBCD_B_REORDER |
-			    VIU_OSD1_MALI_AFBCD_G_REORDER |
-			    VIU_OSD1_MALI_AFBCD_R_REORDER,
-			    afbc_order,
-			    priv->io_base + _REG(VIU_OSD1_MALI_UNPACK_CTRL));
-
-	/* Select AFBCD path for OSD1 */
-	writel_bits_relaxed(OSD_PATH_OSD_AXI_SEL_OSD1_AFBCD,
-			    OSD_PATH_OSD_AXI_SEL_OSD1_AFBCD,
-			    priv->io_base + _REG(OSD_PATH_MISC_CTRL));
-}
-
-void meson_viu_g12a_disable_osd1_afbc(struct meson_drm *priv)
-{
-	/* Disable AFBCD path for OSD1 */
-	writel_bits_relaxed(OSD_PATH_OSD_AXI_SEL_OSD1_AFBCD, 0,
-			    priv->io_base + _REG(OSD_PATH_MISC_CTRL));
-
-	/* Disable AFBCD unpack */
-	writel_bits_relaxed(VIU_OSD1_MALI_UNPACK_EN, 0,
-			    priv->io_base + _REG(VIU_OSD1_MALI_UNPACK_CTRL));
-}
-
-void meson_viu_gxm_enable_osd1_afbc(struct meson_drm *priv)
-{
-	writel_bits_relaxed(MALI_AFBC_MISC, FIELD_PREP(MALI_AFBC_MISC, 0x90),
-			    priv->io_base + _REG(VIU_MISC_CTRL1));
-}
-
-void meson_viu_gxm_disable_osd1_afbc(struct meson_drm *priv)
-{
-	writel_bits_relaxed(MALI_AFBC_MISC, FIELD_PREP(MALI_AFBC_MISC, 0x00),
-			    priv->io_base + _REG(VIU_MISC_CTRL1));
-}
-
 void meson_viu_init(struct meson_drm *priv)
 {
 	uint32_t reg;
@@ -495,29 +422,5 @@ void meson_viu_init(struct meson_drm *priv)
 
 		writel_bits_relaxed(DOLBY_BYPASS_EN(0xc), DOLBY_BYPASS_EN(0xc),
 				    priv->io_base + _REG(DOLBY_PATH_CTRL));
-
-		meson_viu_g12a_disable_osd1_afbc(priv);
-
-		/* OSD2 uses the canvas path without its scaler or AFBC decoder. */
-		writel_relaxed(0, priv->io_base + _REG(OSD2_SC_CTRL0));
-		writel_relaxed(0, priv->io_base + _REG(OSD2_VSC_CTRL0));
-		writel_relaxed(0, priv->io_base + _REG(OSD2_HSC_CTRL0));
-		writel_relaxed(0, priv->io_base + _REG(VIU_OSD2_DIMM_CTRL));
-		writel_bits_relaxed(OSD_PATH_OSD_AXI_SEL_OSD2_AFBCD, 0,
-				    priv->io_base + _REG(OSD_PATH_MISC_CTRL));
-		writel_bits_relaxed(VIU_OSD1_MALI_UNPACK_EN |
-				    OSD_MALI_ALPHA_DIV_EN |
-				    OSD_MALI_ALPHA_DIV_CLK_GATE |
-				    OSD_MALI_ALPHA_MAPPING, 0,
-				    priv->io_base + _REG(VIU_OSD2_MALI_UNPACK_CTRL));
 	}
-
-	if (meson_vpu_is_compatible(priv, VPU_COMPATIBLE_GXM))
-		meson_viu_gxm_disable_osd1_afbc(priv);
-
-	priv->viu.osd[0].enabled = false;
-	priv->viu.osd[0].commit = false;
-	priv->viu.osd[1].enabled = false;
-	priv->viu.osd[1].commit = false;
-	priv->viu.osd1_interlace = false;
 }

-- 
2.53.0

