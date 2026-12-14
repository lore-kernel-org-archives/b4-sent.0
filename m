From: Devon Openheim <devopenm@proton.me>
Date: Mon, 14 Dec 2026 14:51:24 +0100
Subject: [PATCH v2] drm/msm/mdp5: clear stale CTL staging on disable and
 flush before enable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-mdp5-ctl-clear-v2-1-315aafa80a13@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Oyw6CMBBFf4V07RBailVX/odh0ccoNdCStjYaw
 r9Lce/y3LlzZhYSMViM5FItJGC20Xq3ATtURA/SPRCs2Ziwhh0poxwUh8nMHeg0gh5RBpBN2xl
 DNWVMkW1vDni37915638cX+qJOhVRaSgZEVSQTg8lyqLmELSAkpf5YGPy4bM/lWnx/LufKVAwV
 LRMnJtTx9V1Dj55V09I+nVdv2NAIxjkAAAA
X-Change-ID: 20261214-b4-mdp5-ctl-clear-a035dd1c122b
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797256283; l=4202;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=23NnND6O4y4jxf5e3bceZJdE7cVdX4acaJ3qzleStVM=;
 b=Jch4PIw5hLxmiq7ip7RgtLd4eiD4AUSc3hx4hpUMQEyln5a43ZmWAQUuRbD05EZnyJyIRgDN8
 jwXR2QwfXejCj5fobLdAXhZK0MA1J6hz4DVOV4PlWYZ0M/qdC2xrIP+
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When waking a video-mode CRTC from DPMS off, mdp5_vid_encoder_enable()
starts the interface timing engine before drm_atomic_helper_commit_planes()
updates the SSPP source address and flushes the new framebuffer. If the
CTL layer staging registers still reference the previous SSPP whose
framebuffer IOVA was unpinned while blanked, Frame 0 triggers a burst of
SMMU context faults followed by an interface underrun (0x04000000).

Clear CTL layer staging to border-out in mdp5_crtc_atomic_disable()
before pm_runtime_put_sync() so stale SSPP references are cleared when
disabling the CRTC rather than overwriting freshly staged planes in
mdp5_crtc_atomic_enable(). Also call mdp5_ctl_commit(..., true) before
enabling REG_MDP5_INTF_TIMING_ENGINE_EN in mdp5_vid_encoder_enable() so
the flushed pipeline state takes effect before Frame 0 scanout begins.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Changes in v2:
- Move CTL border-out staging clear and flush from mdp5_crtc_atomic_enable()
  to mdp5_crtc_atomic_disable() before pm_runtime_put_sync() so modeset+plane
  commits do not have freshly staged planes overwritten.
- Flush mdp5_ctl_commit(..., true) in mdp5_vid_encoder_enable() before
  enabling REG_MDP5_INTF_TIMING_ENGINE_EN so Frame 0 sees the flushed
  pipeline state.
- Link to v1: https://patch.msgid.link/20261214-b4-mdp5-ctl-clear-v1-1-d1732790854b@proton.me

To: Rob Clark <robin.clark@oss.qualcomm.com>
To: Dmitry Baryshkov <lumag@kernel.org>
To: Abhinav Kumar <abhinav.kumar@linux.dev>
To: Jessica Zhang <jesszhan0024@gmail.com>
To: Sean Paul <sean@poorly.run>
To: Marijn Suijten <marijn.suijten@somainline.org>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org
Cc: dri-devel@lists.freedesktop.org
Cc: freedreno@lists.freedesktop.org
---
 drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c    | 18 ++++++++++++++++++
 drivers/gpu/drm/msm/disp/mdp5/mdp5_encoder.c |  2 +-
 2 files changed, 19 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c b/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c
index 1e1fff373..a5c6b7547 100644
--- a/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c
+++ b/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c
@@ -505,6 +505,24 @@ static void mdp5_crtc_atomic_disable(struct drm_crtc *crtc,
 		mdp_irq_unregister(&mdp5_kms->base, &mdp5_crtc->pp_done);
 
 	mdp_irq_unregister(&mdp5_kms->base, &mdp5_crtc->err);
+
+	/*
+	 * Clear CTL layer staging to border-out while the CRTC is disabled
+	 * so a subsequent DPMS wake cannot fetch from a previously unpinned
+	 * framebuffer IOVA before new planes are staged.
+	 */
+	if (mdp5_cstate->ctl && mdp5_cstate->pipeline.mixer) {
+		u32 flush_mask = mdp_ctl_flush_mask_lm(mdp5_cstate->pipeline.mixer->lm);
+
+		if (mdp5_cstate->pipeline.r_mixer)
+			flush_mask |= mdp_ctl_flush_mask_lm(mdp5_cstate->pipeline.r_mixer->lm);
+
+		mdp5_ctl_blend(mdp5_cstate->ctl, &mdp5_cstate->pipeline,
+			       NULL, NULL, 0, MDP5_CTL_BLEND_OP_FLAG_BORDER_OUT);
+		mdp5_ctl_commit(mdp5_cstate->ctl, &mdp5_cstate->pipeline,
+				flush_mask, true);
+	}
+
 	pm_runtime_put_sync(dev);
 
 	if (crtc->state->event && !crtc->state->active) {
diff --git a/drivers/gpu/drm/msm/disp/mdp5/mdp5_encoder.c b/drivers/gpu/drm/msm/disp/mdp5/mdp5_encoder.c
index eaba3b2d7..1a93c5400 100644
--- a/drivers/gpu/drm/msm/disp/mdp5/mdp5_encoder.c
+++ b/drivers/gpu/drm/msm/disp/mdp5/mdp5_encoder.c
@@ -164,10 +164,10 @@ static void mdp5_vid_encoder_enable(struct drm_encoder *encoder)
 	if (WARN_ON(mdp5_encoder->enabled))
 		return;
 
+	mdp5_ctl_commit(ctl, pipeline, mdp_ctl_flush_mask_encoder(intf), true);
 	spin_lock_irqsave(&mdp5_encoder->intf_lock, flags);
 	mdp5_write(mdp5_kms, REG_MDP5_INTF_TIMING_ENGINE_EN(intfn), 1);
 	spin_unlock_irqrestore(&mdp5_encoder->intf_lock, flags);
-	mdp5_ctl_commit(ctl, pipeline, mdp_ctl_flush_mask_encoder(intf), true);
 
 	mdp5_ctl_set_encoder_state(ctl, pipeline, true);
 

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261214-b4-mdp5-ctl-clear-a035dd1c122b

Best regards,
--  
Devon Openheim <devopenm@proton.me>

