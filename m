From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Ankit Nautiyal <ankit.k.nautiyal@intel.com>, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH RESEND] drm/i915/dp: Align DSC slice height with SU Y
 granularity
Date: Thu, 17 Dec 2026 15:44:59 +0800
Message-Id: <20261217-i915-dp-dsc-slice-resend-1-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493506; l=3836;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=5zzEsYczo0yHKP5gBysaHje1cD5jJC6M5/c4ZPjiEFg=;
 b=xy+HT9MMNFOO+THh7Im16aKAMhN2nwoFLrXVw+5mLZG4tqQ5WiBLKCPFiN3+WjGSoVf52LBDQ
 B/sEs7lQ9H/ARvL+E+45HTcfeaNt4CKdno59uwgkFohj/6pUOiu+Ov0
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

When the sink supports PSR2 or Panel Replay selective update and vactive
is divisible by su_y_granularity, first search from roundup(108, step)
in steps of lcm(2, su_y_granularity) for a divisor below vactive, before
falling back to the existing search. On 3120x2080 this selects 160
(13 slices, >= 108, divisible by both 4 and 8), while standard modes
such as 1080p, 1440p, and 2160p remain unchanged (108, 120, and 108).

Cc: Jouni Högander <jouni.hogander@intel.com>
Cc: Jani Nikula <jani.nikula@linux.intel.com>
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>
Cc: Ankit Nautiyal <ankit.k.nautiyal@intel.com>
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---

Resending cleanly via b4 web submission (the previous copy sent via Gmail API
had lines >78 chars hard-wrapped, causing git am to fail). No code changes.

 drivers/gpu/drm/i915/display/intel_dp.c | 23 +++++++++++++++++++++--
 1 file changed, 21 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/i915/display/intel_dp.c b/drivers/gpu/drm/i915/display/intel_dp.c
index bc7d86d..7357969 100644
--- a/drivers/gpu/drm/i915/display/intel_dp.c
+++ b/drivers/gpu/drm/i915/display/intel_dp.c
@@ -1982,8 +1982,13 @@ static int intel_dp_sink_dsc_version_minor(const u8 dsc_dpcd[DP_DSC_RECEIVER_CAP
 		DP_DSC_MINOR_SHIFT;
 }
 
-static int intel_dp_get_slice_height(int vactive)
+static int intel_dp_get_slice_height(const struct intel_connector *connector,
+				     int vactive)
 {
+	int su_y_granularity = connector->dp.panel_replay_caps.su_support ?
+		connector->dp.panel_replay_caps.su_y_granularity :
+		(connector->dp.psr_caps.su_support ?
+		 connector->dp.psr_caps.su_y_granularity : 0);
 	int slice_height;
 
 	/*
@@ -1991,7 +1996,21 @@ static int intel_dp_get_slice_height(int vactive)
 	 * lines is an optimal slice height, but any size can be used as long as
 	 * vertical active integer multiple and maximum vertical slice count
 	 * requirements are met.
+	 *
+	 * When the sink supports PSR2 or Panel Replay selective update, prefer
+	 * a slice height divisible by the sink's SU Y granularity so that
+	 * psr2_granularity_check() does not reject selective update under DSC.
 	 */
+	if (su_y_granularity > 1 && vactive % su_y_granularity == 0) {
+		int step = (su_y_granularity & 1) ?
+			su_y_granularity * 2 : su_y_granularity;
+
+		for (slice_height = roundup(108, step); slice_height < vactive;
+		     slice_height += step)
+			if (vactive % slice_height == 0)
+				return slice_height;
+	}
+
 	for (slice_height = 108; slice_height <= vactive; slice_height += 2)
 		if (vactive % slice_height == 0)
 			return slice_height;
@@ -2020,7 +2039,7 @@ static int intel_dp_dsc_compute_params(const struct intel_connector *connector,
 	vdsc_cfg->rc_model_size = DSC_RC_MODEL_SIZE_CONST;
 	vdsc_cfg->pic_height = crtc_state->hw.adjusted_mode.crtc_vdisplay;
 
-	vdsc_cfg->slice_height = intel_dp_get_slice_height(vdsc_cfg->pic_height);
+	vdsc_cfg->slice_height = intel_dp_get_slice_height(connector, vdsc_cfg->pic_height);
 
 	ret = intel_dsc_compute_params(crtc_state);
 	if (ret)
-- 
2.56.1


