From: =?utf-8?q?=C5=81ukasz_Sobala?= <lsobala1@gmail.com>
Date: Fri, 11 Dec 2026 14:46:48 +0100
Subject: [PATCH] drm/xe/pm: Keep BO eviction for VFs on non-hibernation
 sleep
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-xe-pm-vf-evict-v1-1-7e4f71637384@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MQQqAMAzAviI9W7BlKvoV8SCzag/q2GQMZH93e
 AwkeSGIVwkwVi94iRr0vgpQXYE9lmsX1LUwcMMdMREmQXdi3LDI9kE2xpA0g+W2hxI5L5umfzj
 NOX8y21eTYAAAAA==
X-Change-ID: 20261211-xe-pm-vf-evict-24441e09c257
To: Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthew Auld <matthew.auld@intel.com>
Cc: intel-xe@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 =?utf-8?q?=C5=81ukasz_Sobala?= <lsobala1@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796996816; l=2158;
 i=lsobala1@gmail.com; s=20261210; h=from:subject:message-id;
 bh=3flo7qJ/xmddQXacw+/q2gtFiEqzTVcdKE5Ov8MuDqw=;
 b=aRzlxH5FfdJdISBq8yn2UX963AsmjXcclk/cEUKdhcDwt/TBldLuRcKY+a8N+9CtJDTtTZZoH
 wopbtwSEejYAdVuOgt5mzUjxpHrT/wrt5vd0Wpf8tpTxkSKl64zzEFk
X-Developer-Key: i=lsobala1@gmail.com; a=ed25519;
 pk=nfAcY66GdE+B34/xZ5p4WSzVNGCNw6apXNJuPuTZXgY=
X-Endpoint-Received: by B4 Relay for lsobala1@gmail.com/20261210 with auth_id=1828
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit be082ef8157b ("drm/xe/pm: skip BO eviction on iGPU for
non-hibernation sleep") skips BO eviction on iGPU unless entering
hibernation, since system RAM and stolen memory keep their contents.

A VF needs the eviction anyway. On suspend the GuC is soft reset, which
drops the CCS save/restore contexts the VF registered for migration.
They are only registered again on resume. If the VM is migrated in
between, the flat CCS state of BOs left in TT is not saved and is lost.

Keep evicting on VFs, as before that commit.

The Sashiko AI review found this issue in an earlier patch of mine [1]
that made a similar change. An AI coding assistant (Claude Code, Claude
Opus 5.5) wrote the code change. I reviewed it and tested drm-tip with
it on a Lunar Lake laptop, where it has no effect. I have no means
to test the VF case myself.

Link: https://lore.kernel.org/all/sashiko-outbox-262182@kernel.org/ [1]
Fixes: be082ef8157b ("drm/xe/pm: skip BO eviction on iGPU for non-hibernation sleep")
Suggested-by: Matthew Auld <matthew.auld@intel.com>
Signed-off-by: Łukasz Sobala <lsobala1@gmail.com>
---
Follow-up to my earlie patch, which should be dropped, as suggested
by Matthew Auld:
https://lore.kernel.org/all/20261210-xe-s2idle-no-evict-v1-1-96c43a44e590@gmail.com/
---
 drivers/gpu/drm/xe/xe_pm.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/xe/xe_pm.c b/drivers/gpu/drm/xe/xe_pm.c
index 19a46f3907fa..8bac2d3301b2 100644
--- a/drivers/gpu/drm/xe/xe_pm.c
+++ b/drivers/gpu/drm/xe/xe_pm.c
@@ -175,7 +175,11 @@ static void xe_rpm_lockmap_release(const struct xe_device *xe)
  */
 bool xe_pm_needs_bo_evict(struct xe_device *xe, bool hibernate)
 {
-	return IS_DGFX(xe) || hibernate;
+	/*
+	 * A VF loses its GuC CCS save/restore contexts on suspend, so the
+	 * flat CCS state would be lost if the VM were migrated meanwhile.
+	 */
+	return IS_DGFX(xe) || hibernate || IS_SRIOV_VF(xe);
 }
 
 /**

---
base-commit: c5778c6366dde1c876e72d116475178242030578
change-id: 20261211-xe-pm-vf-evict-24441e09c257

Best regards,
-- 
Łukasz Sobala <lsobala1@gmail.com>

