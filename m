From: Dave Airlie <airlied@redhat.com>
Date: Thu, 17 Dec 2026 14:36:28 +1000
Subject: [PATCH v5 2/2] drm/nouveau: don't wait for buffer idle on every
 move
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-nouveau-bo-wait-v5-2-17adcaaedddc@redhat.com>
References: <20261217-nouveau-bo-wait-v5-0-17adcaaedddc@redhat.com>
In-Reply-To: <20261217-nouveau-bo-wait-v5-0-17adcaaedddc@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 "Thomas H.P. Andersen" <phomes@gmail.com>, Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3433; i=airlied@redhat.com;
 h=from:subject:message-id; bh=XVSu0Q5XZWMXtO8sRoCiE86VEm5s8mOFYhKET42a5AQ=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrI2bTkg+eHdJ2vwZx1BcbyMkbKLPHoozR7tcSd
 USOt6PvmgqJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayNm0wAKCRAMdPNZecSG
 vpijD/4xQE1IUdxr9IjLoZvxaH5h/VURMDQtnLkT0WsNuQwkS1i/KdH2HDDZ5sZZa4b60Z6DMrz
 qUfKRkxHbxDOz2CjxLz6TYNjEVIGMK1cOAiSFiWDZpLtfFxSlvuPL64XZX3zqXk+NfZ18kkppWb
 xGmID3facxzRe1AXyO7DvxE7Tv0qUyiDgoGMSeMwTxAPwBi9Dy0ZZ9NwWJc/RD27PTaj6nn8LHy
 rzFnKPv+H4uYvPCaZocW3kcHr+aN9QuWv5zM8gzwysGAjxtFnpVgX1T/jcq5hZFx1KNEyXUNo1j
 bMxPCFAkibD7XS64FZF1sEWenvwtNNVhJPl2kJX0/nQP/D0lCdw8XnKzVybPsOhUAbKBMXN9XCT
 jxXnhdlIE0prlCxh0zVocj08NeBUwUNhT+GQkS+EDVjn5RU9Q9cKw9ycUq6qsPMt+WqIkOcWSpd
 bI2PY1zBHxHQ0V53TdudqRN9Ur4WzKW/65ntgT5D0pQMT2jURWOQvzqlmIC9psVGJZHL+I2toTz
 rXVg1uhSq6ezb+zzu75aq+Vr4bEEOxnebyq5UbWZ5SsSFXFL6BZm+2YkmKWKFmkjrY/4qPFkFJM
 HWtA4guY2MFUw1hiUgk3ww7cWg+1ZYpwxiB3goUz1E58/TILkrn7JYR8RgXxNMkl331rOj9T/39
 7KHHLekRV5EwGdw==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When bo waits were moved into drivers, nouveau took the big hammer
approach and waited on every move.

Null moves and moves from system placement need no wait: they don't
access the buffer contents, and can't race an async VM_BIND map job,
which validates the buffer out of system placement first.

This keeps waits in the software copy paths, and also other moves
still need them for bookkeeping reservations due to async VM_BIND.

Link: https://gitlab.freedesktop.org/drm/nouveau/-/work_items/524
Reported-by: Thomas H.P. Andersen <phomes@gmail.com>
Tested-by: Thomas H.P. Andersen <phomes@gmail.com>
Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nouveau_bo.c | 42 +++++++++++++++++++-----------------
 1 file changed, 22 insertions(+), 20 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index d7ff4085d426..db104659befd 100644
--- a/drivers/gpu/drm/nouveau/nouveau_bo.c
+++ b/drivers/gpu/drm/nouveau/nouveau_bo.c
@@ -1172,6 +1172,7 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 	struct drm_gem_object *obj = &bo->base;
 	struct ttm_resource *old_reg = bo->resource;
 	struct nouveau_drm_tile *new_tile = NULL;
+	bool null_move;
 	int ret = 0;
 
 	/* Request the bounce before changing mappings or claiming a tile. */
@@ -1184,6 +1185,17 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 		return -EMULTIHOP;
 	}
 
+	/* These moves neither copy data nor replace a GPU-accessible source.
+	 * VM_BIND map jobs validate their BOs out of SYSTEM before queuing.
+	 */
+	null_move = !old_reg || (old_reg->mem_type == TTM_PL_SYSTEM &&
+				 (!bo->ttm || new_reg->mem_type == TTM_PL_TT));
+	if (!null_move) {
+		ret = ttm_bo_wait_ctx(bo, ctx);
+		if (ret)
+			return ret;
+	}
+
 	if (new_reg->mem_type == TTM_PL_TT) {
 		ret = nouveau_ttm_tt_bind(bo->bdev, bo->ttm, new_reg);
 		if (ret)
@@ -1192,9 +1204,6 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 
 	drm_gpuvm_bo_gem_evict(obj, evict);
 	nouveau_bo_move_ntfy(bo, new_reg);
-	ret = ttm_bo_wait_ctx(bo, ctx);
-	if (ret)
-		goto out_ntfy;
 
 	if (drm->client.device.info.family < NV_DEVICE_INFO_V0_TESLA) {
 		ret = nouveau_bo_vm_bind(bo, new_reg, &new_tile);
@@ -1202,15 +1211,7 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 			goto out_ntfy;
 	}
 
-	/* Fake bo copy. */
-	if (!old_reg || (old_reg->mem_type == TTM_PL_SYSTEM &&
-			 !bo->ttm)) {
-		ttm_bo_move_null(bo, new_reg);
-		goto out;
-	}
-
-	if (old_reg->mem_type == TTM_PL_SYSTEM &&
-	    new_reg->mem_type == TTM_PL_TT) {
+	if (null_move) {
 		ttm_bo_move_null(bo, new_reg);
 		goto out;
 	}
@@ -1224,16 +1225,17 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 	}
 
 	/* Hardware assisted copy. */
-	if (drm->ttm.move)
-		ret = nouveau_bo_move_m2mf(bo, evict, ctx,
-					   new_reg);
-	else
-		ret = -ENODEV;
+	if (drm->ttm.move) {
+		ret = nouveau_bo_move_m2mf(bo, evict, ctx, new_reg);
+		if (!ret)
+			goto out;
 
-	if (ret) {
-		/* Fallback to software copy. */
-		ret = ttm_bo_move_memcpy(bo, ctx, new_reg);
+		/* The failed move may have added a fence. */
+		ret = ttm_bo_wait_ctx(bo, ctx);
+		if (ret)
+			goto out;
 	}
+	ret = ttm_bo_move_memcpy(bo, ctx, new_reg);
 
 out:
 	if (drm->client.device.info.family < NV_DEVICE_INFO_V0_TESLA) {

-- 
2.56.1

