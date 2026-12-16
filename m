From: Dave Airlie <airlied@redhat.com>
Date: Thu, 17 Dec 2026 08:48:32 +1000
Subject: [PATCH v4 1/2] drm/nouveau: fix fence handling in the pre-Tesla
 tiling code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-nouveau-bo-wait-v4-1-7674d52330ab@redhat.com>
References: <20261217-nouveau-bo-wait-v4-0-7674d52330ab@redhat.com>
In-Reply-To: <20261217-nouveau-bo-wait-v4-0-7674d52330ab@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=4841; i=airlied@redhat.com;
 h=from:subject:message-id; bh=OT9lvirwjydn5YRb6zvgILeJT7NSQaBgftL+1m0cPLg=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrIxVKO+8hzEZ/eevyVFBtyP4AQB/KpdUCO5kgS
 hqLHheZrVyJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayMVSgAKCRAMdPNZecSG
 vvp9D/9E9Q3n8jtQvMASdxt3thwYZ6pNOBI4SWjmx5V/Hf1bw5PKqKunpzLiL0ygHeaXV2oVvoZ
 0E5nTEPiXaWHosSbaXH4Ov/qn95L+Dtn6wlD9USpWjmySaWWLiQ7MnJiaJstJhc2/IrN0WOrO86
 lTR4+6/0Os/UPTQBWOtmITUsco2T01Z2Vn3ezAFKtzoutb0RUiY1N5tUUKuAhgHZF0oxZ/HcprO
 ewOtntmG2+2ftXtwFEQSgaNTsyFgBuXFPhDrJ8ALLbrIHtp5Cdi9t6QmUOfKLdSzRWwSV9fp91L
 NJwv7xizjUpLpbxpbUR0SUJ2QOkLgu2Lb6v1nno44+g00JZCOwS0BlbRDEbAhvqpXn3lWJg9tmH
 8Zh/FjXDQMMUFi047TysqqmSjSuAVNlNwDNvjWBufKtyFJyddgZpjXTdIggtPPUnN+JwjQtH0zG
 uYOk2P9wfQ0sRcOSAxWVnvsZr5OWqbdnl6sokQ+1I9ljEY2GnXfW2/DPuKYhCwwAO+SYdX3CShd
 h8TeaNMhwbrlFpDpwC2pVboRpzNuDmkXRYGRiSIgnzBLHLS25cBRZ3RAMMAC4R7IncbZeuOh+5k
 RAsGSia4/k6deUk/m1V3t2hicFjG/C6yWPL+GcJsalmrfhbXryGES+U0NCv3J2O+jk8m7/iBNDj
 MpK4ql/U8S6h8eQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Moving the bo waits uncovered some pre-existing issues in the tile
handling code for nv10->40.

The nv10-40 code that tracks fences uses struct nouveau_fence,
a) nothing stops non-nouveau fences from getting into the code
b) there is a reference leak in the fence code
c) MULTIHOP handling can leak a fence

This fixes it by converting the legacy fence tracking code to
use dma_fence. It ports to using dma-fence so it can handle
non-nouveau fences, calls the enable signaling so the polling
works, handles the multihop sequencing better, and fixes the cleanup
path not to wait in cases where it's not needed.

Fixes: 756cc94d15fa ("drm/nouveau: stop using dma_resv_excl_fence")
Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nouveau_bo.c  | 58 ++++++++++++++++++++++-------------
 drivers/gpu/drm/nouveau/nouveau_drv.h |  2 +-
 2 files changed, 38 insertions(+), 22 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index 6dcb92575eb4..401e6b2ed376 100644
--- a/drivers/gpu/drm/nouveau/nouveau_bo.c
+++ b/drivers/gpu/drm/nouveau/nouveau_bo.c
@@ -61,7 +61,8 @@ nv10_bo_update_tile_region(struct drm_device *dev, struct nouveau_drm_tile *reg,
 	struct nvkm_fb *fb = nvxx_fb(drm);
 	struct nvkm_fb_tile *tile = &fb->tile.region[i];
 
-	nouveau_fence_unref(&reg->fence);
+	dma_fence_put(reg->fence);
+	reg->fence = NULL;
 
 	if (tile->pitch)
 		nvkm_fb_tile_fini(fb, i, tile);
@@ -81,7 +82,7 @@ nv10_bo_get_tile_region(struct drm_device *dev, int i)
 	spin_lock(&drm->tile.lock);
 
 	if (!tile->used &&
-	    (!tile->fence || nouveau_fence_done(tile->fence)))
+	    (!tile->fence || dma_fence_is_signaled(tile->fence)))
 		tile->used = true;
 	else
 		tile = NULL;
@@ -95,13 +96,22 @@ nv10_bo_put_tile_region(struct drm_device *dev, struct nouveau_drm_tile *tile,
 			struct dma_fence *fence)
 {
 	struct nouveau_drm *drm = nouveau_drm(dev);
+	struct dma_fence *old;
 
-	if (tile) {
-		spin_lock(&drm->tile.lock);
-		tile->fence = (struct nouveau_fence *)dma_fence_get(fence);
-		tile->used = false;
-		spin_unlock(&drm->tile.lock);
-	}
+	if (!tile)
+		return;
+
+	/* Tile allocation only polls the fence; arm it before publishing it. */
+	if (fence)
+		dma_fence_enable_signaling(fence);
+
+	spin_lock(&drm->tile.lock);
+	old = tile->fence;
+	tile->fence = dma_fence_get(fence);
+	tile->used = false;
+	spin_unlock(&drm->tile.lock);
+
+	dma_fence_put(old);
 }
 
 static struct nouveau_drm_tile *
@@ -1128,9 +1138,14 @@ nouveau_bo_vm_cleanup(struct ttm_buffer_object *bo,
 {
 	struct nouveau_drm *drm = nouveau_bdev(bo->bdev);
 	struct drm_device *dev = drm->dev;
-	struct dma_fence *fence;
+	struct dma_fence *fence = NULL;
 	int ret;
 
+	if (!*old_tile) {
+		*old_tile = new_tile;
+		return;
+	}
+
 	ret = dma_resv_get_singleton(bo->base.resv, DMA_RESV_USAGE_WRITE,
 				     &fence);
 	if (ret)
@@ -1139,6 +1154,7 @@ nouveau_bo_vm_cleanup(struct ttm_buffer_object *bo,
 
 	nv10_bo_put_tile_region(dev, *old_tile, fence);
 	*old_tile = new_tile;
+	dma_fence_put(fence);
 }
 
 static int
@@ -1154,6 +1170,16 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 	struct nouveau_drm_tile *new_tile = NULL;
 	int ret = 0;
 
+	/* Request the bounce before changing mappings or claiming a tile. */
+	if (drm->ttm.move && old_reg &&
+	    ((old_reg->mem_type == TTM_PL_SYSTEM && bo->ttm &&
+	      new_reg->mem_type == TTM_PL_VRAM) ||
+	     (old_reg->mem_type == TTM_PL_VRAM &&
+	      new_reg->mem_type == TTM_PL_SYSTEM))) {
+		*hop = (struct ttm_place) { .mem_type = TTM_PL_TT };
+		return -EMULTIHOP;
+	}
+
 	if (new_reg->mem_type == TTM_PL_TT) {
 		ret = nouveau_ttm_tt_bind(bo->bdev, bo->ttm, new_reg);
 		if (ret)
@@ -1194,20 +1220,10 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 	}
 
 	/* Hardware assisted copy. */
-	if (drm->ttm.move) {
-		if ((old_reg->mem_type == TTM_PL_SYSTEM &&
-		     new_reg->mem_type == TTM_PL_VRAM) ||
-		    (old_reg->mem_type == TTM_PL_VRAM &&
-		     new_reg->mem_type == TTM_PL_SYSTEM)) {
-			hop->fpfn = 0;
-			hop->lpfn = 0;
-			hop->mem_type = TTM_PL_TT;
-			hop->flags = 0;
-			return -EMULTIHOP;
-		}
+	if (drm->ttm.move)
 		ret = nouveau_bo_move_m2mf(bo, evict, ctx,
 					   new_reg);
-	} else
+	else
 		ret = -ENODEV;
 
 	if (ret) {
diff --git a/drivers/gpu/drm/nouveau/nouveau_drv.h b/drivers/gpu/drm/nouveau/nouveau_drv.h
index 5fc75dc750ed..b9b2a583231a 100644
--- a/drivers/gpu/drm/nouveau/nouveau_drv.h
+++ b/drivers/gpu/drm/nouveau/nouveau_drv.h
@@ -74,7 +74,7 @@ struct platform_device;
 #include "nouveau_uvmm.h"
 
 struct nouveau_drm_tile {
-	struct nouveau_fence *fence;
+	struct dma_fence *fence;
 	bool used;
 };
 

-- 
2.56.1

