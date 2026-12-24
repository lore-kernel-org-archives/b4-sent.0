From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:21:37 +0000
Subject: [PATCH v2] drm/msm/mdp5: Assign new pipes to planes restored on
 resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-drm-msm-mdp5-resume-pipes-v2-1-90b1f682e7ca@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32PQQ6CMBBFr2K6drQtFoIr72FY0HaQmlBIBwiGc
 HdbDFsXs3iTnzd/VkYYHBK7n1YWcHbkeh9Bnk/MtLV/ITgbmUkucyGlAH0DGzroKI4dFASkqUM
 Y3IAEJdZK5UrajHMWFUPAxi27/ln9mCb9RjMmZ0romhB0qL1p0yrh1eMywnEwhVpHYx8+e8lZJ
 NnRR/7vMwsQYJqyKHiGQhT6gT4+fHE9q7Zt+wLhYTbY/gAAAA==
X-Change-ID: 20261221-b4-drm-msm-mdp5-resume-pipes-9ea55652d300
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>
Cc: Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Daniel Mack <daniel@zonque.org>, linux-arm-msm@vger.kernel.org, 
 dri-devel@lists.freedesktop.org, freedreno@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082500; l=3303;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=CKBeRdhDAAAudv29VNdQoN8uzaNhtI0hIghtxVSzc/o=;
 b=Y7Nfbo7bJArFiSosg9ZooRQVuU23uPZQjEYm06l3UOZBRXz4iVVWNQbxrQxlEeVDxwFe4rIoJ
 HffrSnEXOZ9Ccd1AgGhGObGMomvHIxc8redWERIyGgyEFskHtVVhgyO
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_atomic_helper_suspend() commits a state with all planes disabled,
which releases their hardware pipes in the MDP5 global state.
drm_atomic_helper_resume() then commits the plane states saved before
that, and these still point at the released pipes. The plane check
keeps a pipe the plane state already has, so after resume the planes
scan out from pipes that the global state records as free. Another
plane can then be given the same pipe, and the next suspend releases
a pipe that no plane owns:

  WARNING: drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.c:138 at mdp5_pipe_release+0xf8/0x104
  msm_mdp fd900100.display-controller: PM: device_prepare(): msm_kms_pm_prepare returns -22

On an LG Nexus 5 (MDP5 v1.2) every system suspend after the first one
fails this way.

When checking a duplicated state, take the pipes from the current plane
state instead of the saved one. After a suspend it has none, so the
check assigns new pipes.

Fixes: ec446d09366c ("drm/msm: call drm_atomic_helper_suspend() and drm_atomic_helper_resume()")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on an LG Nexus 5 (MDP5 v1.2, video-mode DSI panel) with
next-20261221 plus the pending MSM8974 IOMMU series v3 [1], which the
display needs, and other Nexus 5 fixes. 10 of 10 s2idle cycles with the
screen on and 3 of 3 with it off succeeded without the warning, and the
plane had a pipe again each time the screen was on. Without a fix, tested
with v2 of that series, the first of three cycles succeeded and the other
two failed as above.

[1] https://lore.kernel.org/r/20261223-msm8974-iommu-upstream-v3-0-4a3c5e71e61f@oss.qualcomm.com
---
Changes in v2:
- When checking a duplicated state, take the pipes from the current plane
  state instead of looking them up in the global state. That lookup did
  not hold the global state's lock and could use it after free (Sashiko)
- Both pipes now always come from the same state, so neither can be
  leaked (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261222-b4-drm-msm-mdp5-resume-pipes-v1-1-cf97703e117b@enser.io
---
 drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c | 14 ++++++++++++++
 1 file changed, 14 insertions(+)

diff --git a/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c b/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c
index 7e878c698247..3ee19561e0cc 100644
--- a/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c
+++ b/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c
@@ -336,6 +336,20 @@ static int mdp5_plane_atomic_check(struct drm_plane *plane,
 	if (WARN_ON(!crtc_state))
 		return -EINVAL;
 
+	/*
+	 * A duplicated state holds the pipes the plane had when it was saved.
+	 * Suspend has released those since, so go by the current plane state.
+	 */
+	if (state->duplicated) {
+		struct mdp5_plane_state *old_state =
+					to_mdp5_plane_state(old_plane_state);
+		struct mdp5_plane_state *new_state =
+					to_mdp5_plane_state(new_plane_state);
+
+		new_state->hwpipe = old_state->hwpipe;
+		new_state->r_hwpipe = old_state->r_hwpipe;
+	}
+
 	return mdp5_plane_atomic_check_with_state(crtc_state, new_plane_state);
 }
 

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261221-b4-drm-msm-mdp5-resume-pipes-9ea55652d300

Best regards,
--  
Erik Peterson <emcp@enser.io>

