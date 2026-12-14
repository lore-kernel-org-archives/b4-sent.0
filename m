From: Dave Airlie <airlied@redhat.com>
Date: Mon, 14 Dec 2026 13:34:27 +1000
Subject: [PATCH v3 1/2] drm/nouveau: fix fence handling in the pre-Tesla
 tiling code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-nouveau-bo-wait-v3-1-39e8b98f0272@redhat.com>
References: <20261214-nouveau-bo-wait-v3-0-39e8b98f0272@redhat.com>
In-Reply-To: <20261214-nouveau-bo-wait-v3-0-39e8b98f0272@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2981; i=airlied@redhat.com;
 h=from:subject:message-id; bh=VSwGnKz7UV5glhM6LYGmCJG33DCd+NYEVbQw9A3HFj8=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrH2PKP273TWO2aDfSJskdmIsZ8G/ljVtRK2F5B
 YBuAn5e9euJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCax9jygAKCRAMdPNZecSG
 vntTD/sGBxL9t+FXSF3hJXnOQyGVp04tzgzzdUTmyZR9+AG0Q6AndTNpDSYEuSGKg8KAxTzj2oi
 s8raA4sGJCaF63SS8L66jbpvP0j3iKIG53l4tKearh7SpQ3ZADb/TnXft5hun3EXPbqofaY2yro
 OMzrkdxR2K+sFFWTxt1QC5U/FVrlNtoL1WnciuLsIcibykY1YSbOx5LQSY/rHDTyJjm+zUNp0Q+
 dQBQjSO1XqM+oD4IKvBIMeVGvXyEfAh+q+ZR2JMW4OW7LSaaRI5ME0B8L9bDq3XZjlD20JNwlMg
 ElzjSEbmDPEIcI8GV7lTLDohCQcol3e8TA76aXN6AD8ZghyQ740wI/FEYm2I2Hi3hfCgSBN4QyU
 t5Dd1VfNe2nBTQD3PV/0uepknaxwITPz6l+V30z7RIFcWsphZAGsgX5IgEDjagoZHWzuqXZHkhK
 ZK/eiOMiKJatYenDCSInmXnIgyarxRvVkmTwwmvEdsaxx4C4Oxix7ImKgZsh3bHKc7NgJBpCI82
 mlRZ6u23qmV8sx8l0kKSszDQP5E9zqeE5xbiYn1z8m9nTJdHjaIhot5oLu2rCMK7mMresVc1KFo
 paa1vPcmSsGzy8QIzuH3rObwiU/MwJC+OJBIqcg1Vx5FFg8PJ6LkFNXM7sbpEnPYbcwW9Ii26EJ
 CgjJbgTOB1OtkZQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The nv10-40 code that tracks fences uses struct nouveau_fence,
but
a) nothing stops non-nouveau fences from getting into the code
b) there is a reference leak in the fence code

Fix both by converting the legacy fence tracking code to use
dma_fences.

Fixes: 756cc94d15fa ("drm/nouveau: stop using dma_resv_excl_fence")
Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nouveau_bo.c  | 25 ++++++++++++++++---------
 drivers/gpu/drm/nouveau/nouveau_drv.h |  2 +-
 2 files changed, 17 insertions(+), 10 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index 6dcb92575eb4..e34c7ad1d629 100644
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
@@ -95,13 +96,18 @@ nv10_bo_put_tile_region(struct drm_device *dev, struct nouveau_drm_tile *tile,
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
+	spin_lock(&drm->tile.lock);
+	old = tile->fence;
+	tile->fence = dma_fence_get(fence);
+	tile->used = false;
+	spin_unlock(&drm->tile.lock);
+
+	dma_fence_put(old);
 }
 
 static struct nouveau_drm_tile *
@@ -1128,7 +1134,7 @@ nouveau_bo_vm_cleanup(struct ttm_buffer_object *bo,
 {
 	struct nouveau_drm *drm = nouveau_bdev(bo->bdev);
 	struct drm_device *dev = drm->dev;
-	struct dma_fence *fence;
+	struct dma_fence *fence = NULL;
 	int ret;
 
 	ret = dma_resv_get_singleton(bo->base.resv, DMA_RESV_USAGE_WRITE,
@@ -1139,6 +1145,7 @@ nouveau_bo_vm_cleanup(struct ttm_buffer_object *bo,
 
 	nv10_bo_put_tile_region(dev, *old_tile, fence);
 	*old_tile = new_tile;
+	dma_fence_put(fence);
 }
 
 static int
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

