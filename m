From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Ankit Nautiyal <ankit.k.nautiyal@intel.com>, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v2] drm/i915/dp: Align DSC slice height with SU Y
 granularity
Date: Sun, 20 Dec 2026 09:18:46 +0800
Message-Id: <20261220-i915-dp-dsc-slice-v2-1-1797729526@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797729526; l=9241;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=Mzumk5QNN/xmQsuDTrE7z/e7PiPfVOVRO8J72VshBuU=;
 b=9uVNS5Yhx9W9RXAHA/bAYBjjTwAvKnSjpQz6ok1TngnVgzisepvfDLTIlXsyoiymhYRGzQ+/f
 ZWq//KLJwIqAVKxvm/oPAUaIsRMLEBPfCqxav15OXj2CqMjfETu2v3S
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit b9a2b0944cf7 ("drm/i915/psr: Ensure panel granularity aligns
with DSC slice height"), psr2_granularity_check() rejects PSR2 selective
update under DSC whenever vdsc_cfg->slice_height % y_granularity != 0.
However, intel_dp_get_slice_height(), updated by commit f1dc979b6088
("drm/i915/dp: Increase slice_height for DP"), starts at 108 and steps
by 2 without considering the sink's SU Y granularity.

On panels such as 3120x2080 (for example, Xiaomi Book Pro 14 2026),
this selects slice_height = 130 (130 % 4 == 2, and 130 % 8 == 2 with a
Y granularity of 8), causing psr2_granularity_check() to fail and
forcing fallback to PSR1 whenever DSC is active (such as in HDR mode).

Add intel_psr_dsc_su_y_granularity() to determine the SU Y granularity
applicable when selective update with DSC is supported (ADL-P and newer,
selecting Panel Replay granularity only when Panel Replay SU with DSC is
supported on both source and sink, and falling back to PSR2 granularity
otherwise). When vactive is divisible by that granularity, search from
roundup(108, step) in steps of lcm(2, su_y_granularity) up to
min(vactive - 1, 512) before falling back to the existing search.

Capping the SU-aligned search at 512 lines keeps scale_increment_interval
safely within its 16-bit PPS field across all supported DSC modes and
avoids overly tall slices that defeat selective update. On 3120x2080 this
selects 160 (13 slices, >= 108, divisible by both 4 and 8). Standard modes
such as 1080p, 1440p, and 2160p remain at 108, 120, and 108 when SU is
unsupported or su_y_granularity divides 108 (1, 2, or 4), and select 120
on 1080p/2160p when su_y_granularity is 8.

Fixes: f1dc979b6088 ("drm/i915/dp: Increase slice_height for DP")
Cc: Jouni Högander <jouni.hogander@intel.com>
Cc: Jani Nikula <jani.nikula@linux.intel.com>
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>
Cc: Ankit Nautiyal <ankit.k.nautiyal@intel.com>
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
v2:
- Add intel_psr_dsc_su_y_granularity() to gate SU alignment on ADL-P+
  platforms where SU+DSC is supported and select Panel Replay granularity
  only when Panel Replay SU with DSC is actually usable on source/sink.
- Cap the SU-aligned slice height search at 512 lines to prevent 16-bit
  vdsc_cfg->scale_increment_interval overflow on large modes (e.g. 3840x4112).
- Add Fixes: tag for commit f1dc979b6088.
- Clarify 1080p/2160p behavior for su_y_granularity = 8 in commit message.

 drivers/gpu/drm/i915/display/intel_dp.c  | 41 +++++++++++++++++--
 drivers/gpu/drm/i915/display/intel_psr.c | 51 ++++++++++++++++++++++++
 drivers/gpu/drm/i915/display/intel_psr.h |  3 ++
 3 files changed, 91 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/i915/display/intel_dp.c b/drivers/gpu/drm/i915/display/intel_dp.c
index bc7d86d..176b642 100644
--- a/drivers/gpu/drm/i915/display/intel_dp.c
+++ b/drivers/gpu/drm/i915/display/intel_dp.c
@@ -1982,8 +1982,21 @@ static int intel_dp_sink_dsc_version_minor(const u8 dsc_dpcd[DP_DSC_RECEIVER_CAP
 		DP_DSC_MINOR_SHIFT;
 }
 
-static int intel_dp_get_slice_height(int vactive)
+/*
+ * Cap the SU-aligned slice height search to keep scale_increment_interval well
+ * within its 16-bit PPS field across all supported DSC configurations while
+ * avoiding overly tall slices that degrade selective update efficiency.
+ */
+#define INTEL_DP_DSC_SU_MAX_SLICE_HEIGHT 512
+
+static int intel_dp_get_slice_height(struct intel_dp *intel_dp,
+				     const struct intel_connector *connector,
+				     const struct intel_crtc_state *crtc_state,
+				     int vactive)
 {
+	int su_y_granularity = intel_psr_dsc_su_y_granularity(intel_dp,
+							      connector,
+							      crtc_state);
 	int slice_height;
 
 	/*
@@ -1991,7 +2004,24 @@ static int intel_dp_get_slice_height(int vactive)
 	 * lines is an optimal slice height, but any size can be used as long as
 	 * vertical active integer multiple and maximum vertical slice count
 	 * requirements are met.
+	 *
+	 * When selective update with DSC is applicable, prefer a slice height
+	 * divisible by the active SU Y granularity so that
+	 * psr2_granularity_check() does not reject selective update under DSC.
 	 */
+	if (su_y_granularity > 1 && vactive % su_y_granularity == 0) {
+		int step = (su_y_granularity & 1) ?
+			su_y_granularity * 2 : su_y_granularity;
+		int max_slice_height = min(vactive - 1,
+					   INTEL_DP_DSC_SU_MAX_SLICE_HEIGHT);
+
+		for (slice_height = roundup(108, step);
+		     slice_height <= max_slice_height;
+		     slice_height += step)
+			if (vactive % slice_height == 0)
+				return slice_height;
+	}
+
 	for (slice_height = 108; slice_height <= vactive; slice_height += 2)
 		if (vactive % slice_height == 0)
 			return slice_height;
@@ -2004,7 +2034,8 @@ static int intel_dp_get_slice_height(int vactive)
 	return 2;
 }
 
-static int intel_dp_dsc_compute_params(const struct intel_connector *connector,
+static int intel_dp_dsc_compute_params(struct intel_dp *intel_dp,
+				       const struct intel_connector *connector,
 				       struct intel_crtc_state *crtc_state)
 {
 	struct intel_display *display = to_intel_display(connector);
@@ -2020,7 +2051,9 @@ static int intel_dp_dsc_compute_params(const struct intel_connector *connector,
 	vdsc_cfg->rc_model_size = DSC_RC_MODEL_SIZE_CONST;
 	vdsc_cfg->pic_height = crtc_state->hw.adjusted_mode.crtc_vdisplay;
 
-	vdsc_cfg->slice_height = intel_dp_get_slice_height(vdsc_cfg->pic_height);
+	vdsc_cfg->slice_height = intel_dp_get_slice_height(intel_dp, connector,
+							   crtc_state,
+							   vdsc_cfg->pic_height);
 
 	ret = intel_dsc_compute_params(crtc_state);
 	if (ret)
@@ -2563,7 +2596,7 @@ int intel_dp_dsc_compute_config(struct intel_atomic_state *state,
 					   &pipe_config->dsc.slice_config))
 		return -EINVAL;
 
-	ret = intel_dp_dsc_compute_params(connector, pipe_config);
+	ret = intel_dp_dsc_compute_params(intel_dp, connector, pipe_config);
 	if (ret < 0) {
 		drm_dbg_kms(display->drm,
 			    "Cannot compute valid DSC parameters for Input Bpp = %d"
diff --git a/drivers/gpu/drm/i915/display/intel_psr.c b/drivers/gpu/drm/i915/display/intel_psr.c
index 6c68d63..834ece6 100644
--- a/drivers/gpu/drm/i915/display/intel_psr.c
+++ b/drivers/gpu/drm/i915/display/intel_psr.c
@@ -1225,6 +1225,57 @@ static bool intel_psr2_sel_fetch_config_valid(struct intel_dp *intel_dp,
 	return crtc_state->enable_psr2_sel_fetch = true;
 }
 
+/**
+ * intel_psr_dsc_su_y_granularity - Return SU Y granularity relevant under DSC
+ * @intel_dp: Intel DP
+ * @connector: Intel connector
+ * @crtc_state: CRTC state being computed
+ *
+ * Returns the sink's selective update Y granularity that will be checked by
+ * psr2_granularity_check() when DSC is enabled, or 0 if selective update with
+ * DSC is not applicable on this platform/sink.
+ */
+u16 intel_psr_dsc_su_y_granularity(struct intel_dp *intel_dp,
+				   const struct intel_connector *connector,
+				   const struct intel_crtc_state *crtc_state)
+{
+	struct intel_display *display = to_intel_display(intel_dp);
+
+	/*
+	 * PSR2 selective update with DSC is supported from ADL-P onwards, and
+	 * Panel Replay selective update with DSC requires DISPLAY_VER >= 14.
+	 */
+	if (DISPLAY_VER(display) < 14 && !display->platform.alderlake_p)
+		return 0;
+
+	if (!psr_global_enabled(intel_dp) || intel_dp->psr.sink_not_reliable ||
+	    !sel_update_global_enabled(intel_dp))
+		return 0;
+
+	if (CAN_PANEL_REPLAY(intel_dp) &&
+	    panel_replay_global_enabled(intel_dp) &&
+	    connector->dp.panel_replay_caps.support &&
+	    connector->dp.panel_replay_caps.dsc_support !=
+	    INTEL_DP_PANEL_REPLAY_DSC_NOT_SUPPORTED &&
+	    !(intel_dp_is_edp(intel_dp) && intel_dp_is_uhbr(crtc_state))) {
+		if (DISPLAY_VER(display) >= 14 &&
+		    connector->dp.panel_replay_caps.su_support &&
+		    connector->dp.panel_replay_caps.dsc_support ==
+		    INTEL_DP_PANEL_REPLAY_DSC_SELECTIVE_UPDATE)
+			return connector->dp.panel_replay_caps.su_y_granularity;
+
+		return 0;
+	}
+
+	if (CAN_PSR(intel_dp) &&
+	    display->params.enable_psr &&
+	    display->params.enable_psr != 1 &&
+	    connector->dp.psr_caps.su_support)
+		return connector->dp.psr_caps.su_y_granularity;
+
+	return 0;
+}
+
 static bool psr2_granularity_check(struct intel_crtc_state *crtc_state,
 				   struct intel_connector *connector)
 {
diff --git a/drivers/gpu/drm/i915/display/intel_psr.h b/drivers/gpu/drm/i915/display/intel_psr.h
index d545fda..cb1f4ec 100644
--- a/drivers/gpu/drm/i915/display/intel_psr.h
+++ b/drivers/gpu/drm/i915/display/intel_psr.h
@@ -88,5 +88,8 @@ int intel_psr_min_guardband(struct intel_crtc_state *crtc_state);
 bool intel_psr_use_trans_push(const struct intel_crtc_state *crtc_state);
 bool intel_psr_pr_async_video_timing_supported(struct intel_dp *intel_dp);
 bool intel_psr2_in_deep_sleep(struct intel_dp *intel_dp);
+u16 intel_psr_dsc_su_y_granularity(struct intel_dp *intel_dp,
+				   const struct intel_connector *connector,
+				   const struct intel_crtc_state *crtc_state);
 
 #endif /* __INTEL_PSR_H__ */
-- 
2.56.1


