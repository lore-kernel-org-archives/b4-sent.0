From: =?utf-8?q?=C5=81ukasz_Sobala?= <lsobala1@gmail.com>
Date: Thu, 10 Dec 2026 23:37:57 +0100
Subject: [PATCH] drm/xe/pm: Skip flat CCS TT eviction for suspend-to-idle
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261210-xe-s2idle-no-evict-v1-1-96c43a44e590@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avIrBvQgSy6SrSonGogLDRCEO+et
 PyL9zNEDsIRBpUh8CtRLl/DNArWY/Y7o7jaQJqsIaMxMUYSdzL6CytYH+yt61omcnqxUOEdeJP
 0T8eplA+EAmMhZAAAAA==
X-Change-ID: 20261210-xe-s2idle-no-evict-86d75e22d0b6
To: Matthew Brost <matthew.brost@intel.com>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, Matthew Auld <matthew.auld@intel.com>, 
 Lucas De Marchi <demarchi@kernel.org>
Cc: intel-xe@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 =?utf-8?q?=C5=81ukasz_Sobala?= <lsobala1@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796942281; l=7415;
 i=lsobala1@gmail.com; s=20261210; h=from:subject:message-id;
 bh=gCs+XOWjJpjMW/OtXqSRO/Uf2SNzO5j7Dk60o9XC+9U=;
 b=X3pzHRvkdFI2oKbEPn2JSEF1iW29A/i86wn3vZXJI3m7winmgKFbcdIwiXP/xO05Q7so0Ndwi
 xwNdiZrWUoBAKqQpepafnXAsKe+RHk3NKcdZW5QGjLDgyZTi5HGpFFj
X-Developer-Key: i=lsobala1@gmail.com; a=ed25519;
 pk=nfAcY66GdE+B34/xZ5p4WSzVNGCNw6apXNJuPuTZXgY=
X-Endpoint-Received: by B4 Relay for lsobala1@gmail.com/20261210 with auth_id=1828
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit be7eeaba2a11 ("drm/xe: handle flat ccs during hibernation on igpu")
evicts all user BOs from TT to SYSTEM on igpu with flat CCS, because the
CCS state lives in stolen memory, which is not part of the hibernation
image. The eviction runs on every system suspend though, including
suspend-to-idle, where all memory keeps its contents and the CCS state
survives.

This costs some speed, growing with the amount of user BO memory in TT.
On a Lunar Lake laptop (Zenbook S 14) shortly after boot, 651 MiB of BOs
were evicted on suspend and moved back on first use in the ~8 seconds
after resume. With more GPU memory in use, the PM notifier phase of
suspend took 6-7 seconds and the desktop was unresponsive for about 5
seconds after every resume.

Skip the TT eviction when entering suspend-to-idle. xe_pm_suspend() uses
pm_suspend_target_state. The PM notifier runs before that is set, so it
checks the default mem sleep state; if that guess is wrong,
xe_pm_suspend() still evicts. Hibernation, S3, runtime D3cold and dgfx
are unchanged. With this change the desktop responds immediately after
resume. S3 could not be tested, as this laptop does not resume from it.

An AI coding assistant (Claude Code, Claude Opus 5.5) found the cause
from kernel logs and an xe_bo_move trace and wrote the code change. I
reviewed it, rewrote parts of this message and tested s2idle and
hibernation.

Fixes: be7eeaba2a11 ("drm/xe: handle flat ccs during hibernation on igpu")
Cc: Matthew Auld <matthew.auld@intel.com>
Signed-off-by: Łukasz Sobala <lsobala1@gmail.com>
---
This affects all integrated GPUs with flat CCS (Lunar Lake and newer).
This is my first kernel patch, so please let me know if anything about
the submission should be done differently.
---
 drivers/gpu/drm/xe/tests/xe_bo.c |  2 +-
 drivers/gpu/drm/xe/xe_bo_evict.c | 17 +++++++++++++----
 drivers/gpu/drm/xe/xe_bo_evict.h |  6 ++++--
 drivers/gpu/drm/xe/xe_pm.c       | 15 ++++++++++++---
 4 files changed, 30 insertions(+), 10 deletions(-)

diff --git a/drivers/gpu/drm/xe/tests/xe_bo.c b/drivers/gpu/drm/xe/tests/xe_bo.c
index 6a17e13d58cf..fad7be8881c1 100644
--- a/drivers/gpu/drm/xe/tests/xe_bo.c
+++ b/drivers/gpu/drm/xe/tests/xe_bo.c
@@ -469,7 +469,7 @@ static int evict_test_run_tile(struct xe_device *xe, struct xe_tile *tile, struc
 			goto cleanup_external;
 		}
 
-		err = xe_bo_evict_all(xe);
+		err = xe_bo_evict_all(xe, false);
 		if (err) {
 			KUNIT_FAIL(test, "evict err=%pe\n", ERR_PTR(err));
 			goto cleanup_all;
diff --git a/drivers/gpu/drm/xe/xe_bo_evict.c b/drivers/gpu/drm/xe/xe_bo_evict.c
index 7661fca7f278..24ad5e6c4522 100644
--- a/drivers/gpu/drm/xe/xe_bo_evict.c
+++ b/drivers/gpu/drm/xe/xe_bo_evict.c
@@ -107,12 +107,14 @@ void xe_bo_notifier_unprepare_all_pinned(struct xe_device *xe)
 /**
  * xe_bo_evict_all_user - evict all non-pinned user BOs from VRAM
  * @xe: xe device
+ * @s2idle: entering suspend-to-idle, so igpu flat CCS state survives and
+ *          user BOs in TT do not need to be evicted
  *
  * Evict non-pinned user BOs (via GPU).
  *
  * Evict == move VRAM BOs to temporary (typically system) memory.
  */
-int xe_bo_evict_all_user(struct xe_device *xe)
+int xe_bo_evict_all_user(struct xe_device *xe, bool s2idle)
 {
 	struct ttm_device *bdev = &xe->ttm;
 	u32 mem_type;
@@ -130,8 +132,13 @@ int xe_bo_evict_all_user(struct xe_device *xe)
 		 *
 		 * This can be further improved by only evicting objects that we know have actually
 		 * used a compression enabled PAT index.
+		 *
+		 * During suspend-to-idle all system memory, including stolen memory, keeps its
+		 * contents, so the CCS state survives. Evicting there only costs time on suspend
+		 * and stalls userspace on resume, when every BO has to be moved back on next use.
 		 */
-		if (mem_type == XE_PL_TT && (IS_DGFX(xe) || !xe_device_has_flat_ccs(xe)))
+		if (mem_type == XE_PL_TT &&
+		    (IS_DGFX(xe) || !xe_device_has_flat_ccs(xe) || s2idle))
 			continue;
 
 		if (man) {
@@ -147,6 +154,8 @@ int xe_bo_evict_all_user(struct xe_device *xe)
 /**
  * xe_bo_evict_all - evict all BOs from VRAM
  * @xe: xe device
+ * @s2idle: entering suspend-to-idle, so igpu flat CCS state survives and
+ *          user BOs in TT do not need to be evicted
  *
  * Evict non-pinned user BOs first (via GPU), evict pinned external BOs next
  * (via GPU), wait for evictions, and finally evict pinned kernel BOs via CPU.
@@ -157,13 +166,13 @@ int xe_bo_evict_all_user(struct xe_device *xe)
  * This function should be called before the device goes into a suspend state
  * where the VRAM loses power.
  */
-int xe_bo_evict_all(struct xe_device *xe)
+int xe_bo_evict_all(struct xe_device *xe, bool s2idle)
 {
 	struct xe_tile *tile;
 	u8 id;
 	int ret;
 
-	ret = xe_bo_evict_all_user(xe);
+	ret = xe_bo_evict_all_user(xe, s2idle);
 	if (ret)
 		return ret;
 
diff --git a/drivers/gpu/drm/xe/xe_bo_evict.h b/drivers/gpu/drm/xe/xe_bo_evict.h
index e8385cb7f5e9..7a40bd43452e 100644
--- a/drivers/gpu/drm/xe/xe_bo_evict.h
+++ b/drivers/gpu/drm/xe/xe_bo_evict.h
@@ -6,10 +6,12 @@
 #ifndef _XE_BO_EVICT_H_
 #define _XE_BO_EVICT_H_
 
+#include <linux/types.h>
+
 struct xe_device;
 
-int xe_bo_evict_all(struct xe_device *xe);
-int xe_bo_evict_all_user(struct xe_device *xe);
+int xe_bo_evict_all(struct xe_device *xe, bool s2idle);
+int xe_bo_evict_all_user(struct xe_device *xe, bool s2idle);
 int xe_bo_notifier_prepare_all_pinned(struct xe_device *xe);
 void xe_bo_notifier_unprepare_all_pinned(struct xe_device *xe);
 int xe_bo_restore_early(struct xe_device *xe);
diff --git a/drivers/gpu/drm/xe/xe_pm.c b/drivers/gpu/drm/xe/xe_pm.c
index d95f0d128ed4..e96fe3db1751 100644
--- a/drivers/gpu/drm/xe/xe_pm.c
+++ b/drivers/gpu/drm/xe/xe_pm.c
@@ -194,7 +194,7 @@ int xe_pm_suspend(struct xe_device *xe)
 	xe_display_pm_suspend(xe);
 
 	/* FIXME: Super racey... */
-	err = xe_bo_evict_all(xe);
+	err = xe_bo_evict_all(xe, pm_suspend_target_state == PM_SUSPEND_TO_IDLE);
 	if (err)
 		goto err_display;
 
@@ -460,12 +460,21 @@ static int xe_pm_notifier_callback(struct notifier_block *nb,
 	{
 		struct xe_validation_ctx ctx;
 
+		/*
+		 * The target sleep state is not known yet at this point, so
+		 * assume the default one. If that guess is wrong and eviction
+		 * is skipped here, xe_pm_suspend() still evicts, since
+		 * pm_suspend_target_state is accurate by then.
+		 */
+		bool s2idle = action == PM_SUSPEND_PREPARE &&
+			      pm_suspend_default_s2idle();
+
 		reinit_completion(&xe->pm_block);
 		xe_pm_block_begin_signalling();
 		xe_pm_runtime_get(xe);
 		(void)xe_validation_ctx_init(&ctx, &xe->val, NULL,
 					     (struct xe_val_flags) {.exclusive = true});
-		err = xe_bo_evict_all_user(xe);
+		err = xe_bo_evict_all_user(xe, s2idle);
 		xe_validation_ctx_fini(&ctx);
 		if (err)
 			drm_dbg(&xe->drm, "Notifier evict user failed (%d)\n", err);
@@ -648,7 +657,7 @@ int xe_pm_runtime_suspend(struct xe_device *xe)
 	xe_display_pm_runtime_suspend(xe);
 
 	if (xe->d3cold.allowed) {
-		err = xe_bo_evict_all(xe);
+		err = xe_bo_evict_all(xe, false);
 		if (err)
 			goto out_resume;
 	}

---
base-commit: 07aa4b02beee4a457f4d96b3a26d1a51faa2538f
change-id: 20261210-xe-s2idle-no-evict-86d75e22d0b6

Best regards,
-- 
Łukasz Sobala <lsobala1@gmail.com>

