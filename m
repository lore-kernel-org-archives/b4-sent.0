From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 14 Dec 2026 23:05:20 +0100
Subject: [PATCH v5 2/4] drm/msm/dp: manage HPD_REFTIMER across AUX enable
 and disable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-drm-msm-dp-aux-resume-v5-2-335e447a02e4@gmail.com>
References: <20261214-drm-msm-dp-aux-resume-v5-0-335e447a02e4@gmail.com>
In-Reply-To: <20261214-drm-msm-dp-aux-resume-v5-0-335e447a02e4@gmail.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, Sean Paul <sean@poorly.run>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797286058; l=3215;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=myWyk6Rmz5/4/jP+ZvkEpROWl+I8ZPZujnZJbxN/Dyw=;
 b=W+9s+DpcdNydmUf+g5V4lXKPwfT8UZPv0LCcFKH8i6lTzSweZkdIRN/WNJ68E2Hk5HBX/3wVG
 gCpnzBIhOM0DNtxVoebThlBG/GlOR1bmede93nphRN50pZ2J+1P7cBg
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

DP_DP_HPD_REFTIMER_ENABLE clocks the 1us reference timer used by hardware
AUX transaction timeouts as well as internal HPD debounce. Currently it is
only enabled in msm_dp_aux_hpd_enable() and cleared in
msm_dp_aux_hpd_disable().

On platforms using an external HPD bridge (such as Microsoft Surface Pro X
/ SC8180X), msm_dp_aux_hpd_enable() is never called, leaving the reference
timer disabled after runtime PM or s2idle power collapse. Conversely,
msm_dp_aux_hpd_disable() runs before AUX host teardown and stops the timer
while AUX transactions may still be issued.

Since msm_dp_aux_init() always precedes msm_dp_aux_hpd_enable() and
msm_dp_aux_deinit() always follows msm_dp_aux_hpd_disable(), move
DP_DP_HPD_REFTIMER_ENABLE management into msm_dp_aux_enable() and
msm_dp_aux_disable().

Fixes: a8e981ac2d0e ("drm/msm/dp: enable HDP plugin/unplugged interrupts at hpd_enable/disable")
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/gpu/drm/msm/dp/dp_aux.c | 23 ++++++++++-------------
 1 file changed, 10 insertions(+), 13 deletions(-)

diff --git a/drivers/gpu/drm/msm/dp/dp_aux.c b/drivers/gpu/drm/msm/dp/dp_aux.c
index c48e19f0b632..f16717fb328c 100644
--- a/drivers/gpu/drm/msm/dp/dp_aux.c
+++ b/drivers/gpu/drm/msm/dp/dp_aux.c
@@ -90,7 +90,11 @@ static void msm_dp_aux_reset(struct msm_dp_aux_private *aux)
 
 static void msm_dp_aux_enable(struct msm_dp_aux_private *aux)
 {
-	u32 aux_ctrl;
+	u32 aux_ctrl, reftimer;
+
+	reftimer = msm_dp_read_aux(aux, REG_DP_DP_HPD_REFTIMER);
+	reftimer |= DP_DP_HPD_REFTIMER_ENABLE;
+	msm_dp_write_aux(aux, REG_DP_DP_HPD_REFTIMER, reftimer);
 
 	aux_ctrl = msm_dp_read_aux(aux, REG_DP_AUX_CTRL);
 
@@ -103,11 +107,15 @@ static void msm_dp_aux_enable(struct msm_dp_aux_private *aux)
 
 static void msm_dp_aux_disable(struct msm_dp_aux_private *aux)
 {
-	u32 aux_ctrl;
+	u32 aux_ctrl, reftimer;
 
 	aux_ctrl = msm_dp_read_aux(aux, REG_DP_AUX_CTRL);
 	aux_ctrl &= ~DP_AUX_CTRL_ENABLE;
 	msm_dp_write_aux(aux, REG_DP_AUX_CTRL, aux_ctrl);
+
+	reftimer = msm_dp_read_aux(aux, REG_DP_DP_HPD_REFTIMER);
+	reftimer &= ~DP_DP_HPD_REFTIMER_ENABLE;
+	msm_dp_write_aux(aux, REG_DP_DP_HPD_REFTIMER, reftimer);
 }
 
 static int msm_dp_aux_wait_for_hpd_connect_state(struct msm_dp_aux_private *aux,
@@ -599,12 +607,6 @@ void msm_dp_aux_hpd_enable(struct drm_dp_aux *msm_dp_aux)
 {
 	struct msm_dp_aux_private *aux =
 		container_of(msm_dp_aux, struct msm_dp_aux_private, msm_dp_aux);
-	u32 reg;
-
-	/* Configure REFTIMER and enable it */
-	reg = msm_dp_read_aux(aux, REG_DP_DP_HPD_REFTIMER);
-	reg |= DP_DP_HPD_REFTIMER_ENABLE;
-	msm_dp_write_aux(aux, REG_DP_DP_HPD_REFTIMER, reg);
 
 	/* Enable HPD */
 	msm_dp_write_aux(aux, REG_DP_DP_HPD_CTRL, DP_DP_HPD_CTRL_HPD_EN);
@@ -614,11 +616,6 @@ void msm_dp_aux_hpd_disable(struct drm_dp_aux *msm_dp_aux)
 {
 	struct msm_dp_aux_private *aux =
 		container_of(msm_dp_aux, struct msm_dp_aux_private, msm_dp_aux);
-	u32 reg;
-
-	reg = msm_dp_read_aux(aux, REG_DP_DP_HPD_REFTIMER);
-	reg &= ~DP_DP_HPD_REFTIMER_ENABLE;
-	msm_dp_write_aux(aux, REG_DP_DP_HPD_REFTIMER, reg);
 
 	msm_dp_write_aux(aux, REG_DP_DP_HPD_CTRL, 0);
 }

-- 
2.56.1

