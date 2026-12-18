From: lixianming <lixianming.19951001@bytedance.com>
Date: Fri, 18 Dec 2026 17:01:45 +0800
Subject: [PATCH v2] vduse: Roll back partial bounce mappings on allocation
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261218-vduse-bounce-rollback-v2-1-a8b6fba38669@bytedance.com>
X-B4-Tracking: v=1; b=H4sIAHn2JGsC/4WOQQ6DIBBFr9Kw7jSAUWNXvUfjAnAstBYaQKIx3
 r1gD9Dln3n/5W8koDcYyPW0EY/JBONsDvx8IkoL+0AwQ86EU94wTltIwxwQpJutQvBumqRQL6g
 FDmKsZDuyjuTux+NolsN77385zPKJKhZZIaQoGi+s0uWUtAsRJmPnBSwuEcq/cNqE6Px6DEys+
 P5tSQwYDGNTSeyopLW4yTXmeRm6KPcm/b7vXy7nBn34AAAA
X-Change-ID: 20261207-vduse-bounce-rollback-5aedaf3b7f19
To: mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com
Cc: xuanzhuo@linux.alibaba.com, xieyongji@bytedance.com, 
 virtualization@lists.linux.dev, linux-kernel@vger.kernel.org, 
 zhangtianci.1997@bytedance.com, 
 lixianming <lixianming.19951001@bytedance.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797584573; l=3362;
 i=lixianming.19951001@bytedance.com; s=vduse-b4; h=from:subject:message-id;
 bh=UO0/nY3aUvXhmPwwvQyvgKuXKGYERYzAD88ZPvni90A=;
 b=C5fuCdALkXHaM6XnGT26fas9664LPTlVP55Zh5itWg4qdH4OWFqo4mwT9PXJ8DRHUJgvZhMTX
 3BptTCaRs9lCOWmS/CkRdeV2BLcKkaLoVKRwXgFnFRsfsOsmrj4+QDM
X-Developer-Key: i=lixianming.19951001@bytedance.com; a=ed25519;
 pk=ne6n3n46ZykOkCn0cwAjdILh+xAH3iUfqS3LxrHcs7k=
X-Endpoint-Received: by B4 Relay for lixianming.19951001@bytedance.com/vduse-b4 with auth_id=1777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vduse_domain_map_bounce_page() registers each bounce slot as it goes.
If a later bounce page allocation fails, the caller frees the IOVA
while the previously registered slots retain their orig_phys values.
If these entries are still present at domain release, cleanup warns
and skips their reclamation.

Unmap the registered prefix before returning -ENOMEM. Compute its
length from the starting IOVA and the slot where allocation failed.
Leave the bounce pages cached and let the caller free the IOVA.

Codex assisted with comparing the upstream error path and drafting the
rollback and commit message.

Fixes: 8c773d53fb7b ("vduse: Implement an MMU-based software IOTLB")
Acked-by: Eugenio Pérez <eperezma@redhat.com>
Signed-off-by: lixianming <lixianming.19951001@bytedance.com>
---
Changes in v2:
- Move vduse_domain_unmap_bounce_page() before its caller to avoid
  a forward declaration.
- Add the Acked-by from Eugenio Pérez.
- Link to v1: https://patch.msgid.link/20261207-vduse-bounce-rollback-v1-1-df63be90b05a@bytedance.com
---
 drivers/vdpa/vdpa_user/iova_domain.c | 32 +++++++++++++++++++-------------
 1 file changed, 19 insertions(+), 13 deletions(-)

diff --git a/drivers/vdpa/vdpa_user/iova_domain.c b/drivers/vdpa/vdpa_user/iova_domain.c
index 8acd0672f..3b04d6e82 100644
--- a/drivers/vdpa/vdpa_user/iova_domain.c
+++ b/drivers/vdpa/vdpa_user/iova_domain.c
@@ -110,11 +110,25 @@ void vduse_domain_clear_map(struct vduse_iova_domain *domain,
 	spin_unlock(&domain->iotlb_lock);
 }
 
+static void vduse_domain_unmap_bounce_page(struct vduse_iova_domain *domain,
+					   u64 iova, u64 size)
+{
+	struct vduse_bounce_map *map;
+	u64 last = iova + size - 1;
+
+	while (iova <= last) {
+		map = &domain->bounce_maps[iova >> BOUNCE_MAP_SHIFT];
+		map->orig_phys = INVALID_PHYS_ADDR;
+		iova += BOUNCE_MAP_SIZE;
+	}
+}
+
 static int vduse_domain_map_bounce_page(struct vduse_iova_domain *domain,
 					 u64 iova, u64 size, u64 paddr)
 {
 	struct vduse_bounce_map *map, *head_map;
 	struct page *tmp_page;
+	u64 start = iova;
 	u64 last = iova + size - 1;
 
 	while (iova <= last) {
@@ -136,7 +150,7 @@ static int vduse_domain_map_bounce_page(struct vduse_iova_domain *domain,
 			if (!head_map->bounce_page) {
 				tmp_page = alloc_page(GFP_ATOMIC | __GFP_ZERO);
 				if (!tmp_page)
-					return -ENOMEM;
+					goto err_unmap;
 				if (cmpxchg(&head_map->bounce_page, NULL, tmp_page))
 					__free_page(tmp_page);
 			}
@@ -147,19 +161,11 @@ static int vduse_domain_map_bounce_page(struct vduse_iova_domain *domain,
 		iova += BOUNCE_MAP_SIZE;
 	}
 	return 0;
-}
-
-static void vduse_domain_unmap_bounce_page(struct vduse_iova_domain *domain,
-					   u64 iova, u64 size)
-{
-	struct vduse_bounce_map *map;
-	u64 last = iova + size - 1;
 
-	while (iova <= last) {
-		map = &domain->bounce_maps[iova >> BOUNCE_MAP_SHIFT];
-		map->orig_phys = INVALID_PHYS_ADDR;
-		iova += BOUNCE_MAP_SIZE;
-	}
+err_unmap:
+	if (iova != start)
+		vduse_domain_unmap_bounce_page(domain, start, iova - start);
+	return -ENOMEM;
 }
 
 static unsigned int offset_in_bounce_page(dma_addr_t addr)

---
base-commit: d849109353abbc32a3a10bbe65678b8f878fc099
change-id: 20261207-vduse-bounce-rollback-5aedaf3b7f19

Best regards,
--  
lixianming <lixianming.19951001@bytedance.com>

