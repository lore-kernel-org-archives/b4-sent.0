From: Erik Peterson <emcp@enser.io>
Date: Tue, 22 Dec 2026 23:56:59 +0000
Subject: [PATCH] drm/msm/mdp5: Assign new pipes to planes restored on
 resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-drm-msm-mdp5-resume-pipes-v1-1-cf97703e117b@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOQQrCMBBFr1KydrCNpqBXkS6SZjQjNA0zqVRK7
 26iuJjF+3zen00JMqGoa7MpxhcJzbFAd2jUGGx8IJAvrHSr+07rDtwZPE8wSTmfDDDKMiEkSih
 wQWtMb7Q/ta0qisR4p/Wrvw0/lsU9cczVWRvOCoJjG8dQo4rHiGuG/2AtBZI887s+ue/7B/NwP
 yi0AAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797983829; l=5246;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=k51VVeYzSmI4zTvY949X5TaIZtqLVUfvdGrKoy+oiOM=;
 b=8ptFa6EeCpIQhXkbgmtEqYrVrCjPEpcVrVlIcpahSJ9EwYC1QvvLuldAt3FiY0HSxeNvLsbBK
 KUZv1PUm/qZDHM5sF3SUNmLwX0+kD4c6zRSizj3sZ9M41XVch7UkW0y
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

Keep a pipe only while the global state still assigns it to the plane,
and assign new pipes otherwise. A pipe the plane no longer owns is not
released.

Fixes: ec446d09366c ("drm/msm: call drm_atomic_helper_suspend() and drm_atomic_helper_resume()")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on an LG Nexus 5 (MDP5 v1.2, video-mode DSI panel) with
next-20261221 plus the pending MSM8974 IOMMU series [1], which the
display needs, and other Nexus 5 fixes. Without this patch, the first of
three s2idle cycles succeeded and the other two failed as above. With it,
10 of 10 short cycles (1 to 6 s) succeeded and the panel came back.

[1] https://lore.kernel.org/r/20261219-msm8974-iommu-upstream-v2-0-12882002dc07@oss.qualcomm.com
---
 drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.c  | 17 +++++++++++++++++
 drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.h  |  2 ++
 drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c | 24 ++++++++++++++++++++++++
 3 files changed, 43 insertions(+)

diff --git a/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.c b/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.c
index b830910a1619..fba2ab4f65a2 100644
--- a/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.c
+++ b/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.c
@@ -119,6 +119,23 @@ int mdp5_pipe_assign(struct drm_atomic_commit *s, struct drm_plane *plane,
 	return 0;
 }
 
+/*
+ * Whether the committed global state still assigns @hwpipe to @plane. A NULL
+ * @hwpipe is trivially owned.
+ */
+bool mdp5_pipe_owned_by(struct mdp5_kms *mdp5_kms, struct drm_plane *plane,
+			struct mdp5_hw_pipe *hwpipe)
+{
+	struct mdp5_global_state *state;
+
+	if (!hwpipe)
+		return true;
+
+	state = mdp5_get_existing_global_state(mdp5_kms);
+
+	return state->hwpipe.hwpipe_to_plane[hwpipe->idx] == plane;
+}
+
 int mdp5_pipe_release(struct drm_atomic_commit *s, struct mdp5_hw_pipe *hwpipe)
 {
 	struct msm_drm_private *priv = s->dev->dev_private;
diff --git a/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.h b/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.h
index 37485d2fdeba..a99fcb029a8e 100644
--- a/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.h
+++ b/drivers/gpu/drm/msm/disp/mdp5/mdp5_pipe.h
@@ -38,6 +38,8 @@ int mdp5_pipe_assign(struct drm_atomic_commit *s, struct drm_plane *plane,
 		     struct mdp5_hw_pipe **hwpipe,
 		     struct mdp5_hw_pipe **r_hwpipe);
 int mdp5_pipe_release(struct drm_atomic_commit *s, struct mdp5_hw_pipe *hwpipe);
+bool mdp5_pipe_owned_by(struct mdp5_kms *mdp5_kms, struct drm_plane *plane,
+			struct mdp5_hw_pipe *hwpipe);
 
 struct mdp5_hw_pipe *mdp5_pipe_init(struct drm_device *dev,
 		enum mdp5_pipe pipe,
diff --git a/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c b/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c
index 7e878c698247..213628909d53 100644
--- a/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c
+++ b/drivers/gpu/drm/msm/disp/mdp5/mdp5_plane.c
@@ -260,6 +260,20 @@ static int mdp5_plane_atomic_check_with_state(struct drm_crtc_state *crtc_state,
 				new_hwpipe = true;
 		}
 
+		/*
+		 * The plane state can name pipes that the global state no
+		 * longer assigns to this plane: drm_atomic_helper_resume()
+		 * commits the plane states saved at suspend, after the
+		 * suspend commit released their pipes. Such pipes are neither
+		 * ours to keep nor ours to release, so assign new ones.
+		 */
+		if (!mdp5_pipe_owned_by(mdp5_kms, plane, mdp5_state->hwpipe) ||
+		    !mdp5_pipe_owned_by(mdp5_kms, plane, mdp5_state->r_hwpipe)) {
+			mdp5_state->hwpipe = NULL;
+			mdp5_state->r_hwpipe = NULL;
+			new_hwpipe = true;
+		}
+
 		/* (re)assign hwpipe if needed, otherwise keep old one: */
 		if (new_hwpipe) {
 			/* TODO maybe we want to re-assign hwpipe sometimes
@@ -304,6 +318,16 @@ static int mdp5_plane_atomic_check_with_state(struct drm_crtc_state *crtc_state,
 
 		}
 	} else {
+		struct mdp5_kms *mdp5_kms = get_kms(plane);
+
+		/* see above: pipes we no longer own are only forgotten */
+		if (!mdp5_pipe_owned_by(mdp5_kms, plane, mdp5_state->hwpipe) ||
+		    !mdp5_pipe_owned_by(mdp5_kms, plane, mdp5_state->r_hwpipe)) {
+			mdp5_state->hwpipe = NULL;
+			mdp5_state->r_hwpipe = NULL;
+			return 0;
+		}
+
 		ret = mdp5_pipe_release(state->state, mdp5_state->hwpipe);
 		if (ret)
 			return ret;

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261221-b4-drm-msm-mdp5-resume-pipes-9ea55652d300

Best regards,
--  
Erik Peterson <emcp@enser.io>

