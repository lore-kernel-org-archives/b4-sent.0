From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: Luca Coelho <luciano.coelho@intel.com>, 
 =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v2 4/4] drm/i915/wa: Fix logical operator for
 Wa_16025596647
Date: Sun, 20 Dec 2026 09:18:51 +0800
Message-Id: <20261220-i915-wa16025596647-v2-4-1797729526@gmail.com>
In-Reply-To: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
References: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797729531; l=2032;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=iWRdg77pkaTpPvG5YDpSJnBi+rGl05yxdw7PAodcO+A=;
 b=i5QicOJIFSKpfhZa2efLwFXZ4MojCNTGdz/N6w23wnkGhDYWn4r0+XmS9Go1KRE1wmWtgVvYx
 jeogn3xrOCmCTH/8prrjdvVQzLdtHg2pbl2Pikm9eM1udCpgyzaEpGd
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit bbcf7efbd1b6 ("drm/i915/display: convert W/As in intel_psr.c to
new framework") inverted the negative guard:

  if (DISPLAY_VER(display) != 20 &&
      !IS_DISPLAY_VERx100_STEP(display, 3000, STEP_A0, STEP_B0))
      return;

into:

  return DISPLAY_VER(display) == 20 &&
         IS_DISPLAY_VERx100_STEP(display, 3000, STEP_A0, STEP_B0);

Because DISPLAY_VER(display) cannot simultaneously be 20 and 30,
INTEL_DISPLAY_WA_16025596647 always evaluates to false, leaving the
workaround half-applied on Lunar Lake and Panther Lake A0 (e.g.,
intel_psr_dc5_dc6_wa_init() skips INIT_WORK() while inline checks in
intel_psr.c still use ||).

Fix the operator to ||. The preceding patches fix the latent
psr_dc5_dc6_wa_work lifecycle, pkg_c_latency_used check, and pipe-change
tracking bugs before re-enabling the workaround.

Fixes: bbcf7efbd1b6 ("drm/i915/display: convert W/As in intel_psr.c to new framework")
Cc: Luca Coelho <luciano.coelho@intel.com>
Cc: Jouni Högander <jouni.hogander@intel.com>
Cc: Jani Nikula <jani.nikula@linux.intel.com>
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>
Cc: <stable@vger.kernel.org> # v7.1+
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/gpu/drm/i915/display/intel_display_wa.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/i915/display/intel_display_wa.c b/drivers/gpu/drm/i915/display/intel_display_wa.c
index cc0b28d..2b85dc1 100644
--- a/drivers/gpu/drm/i915/display/intel_display_wa.c
+++ b/drivers/gpu/drm/i915/display/intel_display_wa.c
@@ -137,7 +137,7 @@ bool __intel_display_wa(struct intel_display *display, enum intel_display_wa wa,
 		/* This is a GT workaround. */
 		return display->parent->wa && display->parent->wa->wa_16023588340(display->drm);
 	case INTEL_DISPLAY_WA_16025596647:
-		return DISPLAY_VER(display) == 20 &&
+		return DISPLAY_VER(display) == 20 ||
 			IS_DISPLAY_VERx100_STEP(display, 3000,
 						STEP_A0, STEP_B0);
 	case INTEL_DISPLAY_WA_16029024088:
-- 
2.56.1


