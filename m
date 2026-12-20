From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: Luca Coelho <luciano.coelho@intel.com>, 
 =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v2 1/4] drm/i915/psr: Disable psr_dc5_dc6_wa_work on driver
 removal
Date: Sun, 20 Dec 2026 09:18:51 +0800
Message-Id: <20261220-i915-wa16025596647-v2-1-1797729526@gmail.com>
In-Reply-To: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
References: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797729531; l=4232;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=6S/nV0kcxvJWjpHOff045Uz+88xdL7bKDDysqG9qv+g=;
 b=6l1TRP5OIQADwkPfqbJgDmRp6OTCtee401/XRBLnWfqx4BC0l3Q4Ru3g5+7HZ6gz0Oy/aSbAc
 IbhVNTRuvF7DYzD/2pz87hdMsS90yGIj1dF6GbxTIk4/hZzfWiLCjTs
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When INTEL_DISPLAY_WA_16025596647 is active, gen9_set_dc_state() queues
display->psr_dc5_dc6_wa_work onto system_wq via intel_psr_notify_dc5_dc6(),
including during driver teardown power-domain transitions. Driver removal
only flushes display->wq.* workqueues and never cancels or disables
display->psr_dc5_dc6_wa_work, allowing psr_dc5_dc6_wa_work() to run after
intel_mode_config_cleanup() frees encoders and
intel_display_device_remove() frees struct intel_display, causing a
use-after-free.

Add intel_psr_dc5_dc6_wa_fini() using disable_work_sync() and invoke it
before intel_mode_config_cleanup() in intel_display_driver_remove_noirq(),
in intel_display_driver_remove_nogem() (for error paths skipping
remove_noirq), and in the intel_display_driver_probe_noirq() cleanup path.

Fixes: b7effa3238c7 ("drm/i915/psr: Add mechanism to notify PSR of DC5/6 enable disable")
Cc: Luca Coelho <luciano.coelho@intel.com>
Cc: Jouni Högander <jouni.hogander@intel.com>
Cc: Jani Nikula <jani.nikula@linux.intel.com>
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>
Cc: stable@vger.kernel.org
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 .../gpu/drm/i915/display/intel_display_driver.c  |  5 +++++
 drivers/gpu/drm/i915/display/intel_psr.c         | 16 ++++++++++++++++
 drivers/gpu/drm/i915/display/intel_psr.h         |  1 +
 3 files changed, 22 insertions(+)

diff --git a/drivers/gpu/drm/i915/display/intel_display_driver.c b/drivers/gpu/drm/i915/display/intel_display_driver.c
index c13471a..8ebda97 100644
--- a/drivers/gpu/drm/i915/display/intel_display_driver.c
+++ b/drivers/gpu/drm/i915/display/intel_display_driver.c
@@ -318,6 +318,7 @@ cleanup_wq_modeset:
 cleanup_wq_dp:
 	destroy_workqueue(display->hotplug.dp_wq);
 cleanup_pw_domain_dmc:
+	intel_psr_dc5_dc6_wa_fini(display);
 	intel_dmc_fini(display);
 	intel_display_power_driver_remove(display);
 cleanup_bios:
@@ -651,6 +652,8 @@ void intel_display_driver_remove_noirq(struct intel_display *display)
 
 	intel_hdcp_component_fini(display);
 
+	intel_psr_dc5_dc6_wa_fini(display);
+
 	intel_mode_config_cleanup(display);
 
 	intel_dp_tunnel_mgr_cleanup(display);
@@ -671,6 +674,8 @@ void intel_display_driver_remove_noirq(struct intel_display *display)
 /* part #3: call after gem init */
 void intel_display_driver_remove_nogem(struct intel_display *display)
 {
+	intel_psr_dc5_dc6_wa_fini(display);
+
 	intel_dmc_fini(display);
 
 	intel_display_power_driver_remove(display);
diff --git a/drivers/gpu/drm/i915/display/intel_psr.c b/drivers/gpu/drm/i915/display/intel_psr.c
index 6c68d63..c17fae3 100644
--- a/drivers/gpu/drm/i915/display/intel_psr.c
+++ b/drivers/gpu/drm/i915/display/intel_psr.c
@@ -4234,6 +4234,22 @@ void intel_psr_dc5_dc6_wa_init(struct intel_display *display)
 	INIT_WORK(&display->psr_dc5_dc6_wa_work, psr_dc5_dc6_wa_work);
 }
 
+/**
+ * intel_psr_dc5_dc6_wa_fini - Disable work for underrun on idle PSR HW bug wa
+ * @display: intel display struct
+ *
+ * Cancel and permanently disable psr_dc5_dc6_wa_work during driver removal so
+ * later DC state transitions cannot queue work after encoders or @display are
+ * freed.
+ */
+void intel_psr_dc5_dc6_wa_fini(struct intel_display *display)
+{
+	if (!intel_display_wa(display, INTEL_DISPLAY_WA_16025596647))
+		return;
+
+	disable_work_sync(&display->psr_dc5_dc6_wa_work);
+}
+
 /**
  * intel_psr_notify_pipe_change - Notify PSR about enable/disable of a pipe
  * @state: intel atomic state
diff --git a/drivers/gpu/drm/i915/display/intel_psr.h b/drivers/gpu/drm/i915/display/intel_psr.h
index d545fda..9e1c097 100644
--- a/drivers/gpu/drm/i915/display/intel_psr.h
+++ b/drivers/gpu/drm/i915/display/intel_psr.h
@@ -67,6 +67,7 @@ void intel_psr_notify_pipe_change(struct intel_atomic_state *state,
 				  struct intel_crtc *crtc, bool enable);
 void intel_psr_notify_dc5_dc6(struct intel_display *display);
 void intel_psr_dc5_dc6_wa_init(struct intel_display *display);
+void intel_psr_dc5_dc6_wa_fini(struct intel_display *display);
 void intel_psr_notify_vblank_enable_disable(struct intel_display *display,
 					    bool enable);
 bool intel_psr_link_ok(struct intel_dp *intel_dp);
-- 
2.56.1


