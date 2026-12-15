From: =?utf-8?q?Andr=C3=A9_Jerleke?= <andre@nadox.se>
Date: Tue, 15 Dec 2026 12:09:55 +0100
Subject: [PATCH] drm/i915: Avoid a modeset at boot if only the SSC of the
 eDP PLL differs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261215-i915-edp-ssc-v1-1-24763ef7a783@nadox.se>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAxA0asgz7VURyENXKXqAMEUMwCK2wopy
 t0JdHzD/wmUo7BCWyWI/BOVdSmgWwVh6pY3owzFYO7GkSGL0lCNPGyoGtCRsw/ve+pGgpJskUf
 Zr93z9bd++5nD53xAzgdBAHF3cAAAAA==
X-Change-ID: 20261214-i915-edp-ssc-6164788b1af1
To: Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Uma Shankar <uma.shankar@intel.com>, 
 Joonas Lahtinen <joonas.lahtinen@linux.intel.com>, 
 Tvrtko Ursulin <tursulin@ursulin.net>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>
Cc: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Andr=C3=A9_Jerleke?= <andre@nadox.se>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797332996; l=11275;
 i=andre@nadox.se; s=20261214; h=from:subject:message-id;
 bh=qdutbiW80cabhqg1AFTqS7vWxxZOLfZ0iSE4dg9UrBE=;
 b=tjO7uCpMrxLWtE4gm4nOJjH6ynM8dbdCNXvfXg13war7vfU6ZCbvXBHy0JrkUzTBebEPfBhy4
 +mcrlJ15YImBhpEwUTapNT1CEg25dfeerZQ96f8M+cWOs2FeJzi5ixv
X-Developer-Key: i=andre@nadox.se; a=ed25519;
 pk=zdBmHvbvz6IHNfuYxvu6VS/9FTpJ+Am188Habh4YLsQ=
X-Endpoint-Received: by B4 Relay for andre@nadox.se/20261214 with auth_id=1879
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On gen9, the GOP may enable the spread spectrum clock (SSC) on the DPLL
of the eDP panel. It then scales the M/N values up by 0.25% to make up
for the lower average link clock. i915 never enables SSC with these
PLLs, so dpll_hw_state and dp_m_n don't match, and the first commit
needs a full modeset. The panel turns off and on again, even though it
already gets the right mode.

On my ThinkPad X1 Carbon Gen 6 (Kaby Lake-R) that takes about a second:

  ctrl1:  0x13 (GOP), 0x3 (i915)
  link_m: 477905 (GOP), 476713 (i915), 476713 * 1.0025 = 477905

If that's the only difference, keep the PLL and the M/N values from the
GOP.

If the same commit needs a full modeset anyway because of a CDCLK
change, release the DPLL, so that the panel gets a new one without SSC
like before.

A later modeset that doesn't compute a new state for the pipe, for
example if a dock gets plugged in, enables the PLL with SSC again. Set
DP_SPREAD_AMP_0_5 in the panel in that case.

Tested on that laptop with 7.3.8: boot with and without a dock with two
MST displays, plugging the dock in and out, closing the lid, and
suspend. There were no state mismatches. I don't have any other gen9
hardware to test with.

I worked this out together with an AI assistant, Claude Code. It was
used for debugging, for reading the logs, and for writing the patch and
this text. I made the decisions, reviewed the code myself, and tested it
on my laptop.

Signed-off-by: André Jerleke <andre@nadox.se>
---
 drivers/gpu/drm/i915/display/intel_display.c       | 78 +++++++++++++++++++++-
 .../gpu/drm/i915/display/intel_dp_link_training.c  | 19 +++++-
 .../gpu/drm/i915/display/intel_dp_link_training.h  |  3 +-
 drivers/gpu/drm/i915/display/intel_dp_mst.c        |  2 +-
 4 files changed, 95 insertions(+), 7 deletions(-)

diff --git a/drivers/gpu/drm/i915/display/intel_display.c b/drivers/gpu/drm/i915/display/intel_display.c
index 19caae633..e24df22a8 100644
--- a/drivers/gpu/drm/i915/display/intel_display.c
+++ b/drivers/gpu/drm/i915/display/intel_display.c
@@ -5060,6 +5060,64 @@ intel_compare_link_m_n(const struct intel_link_m_n *m_n,
 		m_n->link_n == m2_n2->link_n;
 }
 
+/*
+ * The GOP may enable the spread spectrum clock on eDP, and then scales M/N up
+ * to make up for the lower average link clock (0.5% downspread, so 0.25% on
+ * average). We never enable SSC with these PLLs. If that is the only
+ * difference, the panel already gets the dotclock we want and there's no need
+ * to turn it off and on again.
+ */
+static bool skl_edp_ssc_matches(const struct intel_crtc_state *old_crtc_state,
+				const struct intel_crtc_state *new_crtc_state)
+{
+	struct intel_display *display = to_intel_display(new_crtc_state);
+	const struct skl_dpll_hw_state *old_pll = &old_crtc_state->dpll_hw_state.skl;
+	const struct skl_dpll_hw_state *new_pll = &new_crtc_state->dpll_hw_state.skl;
+	const struct intel_link_m_n *old_m_n = &old_crtc_state->dp_m_n;
+	const struct intel_link_m_n *new_m_n = &new_crtc_state->dp_m_n;
+	u32 link_m, data_m;
+
+	if (DISPLAY_VER(display) != 9 || display->platform.broxton)
+		return false;
+
+	if (!old_crtc_state->hw.active || !new_crtc_state->hw.active ||
+	    !intel_crtc_has_type(old_crtc_state, INTEL_OUTPUT_EDP) ||
+	    !intel_crtc_has_type(new_crtc_state, INTEL_OUTPUT_EDP))
+		return false;
+
+	if (old_pll->ctrl1 != (new_pll->ctrl1 | DPLL_CTRL1_SSC(0)) ||
+	    new_pll->ctrl1 & (DPLL_CTRL1_SSC(0) | DPLL_CTRL1_HDMI_MODE(0)))
+		return false;
+
+	if (old_m_n->tu != new_m_n->tu ||
+	    old_m_n->data_n != new_m_n->data_n ||
+	    old_m_n->link_n != new_m_n->link_n)
+		return false;
+
+	/* + 0.25% */
+	link_m = new_m_n->link_m + new_m_n->link_m / 400;
+	data_m = new_m_n->data_m + new_m_n->data_m / 400;
+
+	/* allow for rounding differences */
+	return abs_diff(old_m_n->link_m, link_m) <= 16 &&
+		abs_diff(old_m_n->data_m, data_m) <= 256;
+}
+
+/* Keep the parts of the state that were ignored because of skl_edp_ssc_matches() */
+static void skl_edp_ssc_copy_state(const struct intel_crtc_state *old_crtc_state,
+				   struct intel_crtc_state *new_crtc_state)
+{
+	new_crtc_state->dpll_hw_state = old_crtc_state->dpll_hw_state;
+	new_crtc_state->dp_m_n = old_crtc_state->dp_m_n;
+	new_crtc_state->hw.pipe_mode.crtc_clock =
+		old_crtc_state->hw.pipe_mode.crtc_clock;
+	new_crtc_state->hw.adjusted_mode.crtc_clock =
+		old_crtc_state->hw.adjusted_mode.crtc_clock;
+
+	/* derived from crtc_clock, but the panel fitter may have changed */
+	intel_crtc_compute_pixel_rate(new_crtc_state);
+}
+
 static bool
 intel_compare_infoframe(const union hdmi_infoframe *a,
 			const union hdmi_infoframe *b)
@@ -5253,6 +5311,7 @@ intel_pipe_config_compare(const struct intel_crtc_state *current_config,
 	struct intel_crtc *crtc = to_intel_crtc(pipe_config->uapi.crtc);
 	struct drm_printer p;
 	u32 exclude_infoframes = 0;
+	bool keep_ssc = fastset && skl_edp_ssc_matches(current_config, pipe_config);
 	bool ret = true;
 
 	if (fastset)
@@ -5484,7 +5543,7 @@ intel_pipe_config_compare(const struct intel_crtc_state *current_config,
 	PIPE_CONF_CHECK_I(min_hblank);
 
 	if (HAS_DOUBLE_BUFFERED_M_N(display)) {
-		if (!fastset || !pipe_config->update_m_n)
+		if (!keep_ssc && (!fastset || !pipe_config->update_m_n))
 			PIPE_CONF_CHECK_M_N(dp_m_n);
 	} else {
 		PIPE_CONF_CHECK_M_N(dp_m_n);
@@ -5584,7 +5643,7 @@ intel_pipe_config_compare(const struct intel_crtc_state *current_config,
 		PIPE_CONF_CHECK_P(intel_dpll);
 
 	/* FIXME convert everything over the dpll_mgr */
-	if (display->dpll.mgr || HAS_GMCH(display))
+	if (!keep_ssc && (display->dpll.mgr || HAS_GMCH(display)))
 		PIPE_CONF_CHECK_PLL(dpll_hw_state);
 
 	PIPE_CONF_CHECK_X(dsi_pll.ctrl);
@@ -5593,7 +5652,7 @@ intel_pipe_config_compare(const struct intel_crtc_state *current_config,
 	if (display->platform.g4x || DISPLAY_VER(display) >= 5)
 		PIPE_CONF_CHECK_I(pipe_bpp);
 
-	if (!fastset || !pipe_config->update_m_n) {
+	if (!keep_ssc && (!fastset || !pipe_config->update_m_n)) {
 		PIPE_CONF_CHECK_I(hw.pipe_mode.crtc_clock);
 		PIPE_CONF_CHECK_I(hw.adjusted_mode.crtc_clock);
 	}
@@ -5836,6 +5895,15 @@ int intel_modeset_all_pipes_late(struct intel_atomic_state *state,
 
 		intel_crtc_flag_modeset(crtc_state);
 
+		/*
+		 * The DPLL was kept because no modeset was needed so far.
+		 * Now there's no point in keeping SSC anymore, so release it
+		 * to get one that matches the new state.
+		 */
+		if (skl_edp_ssc_matches(intel_atomic_get_old_crtc_state(state, crtc),
+					crtc_state))
+			intel_dpll_release(state, crtc);
+
 		crtc_state->update_planes |= crtc_state->active_planes;
 		crtc_state->async_flip_planes = 0;
 		crtc_state->do_async_flip = false;
@@ -6789,6 +6857,10 @@ int intel_atomic_check(struct drm_device *dev,
 		    !intel_crtc_needs_fastset(new_crtc_state))
 			continue;
 
+		if (intel_crtc_needs_fastset(new_crtc_state) &&
+		    skl_edp_ssc_matches(old_crtc_state, new_crtc_state))
+			skl_edp_ssc_copy_state(old_crtc_state, new_crtc_state);
+
 		intel_crtc_state_dump(new_crtc_state, state,
 				      intel_crtc_needs_modeset(new_crtc_state) ?
 				      "modeset" : "fastset");
diff --git a/drivers/gpu/drm/i915/display/intel_dp_link_training.c b/drivers/gpu/drm/i915/display/intel_dp_link_training.c
index 1efc78b32..6446e58d1 100644
--- a/drivers/gpu/drm/i915/display/intel_dp_link_training.c
+++ b/drivers/gpu/drm/i915/display/intel_dp_link_training.c
@@ -32,6 +32,7 @@
 #include "intel_display.h"
 #include "intel_display_core.h"
 #include "intel_display_jiffies.h"
+#include "intel_display_regs.h"
 #include "intel_display_types.h"
 #include "intel_display_utils.h"
 #include "intel_dp.h"
@@ -1117,12 +1118,14 @@ static bool intel_dp_link_max_vswing_reached(struct intel_dp *intel_dp,
 
 void intel_dp_link_training_set_mode(struct intel_dp *intel_dp, int link_rate,
 				     bool is_vrr,
-				     bool pr_with_as_sdp_enable)
+				     bool pr_with_as_sdp_enable,
+				     bool ssc)
 {
 	u8 link_config[2];
 
 	link_config[0] = is_vrr ? DP_MSA_TIMING_PAR_IGNORE_EN : 0;
 	link_config[0] |= pr_with_as_sdp_enable ? DP_FIXED_VTOTAL_AS_SDP_EN_IN_PR_ACTIVE : 0;
+	link_config[0] |= ssc ? DP_SPREAD_AMP_0_5 : 0;
 	link_config[1] = drm_dp_is_uhbr_rate(link_rate) ?
 			 DP_SET_ANSI_128B132B : DP_SET_ANSI_8B10B;
 	drm_dp_dpcd_write_data(&intel_dp->aux, DP_DOWNSPREAD_CTRL, link_config, 2);
@@ -1137,6 +1140,17 @@ intel_dp_pr_with_as_sdp_enabled(struct intel_dp *intel_dp,
 		 intel_hdmi_infoframe_enable(DP_SDP_ADAPTIVE_SYNC));
 }
 
+/* We never enable SSC with these PLLs, but may have kept it from the GOP */
+static bool skl_edp_has_ssc(struct intel_dp *intel_dp,
+			    const struct intel_crtc_state *crtc_state)
+{
+	struct intel_display *display = to_intel_display(intel_dp);
+
+	return DISPLAY_VER(display) == 9 && !display->platform.broxton &&
+		intel_dp_is_edp(intel_dp) &&
+		crtc_state->dpll_hw_state.skl.ctrl1 & DPLL_CTRL1_SSC(0);
+}
+
 static void intel_dp_update_downspread_ctrl(struct intel_dp *intel_dp,
 					    const struct intel_crtc_state *crtc_state)
 {
@@ -1156,7 +1170,8 @@ static void intel_dp_update_downspread_ctrl(struct intel_dp *intel_dp,
 	intel_dp_link_training_set_mode(intel_dp,
 					crtc_state->port_clock,
 					crtc_state->vrr.in_range,
-					intel_dp_pr_with_as_sdp_enabled(intel_dp, crtc_state));
+					intel_dp_pr_with_as_sdp_enabled(intel_dp, crtc_state),
+					skl_edp_has_ssc(intel_dp, crtc_state));
 }
 
 void intel_dp_link_training_set_bw(struct intel_dp *intel_dp,
diff --git a/drivers/gpu/drm/i915/display/intel_dp_link_training.h b/drivers/gpu/drm/i915/display/intel_dp_link_training.h
index 2930239f3..efe29a844 100644
--- a/drivers/gpu/drm/i915/display/intel_dp_link_training.h
+++ b/drivers/gpu/drm/i915/display/intel_dp_link_training.h
@@ -21,7 +21,8 @@ bool intel_dp_lttpr_transparent_mode_enabled(struct intel_dp *intel_dp);
 
 void intel_dp_link_training_set_mode(struct intel_dp *intel_dp,
 				     int link_rate, bool is_vrr,
-				     bool pr_with_as_sdp_enable);
+				     bool pr_with_as_sdp_enable,
+				     bool ssc);
 void intel_dp_link_training_set_bw(struct intel_dp *intel_dp,
 				   int link_bw, int rate_select, int lane_count,
 				   bool enhanced_framing, bool post_lt_adj_req);
diff --git a/drivers/gpu/drm/i915/display/intel_dp_mst.c b/drivers/gpu/drm/i915/display/intel_dp_mst.c
index 0d9f0b653..f3645a538 100644
--- a/drivers/gpu/drm/i915/display/intel_dp_mst.c
+++ b/drivers/gpu/drm/i915/display/intel_dp_mst.c
@@ -2236,7 +2236,7 @@ void intel_dp_mst_prepare_probe(struct intel_dp *intel_dp)
 
 	intel_dp_compute_rate(intel_dp, link_rate, &link_bw, &rate_select);
 
-	intel_dp_link_training_set_mode(intel_dp, link_rate, false, false);
+	intel_dp_link_training_set_mode(intel_dp, link_rate, false, false, false);
 	intel_dp_link_training_set_bw(intel_dp, link_bw, rate_select, lane_count,
 				      drm_dp_enhanced_frame_cap(intel_dp->dpcd), false);
 

---
base-commit: 9d7671a1aa63e3b9832013016faf2d3c1d3093a4
change-id: 20261214-i915-edp-ssc-6164788b1af1

Best regards,
--  
André Jerleke <andre@nadox.se>

