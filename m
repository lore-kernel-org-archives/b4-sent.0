From: Dave Airlie <airlied@redhat.com>
Date: Wed, 09 Dec 2026 18:38:12 +1000
Subject: [PATCH v2] drm/nouveau: don't wait for buffer idle on every move
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-nouveau-bo-wait-v2-1-ebf21c4d9026@redhat.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNOw7CMBAFrxJtzSLbOOFTcQ+Uwp8N3oIY2YkBR
 bk7Jj3ljPTmLZApMWW4NAskKpw5jhXUrgEXzHgnZF8ZlFCdVOKMY5wLmRltxJfhCekkB9d562z
 bQl09Ew383oq3vnLgPMX02Q6K/Nn/rSJR4qC7gyYtjtL5ayIfzLR38QH9uq5f6n5NPq8AAAA=
X-Change-ID: 20261209-nouveau-bo-wait-e81fc6dbcb55
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1803; i=airlied@redhat.com;
 h=from:subject:message-id; bh=ph9K4Ne7Oh+Q+ODsHJCzmgyml7WPfya/NvDEHKkDHu4=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrGRN3eM/8Pa5EehSwr/zpyXbSI90zjWNBAAMpJ
 A8/i4zp7EeJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxkTdwAKCRAMdPNZecSG
 vprbD/4u0TbVz1pc4haBwazTonuri3ipt3tgmNpYSpkFkm5sM6AAp3RMTEjjpULcsFeuYoHCKSc
 07hiAU9sN5YmkhUVDJDUGggBGuKuh7YD2asfHtEJU5rQ2nTy0iGX2wAWfUV2+DxsaDOKnHEM+x5
 wNtgwapCvxha54KofiTn9S5ikqjG/4HE5TJV7S4vjqTwXy/CXoF38WHqOCnTQxTLA24BfUqTfS+
 qaHRKyHBq/JvcHLnCN+UyOoqk19QXgXpvvCqicXQC29zwr+iso3rZhKbKeF00tZXfLn9HPYuKee
 J8TmKRdjUYoGla1SrowN8HE4g6ssTVvz4PJSOeFk/7lkBYBJnIaV3qegJFYoPij0RS/b3wW5So2
 d20OEc5ksQ61ZZcT4M/aKEov8zgrO2JYxCkxspg+QBN5Q/NiDejlzI5V2iJN8Qw5hs7VdfXXHwO
 onA3Ifo8wCKI2hulN7T0+JC/chPbM0ns5ZBCGmce8plXyQGOOU8xmGoH3JqHNloe00vqd5CRjx1
 V8QPllNBvNY+03P+u0xuSHjZpcRHSqcl7BC5o0Z22T5uutAQWLiKsvBlyY1vKSn5e+HfI9e10zs
 clH/w27RNVL7MgNKcgcCU1TMmg55g6637lI6Of1lUrUJh8Q1LqBx11hVTmZj0Vpt9YgiGya7gO8
 +EK388k/L7Pwqtg==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When bo waits were moved into drivers, nouveau took the big hammer
approach and waited on every move.

Null moves can be skipped.

Due to async VM_BIND jobs, TT/VRAM moves must wait for bookkeeping
reservations.

v2: wait on all moves from TT/VRAM rather than relying on
nouveau_fence_sync(), which skips BOOKKEEP fences (Sashiko).

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
Changes in v2:
- Handle sashiko review, and just ship sync for new bos
- Link to v1: https://lore.kernel.org/r/20261209-nouveau-bo-wait-v1-1-f4634e4071cd@redhat.com
---
 drivers/gpu/drm/nouveau/nouveau_bo.c | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index 6dcb92575eb4..6f4fc45fe398 100644
--- a/drivers/gpu/drm/nouveau/nouveau_bo.c
+++ b/drivers/gpu/drm/nouveau/nouveau_bo.c
@@ -1154,6 +1154,12 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 	struct nouveau_drm_tile *new_tile = NULL;
 	int ret = 0;
 
+	if (old_reg && old_reg->mem_type != TTM_PL_SYSTEM) {
+		ret = ttm_bo_wait_ctx(bo, ctx);
+		if (ret)
+			return ret;
+	}
+
 	if (new_reg->mem_type == TTM_PL_TT) {
 		ret = nouveau_ttm_tt_bind(bo->bdev, bo->ttm, new_reg);
 		if (ret)
@@ -1162,9 +1168,6 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 
 	drm_gpuvm_bo_gem_evict(obj, evict);
 	nouveau_bo_move_ntfy(bo, new_reg);
-	ret = ttm_bo_wait_ctx(bo, ctx);
-	if (ret)
-		goto out_ntfy;
 
 	if (drm->client.device.info.family < NV_DEVICE_INFO_V0_TESLA) {
 		ret = nouveau_bo_vm_bind(bo, new_reg, &new_tile);

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261209-nouveau-bo-wait-e81fc6dbcb55

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

