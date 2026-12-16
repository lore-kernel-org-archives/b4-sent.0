From: Dave Airlie <airlied@redhat.com>
Date: Thu, 17 Dec 2026 08:48:33 +1000
Subject: [PATCH v4 2/2] drm/nouveau: don't wait for buffer idle on every
 move
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-nouveau-bo-wait-v4-2-7674d52330ab@redhat.com>
References: <20261217-nouveau-bo-wait-v4-0-7674d52330ab@redhat.com>
In-Reply-To: <20261217-nouveau-bo-wait-v4-0-7674d52330ab@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 "Thomas H.P. Andersen" <phomes@gmail.com>, Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2498; i=airlied@redhat.com;
 h=from:subject:message-id; bh=gkAK1NRdDMqqm1blD6bAmntb+qaVphxYdPZnokG2NEU=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrIxVK0R8ImaVEpDhvTsT1L4CafB5XE/goOAExS
 Am7lmuHQEyJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayMVSgAKCRAMdPNZecSG
 vqCcD/9PqxWJrPM5SLSHGIKzuCGT8UWQhQTOqsZFfPhrD6TyYovBBFTG+nR3VRQIpPzkZ14izaF
 Cavu002t4YV99P/kmDDwY4bSE/iATnaCSs4fwFmX98MqImY4hJOzbTmFSnQSRjXAabwiSfpMbGA
 OJ21lx8+oDMpKXRPKl7CqlRLpCupbcqHIWol896EJ+cxmOtepOjuRIkA2mkD5Gedbgmvan2Fd2Q
 PVsYtu+Mjy/IvkGfKrrvHNo8RH4Th4GiEs55jocsn6hSPve3MNOfzQIgu6KZl9tdT9OTGpFD1yJ
 rBlkz9+uAFk+nXmfr0tSlv+oEas9B9RbqnlhTZ42gAG9Szb3JwV5T/bnt3DxlcWLpafWBtOO5Cw
 u0mWkrpia8iUfTdeibaT44I9txrHH3LLyRRwYJ7UYucu2VYSIhXYdKrUH6sBl3EFoZWc7ymCJb0
 1XwOCWHtlTZwqKOGyiMe1pfjl1CCFwBSP2iowAqrHYN3mkh5gXqyS/jzSVr/ZfWhhovILjQNbBs
 3DT25kZhfHNk7xdlqXAZW4ocufeQ/RvjyKLRBywX/xNuFeThBF7SH213acQprlHKVQ4V+NJcOGB
 i5bwqGlKLgdwpHzL4WR8iGJTk/csHL/GJWghmnBmHoBDPs0MjkiK0DxHwDMc0xGd2LfxTojCwnV
 cBL98/FGEAKwEEg==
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
 drivers/gpu/drm/nouveau/nouveau_bo.c | 21 +++++++++++++++++----
 1 file changed, 17 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index 401e6b2ed376..196554298e75 100644
--- a/drivers/gpu/drm/nouveau/nouveau_bo.c
+++ b/drivers/gpu/drm/nouveau/nouveau_bo.c
@@ -1170,6 +1170,17 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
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
 	/* Request the bounce before changing mappings or claiming a tile. */
 	if (drm->ttm.move && old_reg &&
 	    ((old_reg->mem_type == TTM_PL_SYSTEM && bo->ttm &&
@@ -1188,9 +1199,6 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 
 	drm_gpuvm_bo_gem_evict(obj, evict);
 	nouveau_bo_move_ntfy(bo, new_reg);
-	ret = ttm_bo_wait_ctx(bo, ctx);
-	if (ret)
-		goto out_ntfy;
 
 	if (drm->client.device.info.family < NV_DEVICE_INFO_V0_TESLA) {
 		ret = nouveau_bo_vm_bind(bo, new_reg, &new_tile);
@@ -1227,7 +1235,12 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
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

