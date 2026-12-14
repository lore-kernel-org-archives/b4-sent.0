From: Dave Airlie <airlied@redhat.com>
Date: Mon, 14 Dec 2026 13:34:28 +1000
Subject: [PATCH v3 2/2] drm/nouveau: don't wait for buffer idle on every
 move
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-nouveau-bo-wait-v3-2-39e8b98f0272@redhat.com>
References: <20261214-nouveau-bo-wait-v3-0-39e8b98f0272@redhat.com>
In-Reply-To: <20261214-nouveau-bo-wait-v3-0-39e8b98f0272@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2272; i=airlied@redhat.com;
 h=from:subject:message-id; bh=n44+svs7lMpFJJWzLtCo8smvgYMjz8QVGs0RW+dl7lE=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrH2PLJPz3nWKc2A8saGx/G0lHp2sB7wi2WDqnT
 8MXbOQ7lGGJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCax9jywAKCRAMdPNZecSG
 vmc4D/4iFcN4VXsSVOXxVzcv3chq5s1BUMfNZw6bL4ovGUtrjbqh2QIkF7mRZegPhk/+pk54+i4
 SBwxakK/Dj9B4Gvx5M3ZORne9Tup7GTc2cE+4k9nU7IyPfRJhtq+q0+UrhTPvOKsbuGezPpCfxq
 /rUh7SOATU4Fa20QytJKpN69apaOGrBqLSaIjI8brmtYxbUPQ9wjuCGGt41TBUax0J2hLgxa54O
 Z17aXkWttiTeHdVjkAMQIxNFdVQgIpB/4ZoZFnUJbM0u6bso5qoMHlDpB/sPPXONQHVixCzbMdA
 AhKaXpRlrgT5+/EfSbbaz9gbqYAwIrVZur5VJcfEKHLTJg3u3yy/l+ACVcH5/cRy95dIhiC6U2O
 Y2igTSyNHXNfA8DJqAt9VQ5LQOg+zvX/SN+NwAZGFJ1TJRCjM+xrCWbv9fi8ewxOtLYDmcMn6Ml
 HO29lsgflsNn+v4OwrAII4LaBArXjbDPPipXi7SVO62ooVANYFX4CAkWrjNBAWgKMOFMkIeQurg
 VpE4B/tSoq8CSZMKIMBOJblucyitKp2lGTaF6JwVRnnMFtYR/Unus16+EUVtYxLZ/s4Jbj1+t5M
 BUdWDoxNP3pRKYQEpUHgxdXF4sLltgXWlcSHXUVGNIKpmuQtkAv4OdYZYPoEra33q6lUPwOylzk
 woagSjB2u1CGNKA==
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

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nouveau_bo.c | 21 +++++++++++++++++----
 1 file changed, 17 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index e34c7ad1d629..11f197c655ed 100644
--- a/drivers/gpu/drm/nouveau/nouveau_bo.c
+++ b/drivers/gpu/drm/nouveau/nouveau_bo.c
@@ -1161,6 +1161,17 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 	struct nouveau_drm_tile *new_tile = NULL;
 	int ret = 0;
 
+	/* Null moves and moves from system placement need no idle wait:
+	 * they don't access the buffer contents (the software copy fallback
+	 * waits for that) and can't race a VM_BIND map job, which always
+	 * validates the buffer out of system placement first.
+	 */
+	if (old_reg && old_reg->mem_type != TTM_PL_SYSTEM) {
+		ret = ttm_bo_wait_ctx(bo, ctx);
+		if (ret)
+			return ret;
+	}
+
 	if (new_reg->mem_type == TTM_PL_TT) {
 		ret = nouveau_ttm_tt_bind(bo->bdev, bo->ttm, new_reg);
 		if (ret)
@@ -1169,9 +1180,6 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 
 	drm_gpuvm_bo_gem_evict(obj, evict);
 	nouveau_bo_move_ntfy(bo, new_reg);
-	ret = ttm_bo_wait_ctx(bo, ctx);
-	if (ret)
-		goto out_ntfy;
 
 	if (drm->client.device.info.family < NV_DEVICE_INFO_V0_TESLA) {
 		ret = nouveau_bo_vm_bind(bo, new_reg, &new_tile);
@@ -1218,7 +1226,12 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 		ret = -ENODEV;
 
 	if (ret) {
-		/* Fallback to software copy. */
+		/* Fallback to software copy, which requires the bo idle;
+		 * the wait above is skipped for moves from system memory.
+		 */
+		ret = ttm_bo_wait_ctx(bo, ctx);
+		if (ret)
+			goto out;
 		ret = ttm_bo_move_memcpy(bo, ctx, new_reg);
 	}
 

-- 
2.56.1

