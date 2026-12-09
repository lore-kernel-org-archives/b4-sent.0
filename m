From: Dave Airlie <airlied@redhat.com>
Date: Wed, 09 Dec 2026 13:53:14 +1000
Subject: [PATCH] drm/nouveau: don't wait for buffer idle on every move
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-nouveau-bo-wait-v1-1-f4634e4071cd@redhat.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MywqAIBBA0V+JWTeQglL9SrTwMdVsNLQXhP+et
 DyLe1/IlJgyjM0LiS7OHEOFaBtwmwkrIftqkJ3UQnYDhnheZE60EW/DB1IvFqe9dVYpqNWeaOH
 nP05zKR+vAoEdYQAAAA==
X-Change-ID: 20261209-nouveau-bo-wait-e81fc6dbcb55
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1796; i=airlied@redhat.com;
 h=from:subject:message-id; bh=12kD245Tu8qbhAzl7avXJ47eiW0UIUImn5Ww5yTVNqM=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrGNCsQdvdOYl/C5m7eWTJsFmsx5JzCJd1siWXY
 sPofSDhZw6JAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxjQrAAKCRAMdPNZecSG
 vuZSD/943QAU3rRq1xVuPARarAayVBn52uPPfqfP/jblaEp9J+F4fnaUmQwcQnm9IZVpmvBoQSb
 al9OhfpREhhC3HsXm1XryOUg4fn7lkAJhjEfmhV7TFHbNh7Frju8oPly7o/ImIwnp4ExmowcR8+
 bCAoIVE7z6GqA4wm4JQ5LW05ll2UrQIpcPtiVYpr2a9TaIuqY0xXGu6UBn4mXtrHxVg1IR/j6X8
 M7FFDfHekq6dFbHtWTJbbS+QRe1JAR4j0/fhwR14DaJjKlFiq0ANUAGEP/jLJDQpVvVT1Yz7iVm
 uYCchsrdLEws2qcvhVl84HRTGhHtPNIffszTClDotyzhdNX/Dn5Y8ukyIz+8Tysf14XsStp10aF
 4n4krZOGOphB+ez1xthDc02LhmVaL6Fwum8qrC44Ebp3WuUn8uptYW9xjlrO8nDwube+3xQ3A46
 Ids58H6lCyC/sbipAIuEkzZ2rz+5NH2ewWHuw5fLjM5mt1Bw3TW3yNfk3YO1yNc1Kyn3Niop84n
 yqlkEbEcLHkTT0PmZeCCPaKlRd2OAmkPjNJFFvbGeYmkibCu2uM+0CsNpckmuLThAP0rHNoeOYo
 7euaWtM0ihHXgXUxAjILkGhVdsS1slwCp4te2zRYbBxvcbfxexXAXBIZ1ej981V2A2Oz56TmBwL
 Ef+DGjFb4WZBjFA==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When I moved bo waits into drivers, it was the big hammer in nouveau.

There are cases which don't need a bo wait, like new allocations
and SYSTEM->TT moves and hw copies.

Just wait on the paths that need a wait.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nouveau_bo.c | 11 ++++++-----
 1 file changed, 6 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_bo.c b/drivers/gpu/drm/nouveau/nouveau_bo.c
index 6dcb92575eb4..56af54c15666 100644
--- a/drivers/gpu/drm/nouveau/nouveau_bo.c
+++ b/drivers/gpu/drm/nouveau/nouveau_bo.c
@@ -1162,9 +1162,6 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 
 	drm_gpuvm_bo_gem_evict(obj, evict);
 	nouveau_bo_move_ntfy(bo, new_reg);
-	ret = ttm_bo_wait_ctx(bo, ctx);
-	if (ret)
-		goto out_ntfy;
 
 	if (drm->client.device.info.family < NV_DEVICE_INFO_V0_TESLA) {
 		ret = nouveau_bo_vm_bind(bo, new_reg, &new_tile);
@@ -1187,6 +1184,9 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 
 	if (old_reg->mem_type == TTM_PL_TT &&
 	    new_reg->mem_type == TTM_PL_SYSTEM) {
+		ret = ttm_bo_wait_ctx(bo, ctx);
+		if (ret)
+			goto out;
 		nouveau_ttm_tt_unbind(bo->bdev, bo->ttm);
 		ttm_resource_free(bo, &bo->resource);
 		ttm_bo_assign_mem(bo, new_reg);
@@ -1211,8 +1211,9 @@ nouveau_bo_move(struct ttm_buffer_object *bo, bool evict,
 		ret = -ENODEV;
 
 	if (ret) {
-		/* Fallback to software copy. */
-		ret = ttm_bo_move_memcpy(bo, ctx, new_reg);
+		ret = ttm_bo_wait_ctx(bo, ctx);
+		if (!ret)
+			ret = ttm_bo_move_memcpy(bo, ctx, new_reg);
 	}
 
 out:

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261209-nouveau-bo-wait-e81fc6dbcb55

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

