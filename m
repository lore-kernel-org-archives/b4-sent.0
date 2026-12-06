From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH v4 0/4] drm/msm/dp: fix AUX reset and HPD_REFTIMER handling
 without internal HPD
Date: Sun, 06 Dec 2026 20:30:17 +0100
Message-Id: <20261206-drm-msm-dp-aux-resume-v4-0-d5de744e8e45@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNQQqDMBAF0KtI1k0xoya1q96jdJGYUVMalUTFI
 t690W6kIGVWH/68PxOPzqAn12gmDkfjTduEkJ4iUtSyqZAaHTKBGDhjkFHtLLXeUt1ROUzUoR8
 s0vySlwpULjTPSPjtHJZm2tz745v9oJ5Y9Cu2Nmrj+9a9t+GRrb1/GyOj4USZyTRWueTsVllpX
 ueitWTdGGGv8CMFgpIkkKYQKy5E/Kske0UcKUlQQCuWMY2FlGqvLMvyAUAtDcNYAQAA
X-Change-ID: 20261125-drm-msm-dp-aux-resume-989fb2b97d65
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585419; l=3403;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=XcdiXYwXlKfErpq8MTRNmlqePA17wrPPc74WckFmU2k=;
 b=82almdTYHNcQgZEtJQ2Ja7BkNDKFCzQAMoouONu24F54T2KuH1pz0Hj7wozjmmzTtHcKpKYBN
 uaUw5ZsqA/QCZtmauiO205Vv2ns3LxbckXRyb8NjeSfzpfjmrjnR3cG
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On boards using an external HPD bridge (such as Microsoft Surface Pro X /
SC8180X) or eDP without internal HPD wired, internal HPD_CTRL is never
enabled via msm_dp_aux_hpd_enable(). Across runtime PM or s2idle
suspend/resume power collapse, four distinct AUX controller issues prevent
clean timeout recovery and link re-training:

1. msm_dp_aux_reset() pulses DP_AUX_CTRL_RESET without clearing
   REG_DP_AUX_TRANS_CTRL first, leaving stale transaction control state
   latched across controller reset.
2. DP_DP_HPD_REFTIMER_ENABLE (the 1us reference timer used by AUX
   transaction timeouts as well as HPD) is tied to
   msm_dp_aux_hpd_enable()/disable() instead of
   msm_dp_aux_enable()/disable(), leaving the timer disabled when internal
   HPD is unused and turning it off prematurely during HPD teardown while
   AUX is still active.
3. msm_dp_aux_transfer() gates msm_dp_aux_reset() on
   msm_dp_aux_is_link_connected(), which reads internal HPD status and
   always returns false when internal HPD_CTRL is not enabled.
4. Hardware-reported DP_AUX_ERR_TOUT completions return 0 from
   msm_dp_aux_cmd_fifo_tx() and bypass the error path in
   msm_dp_aux_transfer(), skipping retry counting, PHY recalibration, and
   AUX controller reset.

Split the fixes into four single-issue patches with exact Fixes tags.

Tested on Microsoft Surface Pro X SQ2 (SC8180X) across s2idle suspend and
resume.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v4:
- Split the single patch into four single-issue patches with exact
  individual Fixes tags (Dmitry Baryshkov).
- Move DP_DP_HPD_REFTIMER_ENABLE setup from msm_dp_aux_hpd_enable() into
  msm_dp_aux_enable() as well so REFTIMER is managed solely across
  msm_dp_aux_enable()/disable().
- Link to v3: https://lore.kernel.org/r/20261127-drm-msm-dp-aux-resume-v3-1-2db151decaab@gmail.com

Changes in v3:
- Check aux->is_edp before DP_DP_HPD_CTRL_HPD_EN in msm_dp_aux_should_reset()
  so eDP boards without internal HPD wired still reset AUX on errors.
- Route hardware DP_AUX_ERR_TOUT timeouts through the ret < 0 retry and
  phy_calibrate() path alongside msm_dp_aux_reset().
- Link to v2: https://lore.kernel.org/r/20261126-drm-msm-dp-aux-resume-v2-1-3324420b6770@gmail.com

Changes in v2:
- Move DP_DP_HPD_REFTIMER_ENABLE teardown from msm_dp_aux_hpd_disable() to
  msm_dp_aux_disable() so HPD teardown during suspend does not disable the
  1us timer while AUX transfers are still active.
- Reset the AUX controller on both transfer failures and DP_AUX_ERR_TOUT
  timeouts, falling back to aux->is_edp || aux->enable_xfers when internal
  HPD_CTRL is disabled.
- Link to v1: https://lore.kernel.org/r/20261125-drm-msm-dp-aux-resume-v1-1-17f5a40b9a61@gmail.com

---
Robert Ijtsma (4):
      drm/msm/dp: clear REG_DP_AUX_TRANS_CTRL in msm_dp_aux_reset()
      drm/msm/dp: manage HPD_REFTIMER across AUX enable and disable
      drm/msm/dp: allow AUX reset when internal HPD is not used
      drm/msm/dp: reset and recalibrate AUX on hardware DP_AUX_ERR_TOUT

 drivers/gpu/drm/msm/dp/dp_aux.c | 41 +++++++++++++++++++++++++++--------------
 1 file changed, 27 insertions(+), 14 deletions(-)
---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261125-drm-msm-dp-aux-resume-989fb2b97d65

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

