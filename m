From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 14 Dec 2026 23:05:21 +0100
Subject: [PATCH v5 3/4] drm/msm/dp: allow AUX reset when internal HPD is
 not used
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-drm-msm-dp-aux-resume-v5-3-335e447a02e4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797286058; l=2724;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=h3UrH4HyiORW0YZpowRs5Wmyx5j8n6mcSQdv7kS6OTc=;
 b=K6jnwSyVyafj+7mPKj+IBFaDR0gWVG9LjjBh0Z4D1sZ8D/O8GbSyxTlqJ1mA4eIR/IPx79y2i
 bfbFZaD5YNRBAIeTgkceJeHmVm1kpdr1phQeOF8gkB58SFaOAmMV/vB
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

msm_dp_aux_transfer() only resets the AUX controller after a failed
transfer when msm_dp_aux_is_link_connected() returns true. However,
msm_dp_aux_is_link_connected() inspects REG_DP_DP_HPD_INT_STATUS, which
always reports disconnected on eDP panels without internal HPD wired and on
DP ports driven via an external HPD bridge (drm_bridge_hpd_notify()).

Introduce msm_dp_aux_should_reset() to allow resetting the AUX controller
on eDP unconditionally, check msm_dp_aux_is_link_connected() when internal
HPD_CTRL is enabled, and otherwise fall back to aux->enable_xfers.

Fixes: 0b324564ff74 ("drm/msm/dp: reset aux controller after dp_aux_cmd_fifo_tx() failed.")
Fixes: 542b37efc20e ("drm/msm/dp: Implement hpd_notify()")
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/gpu/drm/msm/dp/dp_aux.c | 17 ++++++++++++++---
 1 file changed, 14 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/msm/dp/dp_aux.c b/drivers/gpu/drm/msm/dp/dp_aux.c
index f16717fb328c..41586c634b82 100644
--- a/drivers/gpu/drm/msm/dp/dp_aux.c
+++ b/drivers/gpu/drm/msm/dp/dp_aux.c
@@ -118,6 +118,17 @@ static void msm_dp_aux_disable(struct msm_dp_aux_private *aux)
 	msm_dp_write_aux(aux, REG_DP_DP_HPD_REFTIMER, reftimer);
 }
 
+static bool msm_dp_aux_should_reset(struct msm_dp_aux_private *aux)
+{
+	if (aux->is_edp)
+		return true;
+
+	if (msm_dp_read_aux(aux, REG_DP_DP_HPD_CTRL) & DP_DP_HPD_CTRL_HPD_EN)
+		return msm_dp_aux_is_link_connected(&aux->msm_dp_aux);
+
+	return READ_ONCE(aux->enable_xfers);
+}
+
 static int msm_dp_aux_wait_for_hpd_connect_state(struct msm_dp_aux_private *aux,
 					     unsigned long wait_us)
 {
@@ -395,7 +406,7 @@ static ssize_t msm_dp_aux_transfer(struct drm_dp_aux *msm_dp_aux,
 	 * can end up with long timeouts if someone tries to access the DP AUX
 	 * character device when no DP device is connected.
 	 */
-	if (!aux->is_edp && !aux->enable_xfers) {
+	if (!aux->is_edp && !READ_ONCE(aux->enable_xfers)) {
 		ret = -ENXIO;
 		goto exit;
 	}
@@ -422,7 +433,7 @@ static ssize_t msm_dp_aux_transfer(struct drm_dp_aux *msm_dp_aux,
 				phy_calibrate(aux->phy);
 		}
 		/* reset aux if link is in connected state */
-		if (msm_dp_aux_is_link_connected(msm_dp_aux))
+		if (msm_dp_aux_should_reset(aux))
 			msm_dp_aux_reset(aux);
 	} else {
 		aux->retry_cnt = 0;
@@ -514,7 +525,7 @@ void msm_dp_aux_enable_xfers(struct drm_dp_aux *msm_dp_aux, bool enabled)
 	struct msm_dp_aux_private *aux;
 
 	aux = container_of(msm_dp_aux, struct msm_dp_aux_private, msm_dp_aux);
-	aux->enable_xfers = enabled;
+	WRITE_ONCE(aux->enable_xfers, enabled);
 }
 
 void msm_dp_aux_reconfig(struct drm_dp_aux *msm_dp_aux)

-- 
2.56.1

