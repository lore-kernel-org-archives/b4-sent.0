From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:55:26 +0200
Subject: [PATCH] drm/radeon: look up the bo_va again in
 radeon_gem_va_update_vm()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-12-v1-1-08faac2baebf@akamai.com>
X-B4-Tracking: v=1; b=H4sIAL2tM2sC/yXMQQqAIBCF4avErBOcAUO6SrQom2paVGhFIN49q
 +UH/3sRAnvhAHURwfMlQbY1A8sC3NytEysZsoE0VUhk1a6QlGV01hhCgxpyunse5f5umvZ3OPu
 F3fFuIaUHsS4Rr2gAAAA=
X-Change-ID: 20261228-p-12-8e1c85521510
To: Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548926; l=4405;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=vYWQsJ58Fvlg8Xx+EhmfCMpj6xgW57e8E9GiXqMsiis=;
 b=iOtjRmV7sYMRvrU18f7uirdubSqADvg4RruKfmnYxIxrtyi2x2H5o/6Yqky7xYwBy2vvMjp39
 HsHo5W2jDFFB5XOrVqxlrvDuQEESNqpJEKLnxPjErK7MHUCdwhSX3G0
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

radeon_gem_va_ioctl() finds the bo_va with the BO reserved, but
radeon_vm_bo_set_addr() unreserves the BO before
radeon_gem_va_update_vm() runs. A concurrent GEM_CLOSE of the same
handle can then remove the bo_va with radeon_vm_bo_rmv(): a mapped
bo_va is put on vm->freed and freed by the next radeon_vm_clear_freed(),
which radeon_gem_va_update_vm() itself calls, and an unmapped one is
freed at once. radeon_gem_va_update_vm() keeps using the bo_va pointer
after that, which is a use-after-free.

Commit 6fb15dcbcf4f ("drm/radeon: check bo_va->bo is non-NULL before
using it") added a check of bo_va->bo after radeon_vm_clear_freed(),
which avoids the NULL pointer dereference but not the use of the freed
bo_va.

Pass the VM and the BO to radeon_gem_va_update_vm() instead of the
bo_va. The ioctl holds a reference to the GEM object, so the BO stays
alive. Look the bo_va up again once the BO is reserved and vm->mutex is
held; the bo_va list of the BO only changes under its reservation, so
the bo_va cannot be removed while it is used. If it is gone, there is
nothing to update.

Found with an AI-assisted code review (Claude Code).
Compile-tested only; not tested on hardware.

Fixes: 2f2624c23511 ("drm/radeon: update the VM after setting BO address v4")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 drivers/gpu/drm/radeon/radeon_gem.c | 26 +++++++++++++++++---------
 1 file changed, 17 insertions(+), 9 deletions(-)

diff --git a/drivers/gpu/drm/radeon/radeon_gem.c b/drivers/gpu/drm/radeon/radeon_gem.c
index 8ce180e22d1d..a423e4b393b0 100644
--- a/drivers/gpu/drm/radeon/radeon_gem.c
+++ b/drivers/gpu/drm/radeon/radeon_gem.c
@@ -598,15 +598,22 @@ int radeon_gem_get_tiling_ioctl(struct drm_device *dev, void *data,
  * radeon_gem_va_update_vm -update the bo_va in its VM
  *
  * @rdev: radeon_device pointer
- * @bo_va: bo_va to update
+ * @vm: VM the bo_va belongs to
+ * @rbo: BO of the bo_va to update
  *
  * Update the bo_va directly after setting it's address. Errors are not
  * vital here, so they are not reported back to userspace.
+ *
+ * The BO is not reserved when this is called, so the bo_va can be removed
+ * and freed concurrently (e.g. by closing the GEM handle). Look it up again
+ * once the BO is reserved.
  */
 static void radeon_gem_va_update_vm(struct radeon_device *rdev,
-				    struct radeon_bo_va *bo_va)
+				    struct radeon_vm *vm,
+				    struct radeon_bo *rbo)
 {
 	struct radeon_bo_list *vm_bos, *entry;
+	struct radeon_bo_va *bo_va;
 	struct list_head list;
 	struct drm_exec exec;
 	unsigned domain;
@@ -614,7 +621,7 @@ static void radeon_gem_va_update_vm(struct radeon_device *rdev,
 
 	INIT_LIST_HEAD(&list);
 
-	vm_bos = radeon_vm_get_bos(rdev, bo_va->vm, &list);
+	vm_bos = radeon_vm_get_bos(rdev, vm, &list);
 	if (!vm_bos)
 		return;
 
@@ -628,7 +635,7 @@ static void radeon_gem_va_update_vm(struct radeon_device *rdev,
 				goto error_cleanup;
 		}
 
-		r = drm_exec_prepare_obj(&exec, &bo_va->bo->tbo.base, 1);
+		r = drm_exec_prepare_obj(&exec, &rbo->tbo.base, 1);
 		drm_exec_retry_on_contention(&exec);
 		if (unlikely(r))
 			goto error_cleanup;
@@ -642,16 +649,17 @@ static void radeon_gem_va_update_vm(struct radeon_device *rdev,
 			goto error_cleanup;
 	}
 
-	mutex_lock(&bo_va->vm->mutex);
-	r = radeon_vm_clear_freed(rdev, bo_va->vm);
+	mutex_lock(&vm->mutex);
+	r = radeon_vm_clear_freed(rdev, vm);
 	if (r)
 		goto error_unlock;
 
-	if (bo_va->it.start && bo_va->bo)
+	bo_va = radeon_vm_bo_find(vm, rbo);
+	if (bo_va && bo_va->it.start && bo_va->bo)
 		r = radeon_vm_bo_update(rdev, bo_va, bo_va->bo->tbo.resource);
 
 error_unlock:
-	mutex_unlock(&bo_va->vm->mutex);
+	mutex_unlock(&vm->mutex);
 
 error_cleanup:
 	drm_exec_fini(&exec);
@@ -757,7 +765,7 @@ int radeon_gem_va_ioctl(struct drm_device *dev, void *data,
 		break;
 	}
 	if (!r)
-		radeon_gem_va_update_vm(rdev, bo_va);
+		radeon_gem_va_update_vm(rdev, &fpriv->vm, rbo);
 	args->operation = RADEON_VA_RESULT_OK;
 	if (r) {
 		args->operation = RADEON_VA_RESULT_ERROR;

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-12-8e1c85521510

Best regards,
--  
Shahak Morag <smorag@akamai.com>

