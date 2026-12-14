From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 14 Dec 2026 23:05:19 +0100
Subject: [PATCH v5 1/4] drm/msm/dp: clear REG_DP_AUX_TRANS_CTRL in
 msm_dp_aux_reset()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-drm-msm-dp-aux-resume-v5-1-335e447a02e4@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797286058; l=952;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=fJaehFNouKqkkXvtu/zXv5onlS81+Lrgyrgf3MBigHQ=;
 b=p9mEnizEAg6KmISLDTPJEBRd/Z7KT32m604ZhCMGTGA0NssxdejcRvL3mc5Zh3IYAbOzTTrgH
 /dJOn/gU4eeD9FXcJcmvxTJ8TRMF7VgyV7J+LPUmS7kYkYuhUURRAlv
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

msm_dp_aux_reset() pulses DP_AUX_CTRL_RESET without clearing
REG_DP_AUX_TRANS_CTRL first, which can leave stale transaction control bits
latched across an AUX controller reset after a failed or aborted transfer.

Clear REG_DP_AUX_TRANS_CTRL before asserting DP_AUX_CTRL_RESET.

Fixes: c943b4948b58 ("drm/msm/dp: add displayPort driver support")
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/gpu/drm/msm/dp/dp_aux.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/gpu/drm/msm/dp/dp_aux.c b/drivers/gpu/drm/msm/dp/dp_aux.c
index b52393dcc067..c48e19f0b632 100644
--- a/drivers/gpu/drm/msm/dp/dp_aux.c
+++ b/drivers/gpu/drm/msm/dp/dp_aux.c
@@ -76,6 +76,8 @@ static void msm_dp_aux_reset(struct msm_dp_aux_private *aux)
 {
 	u32 aux_ctrl;
 
+	msm_dp_write_aux(aux, REG_DP_AUX_TRANS_CTRL, 0);
+
 	aux_ctrl = msm_dp_read_aux(aux, REG_DP_AUX_CTRL);
 
 	aux_ctrl |= DP_AUX_CTRL_RESET;

-- 
2.56.1

