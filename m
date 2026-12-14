From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 14 Dec 2026 23:05:22 +0100
Subject: [PATCH v5 4/4] drm/msm/dp: reset AUX controller on hardware
 DP_AUX_ERR_TOUT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-drm-msm-dp-aux-resume-v5-4-335e447a02e4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797286058; l=1436;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=E2pqEOCM4F4OEmdwENQcwZT9Dr9yzFVjJWB4rvfuB7s=;
 b=oc3lh15+Lf5jMCYT/nxaAXOBDGrbDFcCQrg4n2e94OirnMOYObs0CrcSoUD30rY0FMG+zEys+
 fXlfLE66b45CA5IoDY4m9ScbklqEPY15nrJmY/hOqPQNSPs3E+STfrm
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an AUX transaction ends with a hardware timeout interrupt
(DP_AUX_ERR_TOUT), msm_dp_aux_cmd_fifo_tx() returns without hitting the
software completion timeout, so msm_dp_aux_transfer() takes the
non-error branch and returns -ETIMEDOUT without resetting the AUX
controller. Only software completion timeouts reset it today.

Reset the AUX controller on hardware timeouts as well, under the same
msm_dp_aux_should_reset() condition. Keep the periodic phy_calibrate()
limited to the existing software timeout path: a DPCD access can time
out after msm_dp_display_unprepare() has already exited the PHY, and
calibrating an exited PHY would write to unclocked registers.

Fixes: 0b324564ff74 ("drm/msm/dp: reset aux controller after dp_aux_cmd_fifo_tx() failed.")
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/gpu/drm/msm/dp/dp_aux.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/gpu/drm/msm/dp/dp_aux.c b/drivers/gpu/drm/msm/dp/dp_aux.c
index 41586c634b82..caa2a3dc7da0 100644
--- a/drivers/gpu/drm/msm/dp/dp_aux.c
+++ b/drivers/gpu/drm/msm/dp/dp_aux.c
@@ -454,6 +454,9 @@ static ssize_t msm_dp_aux_transfer(struct drm_dp_aux *msm_dp_aux,
 			break;
 		case DP_AUX_ERR_TOUT:
 			ret = -ETIMEDOUT;
+			/* A hardware timeout can leave the AUX controller stuck too */
+			if (msm_dp_aux_should_reset(aux))
+				msm_dp_aux_reset(aux);
 			break;
 		}
 	}

-- 
2.56.1

