From: Dave Airlie <airlied@redhat.com>
Date: Thu, 17 Dec 2026 14:36:27 +1000
Subject: [PATCH v5 1/2] drm/nouveau: fix fence handling in the pre-Tesla
 tiling code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-nouveau-bo-wait-v5-1-17adcaaedddc@redhat.com>
References: <20261217-nouveau-bo-wait-v5-0-17adcaaedddc@redhat.com>
In-Reply-To: <20261217-nouveau-bo-wait-v5-0-17adcaaedddc@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=5134; i=airlied@redhat.com;
 h=from:subject:message-id; bh=xLL3ALYmtHn6w6RifbTRqImwF+W4smDMDZDC+nibUpo=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrI2bSelbsm6VrL+/Zsgup8YlLphE+8xGfbYDBM
 hBl6n7KL8SJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayNm0gAKCRAMdPNZecSG
 vmn0D/0UmP4fj7SoUbdCPCo3Y+bcC1G9Eq5vETf+51Z5yuL32zri1btGzV8mp1OSqzlO/bgifRG
 rADm7NxdSLcBhZEKEXCHE4tNHCCvahNk+ErIQSf8JecKBo9tW+uvdmdsXo0DLpgJbiVLNegnKxK
 3gUBRAZZd4v4Z7pd1EBoztnXSYA0bqgsYlLi8h2X7RoO/tN3LADEkris3znZRb4F5WepfA/Rb0A
 oixPkgRb3BypqxgczBEm4vrTq/VrTnRgchfsnX8HMGjVczTwQG5LYXyw3eXpB1zpDZgWj4OTnkV
 OYBkptJLPCiS0NMe/7py2b30c9ILFKGw7qaPKPGk2spEosDOq9fQmVTgn0aG5mf8Aw4/8Vh3feS
 lV4QabzebERTlhJM3m0WsaumFLYmvnKywOIvKHYLNNq0WM6RtnY4QYaEPe7v6/mujI2j2VSarrQ
 xX1DGiptBG3eYelqXbT1vMo8qxCQf+1xbxf2y0U0XJ0rz4D1W9vcSBK1Ak8iUjIDJYoycGOpIeQ
 ojBZGWsOZpW3l87wWcnx0x2QMFIlHyeHOhM8Cm85ceBUx90m/V8LS+2NVMKLRJvG8igyRv0VGMN
 4r+GCRH2uQNMjipUpF7KpBke3rD4ar5C3s6FB4m3ALQLKBiv/JXjjEPBcOdXZlUBmtGB6kLh6Z3
 DgKXYz73dCdo4Ig==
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
 drivers/gpu/drm/nouveau/nouveau_bo.c  | 62 +++++++++++++++++++++++------------
 drivers/gpu/drm/nouveau/nouveau_drv.h |  2 +-
 2 files changed, 42 insertions(+), 22 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index 6dcb92575eb4..d7ff4085d426 100644
--- a/drivers/gpu/drm/nouveau/nouveau_bo.c
+++ b/drivers/gpu/drm/nouveau/nouveau_bo.c
@@ -27,6 +27,7 @@
  *	    Jeremy Kolb  <jkolb@brandeis.edu>
  */
 
+#include <linux/dma-fence-array.h>
 #include <linux/dma-mapping.h>
 #include <drm/ttm/ttm_tt.h>
 
@@ -61,7 +62,8 @@ nv10_bo_update_tile_region(struct drm_device *dev, struct nouveau_drm_tile *reg,
 	struct nvkm_fb *fb = nvxx_fb(drm);
 	struct nvkm_fb_tile *tile = &fb->tile.region[i];
 
-	nouveau_fence_unref(&reg->fence);
+	dma_fence_put(reg->fence);
+	reg->fence = NULL;
 
 	if (tile->pitch)
 		nvkm_fb_tile_fini(fb, i, tile);
@@ -81,7 +83,7 @@ nv10_bo_get_tile_region(struct drm_device *dev, int i)
 	spin_lock(&drm->tile.lock);
 
 	if (!tile->used &&
-	    (!tile->fence || nouveau_fence_done(tile->fence)))
+	    (!tile->fence || dma_fence_is_signaled(tile->fence)))
 		tile->used = true;
 	else
 		tile = NULL;
@@ -95,13 +97,25 @@ nv10_bo_put_tile_region(struct drm_device *dev, struct nouveau_drm_tile *tile,
 			struct dma_fence *fence)
 {
 	struct nouveau_drm *drm = nouveau_drm(dev);
+	struct dma_fence *old, *f;
+	unsigned int i;
 
-	if (tile) {
-		spin_lock(&drm->tile.lock);
-		tile->fence = (struct nouveau_fence *)dma_fence_get(fence);
-		tile->used = false;
-		spin_unlock(&drm->tile.lock);
-	}
+	if (!tile)
+		return;
+
+	/* Foreign fences may need signaling enabled. Leave the singleton's
+	 * private array unarmed so its poll still checks legacy HW fences.
+	 */
+	dma_fence_array_for_each(f, i, fence)
+		dma_fence_enable_signaling(f);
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
@@ -1128,9 +1142,14 @@ nouveau_bo_vm_cleanup(struct ttm_buffer_object *bo,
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
@@ -1139,6 +1158,7 @@ nouveau_bo_vm_cleanup(struct ttm_buffer_object *bo,
 
 	nv10_bo_put_tile_region(dev, *old_tile, fence);
 	*old_tile = new_tile;
+	dma_fence_put(fence);
 }
 
 static int
@@ -1154,6 +1174,16 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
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
@@ -1194,20 +1224,10 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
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

