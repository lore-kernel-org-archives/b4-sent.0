From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, Mika Kahola <mika.kahola@intel.com>, 
 Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH RESEND] drm/i915/psr: Quirk SU Y granularity to 8 on Xiaomi
 Book Pro 14 2026
Date: Thu, 17 Dec 2026 15:44:57 +0800
Message-Id: <20261217-xiaomi-psr2-su-gran-resend-1-1797493497@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797493497; l=7179;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=tYJGUQOx+K2ZCmBALslegEqKctnn7LvbzpKFy9xm3HY=;
 b=drLZXx/m4lFDUXIv3G5nBztG6VoNqiNiy7oP9FJz51EYO7ckuC+GWTxKvcoYbO52iRijOcZsp
 BY7CgmFl1wKAJ3dSn0pAiMbkUn3ylG6cibXe1ekXkJ6iXX8IRfeu9U7
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The eDP OLED panel on Xiaomi Book Pro 14 2026 (EDID EDO/0x4503,
"EDO14.55", 3120x2080@120Hz/60Hz, Himax TCON DPCD OUI 94-0b-d5)
advertises DP_PSR2_SU_Y_GRANULARITY = 4 (DPCD 0x0074 = 0x04), but the
sink hardware actually requires 8-line vertical alignment for PSR2
selective updates.

On a Xiaomi Book Pro 14 2026 (8086:b080, subsystem 1d72:2424), any
partial selective update with y1 or y2 congruent to 4 (mod 8) -- e.g.
PSR2_MAN_TRK_CTL = 0x8064080f (y = 100..2064) -- immediately produces
horizontal display corruption and triggers DPCD 0x2006 = 0x01 (PSR link
CRC error). Enforcing a minimum SU Y granularity of 8 eliminates all
corruption at both 120 Hz and 60 Hz, including strictly 8-aligned
(non-16-aligned) updates such as y = 456..1096 and y = 96..1992, while
keeping Sink PSR error status at 0x0 and entering PSR2 sleep/standby
normally (2080 is divisible by 8).

Replace the earlier QUIRK_DISABLE_PSR2 workaround for Xiaomi Book Pro 14
2026 with a DPCD quirk (QUIRK_PSR2_MIN_SU_Y_GRANULARITY_8) scoped to
subsystem 1d72:2424 and sink OUI 94-0b-d5 with DEVICE_ID_ANY (covering
both 0xb080 and 0xb081 SKUs), restoring PSR2 selective fetch support.
Since Xiaomi Book Pro 14 2026 was the sole user of QUIRK_DISABLE_PSR2,
remove the unused quirk as well.

Fixes: 5e79af5db00b ("drm/i915/psr: Disable PSR2 on Xiaomi Book Pro 14 2026 as a quirk")
Link: https://gitlab.freedesktop.org/drm/xe/kernel/-/work_items/7677
Link: https://gitlab.freedesktop.org/drm/xe/kernel/-/work_items/9575
Closes: https://gitlab.freedesktop.org/drm/xe/kernel/-/work_items/9789
Cc: Jouni Högander <jouni.hogander@intel.com>
Cc: Jani Nikula <jani.nikula@linux.intel.com>
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>
Cc: Mika Kahola <mika.kahola@intel.com>
Cc: <stable@vger.kernel.org> # v7.2+
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---

Resending cleanly via b4 web submission (the previous copy sent via Gmail API
had lines >78 chars hard-wrapped, causing git am / CI to fail). No code changes.

Re: Jouni's question on how this was figured out -- after narrowing the display
corruption to PSR2 selective updates (DPCD 0x2006 = 0x01) on 7.3.8, I added a
small debug module parameter on xe to live-override SU Y granularity (4/8/16/32)
and other PSR2 knobs, cycled PSR via i915_edp_psr_debug, and correlated
intel_reg PSR2_MAN_TRK_CTL (0x60910) with DPCD 0x2006 W1C reads over
/dev/drm_dp_aux0 while moving the cursor. Every partial SU with y1 or y2 == 4
(mod 8) immediately triggered DPCD 0x2006 = 0x01 and horizontal corruption,
whereas >= 8 alignment (including non-16 multiples like y=456..1096 and
y=96..1992) stayed completely clean.

Hardware capture notes (Xiaomi Book Pro 14 2026, TM2424, 8086:b080, 1d72:2424):
  EDID: EDO/0x4503 ("EDO14.55"), 3120x2080@120Hz (vtotal=2232) & 60Hz (vtotal=4464)
  DPCD 0x0070..0x0074: 03 30 30 0c 04 (PSR2+Y, SU gran req, X=3120, Y=4)
  DPCD 0x0400..0x0408: 94 0b d5 00 00 00 00 00 00 (Himax TCON OUI 94-0b-d5)
  Tested A-B-A on drm-tip-equivalent 7.3.8: y_gran=4 corrupts immediately
  (PSR2_MAN_TRK_CTL=0x8064080f, y=100..2064, DPCD 0x2006=0x01); y_gran=8/16/32
  clean at both 120Hz (y=456..1096) and 60Hz (y=96..1992), DPCD 0x2006=0x00.

 drivers/gpu/drm/i915/display/intel_psr.c    |  6 ++---
 drivers/gpu/drm/i915/display/intel_quirks.c | 26 +++++++++++++--------
 drivers/gpu/drm/i915/display/intel_quirks.h |  2 +-
 3 files changed, 20 insertions(+), 14 deletions(-)

diff --git a/drivers/gpu/drm/i915/display/intel_psr.c b/drivers/gpu/drm/i915/display/intel_psr.c
index 6c68d63..14e2fdc 100644
--- a/drivers/gpu/drm/i915/display/intel_psr.c
+++ b/drivers/gpu/drm/i915/display/intel_psr.c
@@ -526,6 +526,9 @@ static void _psr_compute_su_granularity(struct intel_dp *intel_dp,
 		y = 1;
 
 exit:
+	if (intel_has_dpcd_quirk(intel_dp, QUIRK_PSR2_MIN_SU_Y_GRANULARITY_8))
+		y = max_t(u8, y, 8);
+
 	connector->dp.psr_caps.su_w_granularity = le16_to_cpu(w);
 	connector->dp.psr_caps.su_y_granularity = y;
 }
@@ -685,9 +688,6 @@ static void _psr_init_dpcd(struct intel_dp *intel_dp, struct intel_connector *co
 
 	connector->dp.psr_caps.sync_latency = intel_dp_get_sink_sync_latency(intel_dp);
 
-	if (intel_has_quirk(display, QUIRK_DISABLE_PSR2))
-		return;
-
 	if (DISPLAY_VER(display) >= 9 &&
 	    connector->dp.psr_caps.dpcd[0] >= DP_PSR2_WITH_Y_COORD_IS_SUPPORTED) {
 		bool y_req = connector->dp.psr_caps.dpcd[1] &
diff --git a/drivers/gpu/drm/i915/display/intel_quirks.c b/drivers/gpu/drm/i915/display/intel_quirks.c
index ec3a79c..f5690a7 100644
--- a/drivers/gpu/drm/i915/display/intel_quirks.c
+++ b/drivers/gpu/drm/i915/display/intel_quirks.c
@@ -94,12 +94,6 @@ static void quirk_disable_edp_panel_replay(struct intel_dp *intel_dp)
 	drm_info(display->drm, "Applying disable Panel Replay quirk\n");
 }
 
-static void quirk_disable_psr2(struct intel_display *display)
-{
-	intel_set_quirk(display, QUIRK_DISABLE_PSR2);
-	drm_info(display->drm, "PSR2 support not currently available for this setup, applying disable PSR2 quirk\n");
-}
-
 static void quirk_enable_dpcd_backlight(struct intel_dp *intel_dp)
 {
 	struct intel_display *display = to_intel_display(intel_dp);
@@ -118,6 +112,14 @@ static void quirk_allow_edp_joiner(struct intel_display *display)
 	drm_info(display->drm, "Applying allow eDP joiner quirk\n");
 }
 
+static void quirk_psr2_min_su_y_granularity_8(struct intel_dp *intel_dp)
+{
+	struct intel_display *display = to_intel_display(intel_dp);
+
+	intel_set_dpcd_quirk(intel_dp, QUIRK_PSR2_MIN_SU_Y_GRANULARITY_8);
+	drm_info(display->drm, "Applying PSR2 minimum SU Y granularity of 8 quirk\n");
+}
+
 struct intel_quirk {
 	int device;
 	int subsystem_vendor;
@@ -278,10 +280,6 @@ static struct intel_quirk intel_quirks[] = {
 	/* HP Pavilion Plus Laptop 14-ew1xxx */
 	{ 0x7d55, 0x103c, 0x8c31, quirk_edp_limit_rate_hbr2 },
 
-	/* Xiaomi Book Pro 14 2026 */
-	{ 0xb081, 0x1d72, 0x2424, quirk_disable_psr2 },
-	{ 0xb080, 0x1d72, 0x2424, quirk_disable_psr2 },
-
 	/* ASUS ROG Strix SCAR 18 G835LXG */
 	{ 0x7d67, 0x1043, 0x3b29, quirk_allow_edp_joiner },
 };
@@ -327,6 +325,14 @@ static const struct intel_dpcd_quirk intel_dpcd_quirks[] = {
 		.sink_oui = SINK_OUI(0x38, 0xec, 0x11),
 		.hook = quirk_enable_dpcd_backlight,
 	},
+	/* Xiaomi Book Pro 14 2026 */
+	{
+		.device = DEVICE_ID_ANY,
+		.subsystem_vendor = 0x1d72,
+		.subsystem_device = 0x2424,
+		.sink_oui = SINK_OUI(0x94, 0x0b, 0xd5),
+		.hook = quirk_psr2_min_su_y_granularity_8,
+	},
 };
 
 void intel_init_quirks(struct intel_display *display)
diff --git a/drivers/gpu/drm/i915/display/intel_quirks.h b/drivers/gpu/drm/i915/display/intel_quirks.h
index c64d0fc..1bd25a5 100644
--- a/drivers/gpu/drm/i915/display/intel_quirks.h
+++ b/drivers/gpu/drm/i915/display/intel_quirks.h
@@ -22,9 +22,9 @@ enum intel_quirk_id {
 	QUIRK_FW_SYNC_LEN,
 	QUIRK_EDP_LIMIT_RATE_HBR2,
 	QUIRK_DISABLE_EDP_PANEL_REPLAY,
-	QUIRK_DISABLE_PSR2,
 	QUIRK_ENABLE_DPCD_BACKLIGHT,
 	QUIRK_ALLOW_EDP_JOINER,
+	QUIRK_PSR2_MIN_SU_Y_GRANULARITY_8,
 };
 
 void intel_init_quirks(struct intel_display *display);
-- 
2.56.1


