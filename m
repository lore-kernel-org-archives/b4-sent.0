From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: Luca Coelho <luciano.coelho@intel.com>, 
 =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v2 3/4] drm/i915/psr: Fix pipe mask and transition check in
 intel_psr_notify_pipe_change()
Date: Sun, 20 Dec 2026 09:18:51 +0800
Message-Id: <20261220-i915-wa16025596647-v2-3-1797729526@gmail.com>
In-Reply-To: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
References: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797729531; l=3047;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=VjRIjpWZ5IiqFL9EX+htsPxNkSZm34wSyfk0Y71TYPs=;
 b=RwavXOKJt7tETI9bAvMoZiVQfp0mMejq2FJUB2Q+21s0ea1kGyxLJInYleahMdtULr+g8th0s
 ap1uJLRizJHAvkLXJ0wnSBuN9DxZwhkQ1GuupnDVb2Ul3S6jd9XnvoA
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix two issues in intel_psr_notify_pipe_change():

1. intel_psr_set_non_psr_pipes() computes active_non_psr_pipes using
   intel_calc_active_pipes(), which includes joiner secondary pipes, while
   intel_commit_modeset_disables() and skl_commit_modeset_enables() skip
   joiner secondaries and invoke intel_psr_notify_pipe_change() only on
   the joiner primary CRTC. Using BIT(crtc->pipe) therefore leaves joiner
   secondary pipe bits set after disable, keeping is_dc5_dc6_blocked()
   stuck true. Update active_non_psr_pipes using
   intel_crtc_joined_pipe_mask() instead.

2. The (!enable && !intel_dp->psr.active_non_psr_pipes) check is dead
   code because the preceding equality check already exits when
   active_non_psr_pipes was 0. Check (!enable && active_non_psr_pipes)
   instead so we skip re-applying the workaround while other non-PSR pipes
   remain active.

Fixes: f02658c46cf7 ("drm/i915/psr: Add mechanism to notify PSR of pipe enable/disable")
Cc: Luca Coelho <luciano.coelho@intel.com>
Cc: Jouni Högander <jouni.hogander@intel.com>
Cc: Jani Nikula <jani.nikula@linux.intel.com>
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>
Cc: stable@vger.kernel.org
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/gpu/drm/i915/display/intel_psr.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/i915/display/intel_psr.c b/drivers/gpu/drm/i915/display/intel_psr.c
index 6aff711..4ca8d70 100644
--- a/drivers/gpu/drm/i915/display/intel_psr.c
+++ b/drivers/gpu/drm/i915/display/intel_psr.c
@@ -4263,11 +4263,17 @@ void intel_psr_notify_pipe_change(struct intel_atomic_state *state,
 				  struct intel_crtc *crtc, bool enable)
 {
 	struct intel_display *display = to_intel_display(state);
+	const struct intel_crtc_state *crtc_state;
 	struct intel_encoder *encoder;
+	u8 pipe_mask;
 
 	if (!intel_display_wa(display, INTEL_DISPLAY_WA_16025596647))
 		return;
 
+	crtc_state = enable ? intel_atomic_get_new_crtc_state(state, crtc) :
+		intel_atomic_get_old_crtc_state(state, crtc);
+	pipe_mask = intel_crtc_joined_pipe_mask(crtc_state);
+
 	for_each_intel_encoder_with_psr(display->drm, encoder) {
 		struct intel_dp *intel_dp = enc_to_intel_dp(encoder);
 		u8 active_non_psr_pipes;
@@ -4280,15 +4286,15 @@ void intel_psr_notify_pipe_change(struct intel_atomic_state *state,
 		active_non_psr_pipes = intel_dp->psr.active_non_psr_pipes;
 
 		if (enable)
-			active_non_psr_pipes |= BIT(crtc->pipe);
+			active_non_psr_pipes |= pipe_mask;
 		else
-			active_non_psr_pipes &= ~BIT(crtc->pipe);
+			active_non_psr_pipes &= ~pipe_mask;
 
 		if (active_non_psr_pipes == intel_dp->psr.active_non_psr_pipes)
 			goto unlock;
 
 		if ((enable && intel_dp->psr.active_non_psr_pipes) ||
-		    (!enable && !intel_dp->psr.active_non_psr_pipes) ||
+		    (!enable && active_non_psr_pipes) ||
 		    !intel_dp->psr.pkg_c_latency_used) {
 			intel_dp->psr.active_non_psr_pipes = active_non_psr_pipes;
 			goto unlock;
-- 
2.56.1


