From: Devon Openheim <devopenm@proton.me>
Date: Mon, 14 Dec 2026 10:39:31 +0100
Subject: [PATCH] drm/msm/mdp5: clear stale CTL layer staging on CRTC enable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-mdp5-ctl-clear-v1-1-d1732790854b@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBBFr0Jm7Rg6Fkm8imHRTkepwUqmSEwId
 7fV5Xv5/22QRaNkuDQbqKwxx1cqYA4N8OjSXTCGwkAtnQ0Zi97iM8wd8jIhT+IUXXvqQjBsiDy
 U36xyi59f8zr8Ob/9Q3ipobrwLgt6dYnHqtb+aFG5x+ph379Z+98PlQAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797241170; l=2442;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=/ystsr1Nd5dr/HHUFtceriBYARlImzfXo81iL/rH7nE=;
 b=LCDVMbBX4isIzxEC2g1iklGbOqYmXaA988nat0Hi4FFo5NX1RPOFsuFL/UU3uEMbofXuwjd3k
 o5mBC8mv8krD1aqpjExu38eZz9XTFhzt2CKQYmxvMiQD2dwrnAOINjX
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When waking a video-mode CRTC from DPMS off, mdp5_encoder_enable()
starts the interface timing engine before drm_atomic_helper_commit_planes()
updates the SSPP source address and flushes the new framebuffer. If the
CTL layer staging registers still reference the previous SSPP whose
framebuffer IOVA was unpinned while blanked, Frame 0 triggers a burst of
SMMU context faults followed by an interface underrun (0x04000000).

Reset CTL layer staging to border-out in mdp5_crtc_atomic_enable() and
queue the LM/CTL flush bits so mdp5_encoder_enable() latches a clean
border frame before the timing engine begins scanning out, then let
mdp5_crtc_atomic_flush() re-stage the active planes with valid IOVAs.

Before this change, DPMS wake on motorola-montana (MSM8937, MDP5 v1.14)
produced qcom-iommu-ctx cb=21 faults and 0x04000000 underrun errors; with
this change, repeated DPMS On -> Off -> On cycles complete with zero SMMU
faults and zero underrun errors.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c b/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c
index 1e1fff373..4d081167f 100644
--- a/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c
+++ b/drivers/gpu/drm/msm/disp/mdp5/mdp5_crtc.c
@@ -570,6 +570,23 @@ static void mdp5_crtc_atomic_enable(struct drm_crtc *crtc,
 
 	mdp5_crtc_mode_set_nofb(crtc);
 
+	/*
+	 * Clear stale CTL layer staging before the encoder enables video
+	 * timing so Frame 0 on DPMS wake scans out border color instead of
+	 * fetching from a previously unpinned framebuffer IOVA.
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
+				flush_mask, false);
+	}
+
 	mdp_irq_register(&mdp5_kms->base, &mdp5_crtc->err);
 
 	if (mdp5_cstate->cmd_mode)

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261214-b4-mdp5-ctl-clear-a035dd1c122b

Best regards,
--  
Devon Openheim <devopenm@proton.me>

