From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Sun, 06 Dec 2026 20:30:21 +0100
Subject: [PATCH v4 4/4] drm/msm/dp: reset and recalibrate AUX on hardware
 DP_AUX_ERR_TOUT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-drm-msm-dp-aux-resume-v4-4-d5de744e8e45@gmail.com>
References: <20261206-drm-msm-dp-aux-resume-v4-0-d5de744e8e45@gmail.com>
In-Reply-To: <20261206-drm-msm-dp-aux-resume-v4-0-d5de744e8e45@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585420; l=1385;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=rj3wffNSLJ6vHY3UpO/6OXb+QwkF0npBycIR8Np3bW4=;
 b=BwisO+GptYECOWBllWS0PJF8AT20Zy7fvE950NPgkSQGiRx77mYdoRlE3iE5siDSrm61aLBd0
 iNbDsOyJntoA1wp2HQyw/fU5Qa5G+KS9V5KSbGXXAv5uYykSkqTcBPp
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an AUX transaction signals a hardware timeout interrupt
(DP_AUX_ERR_TOUT), msm_dp_aux_cmd_fifo_tx() completes without hitting a
software completion timeout and returns 0. msm_dp_aux_transfer() then
takes the non-error branch, resets aux->retry_cnt to 0, and returns
-ETIMEDOUT without calibrating the PHY or resetting the AUX controller.

Convert hardware DP_AUX_ERR_TOUT completions to -ETIMEDOUT before the
ret < 0 check so hardware AUX timeouts go through retry accounting,
periodic phy_calibrate(), and msm_dp_aux_reset() just like software
completion timeouts.

Fixes: e305f678e987 ("drm/msm/dp: Handle aux timeouts, nacks, defers")
Fixes: 0b324564ff74 ("drm/msm/dp: reset aux controller after dp_aux_cmd_fifo_tx() failed.")
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/gpu/drm/msm/dp/dp_aux.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/gpu/drm/msm/dp/dp_aux.c b/drivers/gpu/drm/msm/dp/dp_aux.c
index 5ef67b93173b..bf27f87c1c6b 100644
--- a/drivers/gpu/drm/msm/dp/dp_aux.c
+++ b/drivers/gpu/drm/msm/dp/dp_aux.c
@@ -426,6 +426,9 @@ static ssize_t msm_dp_aux_transfer(struct drm_dp_aux *msm_dp_aux,
 	}
 
 	ret = msm_dp_aux_cmd_fifo_tx(aux, msg);
+	if (ret >= 0 && aux->aux_error_num == DP_AUX_ERR_TOUT)
+		ret = -ETIMEDOUT;
+
 	if (ret < 0) {
 		if (aux->native) {
 			aux->retry_cnt++;

-- 
2.56.1

