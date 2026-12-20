From: Qianyou Wu <qianywu@gmail.com>
To: intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org
Cc: Luca Coelho <luciano.coelho@intel.com>, 
 =?utf-8?q?Jouni_H=C3=B6gander?= <jouni.hogander@intel.com>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, Qianyou Wu <qianywu@gmail.com>
Subject: [PATCH v2 2/4] drm/i915/psr: Fix inverted pkg_c_latency_used check
 in psr_dc5_dc6_wa_work()
Date: Sun, 20 Dec 2026 09:18:51 +0800
Message-Id: <20261220-i915-wa16025596647-v2-2-1797729526@gmail.com>
In-Reply-To: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
References: <20261220-i915-wa16025596647-v2-0-1797729526@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797729531; l=1583;
 i=qianywu@gmail.com; s=20261217; h=from:subject:message-id;
 bh=msmhqEMC39V4Voih2gUVj6m1Bjg7irxFPiv29Wdcu20=;
 b=PGd/y74ePkkXCjNDQ6liz6i1PK/wGOVXLaiHl9jI5rc1NWRJqviQ3I2JqWkLmCJIvAaFTr18F
 /7nRgWLr0mVCY6FtCIgxDu8vE5bOLtwiRCutvtc3BZCTha+ykD/yDGK
X-Developer-Key: i=qianywu@gmail.com; a=ed25519;
 pk=Nthg+JDZMJ66YGVlWLzIr5xCrxmmrALxLFo1e+2MFcg=
X-Endpoint-Received: by B4 Relay for qianywu@gmail.com/20261217 with auth_id=1905
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

psr_dc5_dc6_wa_work() currently checks !intel_dp->psr.pkg_c_latency_used
before calling intel_psr_apply_underrun_on_idle_wa_locked(), which
immediately returns when !intel_dp->psr.pkg_c_latency_used. As a result,
psr_dc5_dc6_wa_work() is always a no-op while still waking system_wq and
taking intel_dp->psr.lock on every DC state transition.

Drop the stray negation so it matches
intel_psr_notify_vblank_enable_disable() and actually applies
Wa_16025596647 when pkg_c_latency_used is set.

Fixes: 9b1795e9b0ae ("drm/i915/psr: Underrun on idle PSR wa only when pkgc latency > delayed vblank")
Cc: Luca Coelho <luciano.coelho@intel.com>
Cc: Jouni Högander <jouni.hogander@intel.com>
Cc: Jani Nikula <jani.nikula@linux.intel.com>
Cc: Rodrigo Vivi <rodrigo.vivi@intel.com>
Cc: stable@vger.kernel.org
Signed-off-by: Qianyou Wu <qianywu@gmail.com>
---
 drivers/gpu/drm/i915/display/intel_psr.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/i915/display/intel_psr.c b/drivers/gpu/drm/i915/display/intel_psr.c
index c17fae3..6aff711 100644
--- a/drivers/gpu/drm/i915/display/intel_psr.c
+++ b/drivers/gpu/drm/i915/display/intel_psr.c
@@ -4197,7 +4197,7 @@ static void psr_dc5_dc6_wa_work(struct work_struct *work)
 		mutex_lock(&intel_dp->psr.lock);
 
 		if (intel_dp->psr.enabled && !intel_dp->psr.panel_replay_enabled &&
-		    !intel_dp->psr.pkg_c_latency_used)
+		    intel_dp->psr.pkg_c_latency_used)
 			intel_psr_apply_underrun_on_idle_wa_locked(intel_dp);
 
 		mutex_unlock(&intel_dp->psr.lock);
-- 
2.56.1


