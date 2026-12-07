From: lixianming <lixianming.19951001@bytedance.com>
Date: Mon, 07 Dec 2026 19:51:39 +0800
Subject: [PATCH] vduse: Roll back partial bounce mappings on allocation
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-vduse-bounce-rollback-v1-1-df63be90b05a@bytedance.com>
X-B4-Tracking: v=1; b=H4sIAMqdFmsC/yWMWw7CIBBFt9LMt5OUNtroVowfPAZBCRheIWm6d
 0E/z32cHRJFSwlu0w6Rqk02+A7sNIE03D8JreoMy7xc2DJvWFVJhCIULwljcE5w+cYzJ8X1Kjb
 NrtC/n0jatp/3/vhzKuJFMg/ZWAg+NJF7aUZUTUgZnfWloaeWcfRwHF8andzsoQAAAA==
X-Change-ID: 20261207-vduse-bounce-rollback-5aedaf3b7f19
To: mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com
Cc: xuanzhuo@linux.alibaba.com, xieyongji@bytedance.com, 
 virtualization@lists.linux.dev, linux-kernel@vger.kernel.org, 
 zhangtianci.1997@bytedance.com, 
 lixianming <lixianming.19951001@bytedance.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796644306; l=2592;
 i=lixianming.19951001@bytedance.com; s=vduse-b4; h=from:subject:message-id;
 bh=FEwNh1OTDGZsG/g8AnaUe7cfqzTVkJqe+Lk5J7/TT2k=;
 b=SuFh/d4fMFD00yyZMjflqG734EsxubFyv7XMs9N8RpqR9HyhmkIfjF6+/j6i5KAovy5SQsPVT
 9NMNuvL1wqGDA/iASniv52ld3DF2rSHG9IJsO8O+0Qh+r9/zZ7uCqmj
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
Signed-off-by: lixianming <lixianming.19951001@bytedance.com>
---
Validation covered clean application to d849109353ab and a W=1 build
of drivers/vdpa/vdpa_user/iova_domain.o.
---
 drivers/vdpa/vdpa_user/iova_domain.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/drivers/vdpa/vdpa_user/iova_domain.c b/drivers/vdpa/vdpa_user/iova_domain.c
index 8acd0672f..cb5d56d48 100644
--- a/drivers/vdpa/vdpa_user/iova_domain.c
+++ b/drivers/vdpa/vdpa_user/iova_domain.c
@@ -110,11 +110,15 @@ void vduse_domain_clear_map(struct vduse_iova_domain *domain,
 	spin_unlock(&domain->iotlb_lock);
 }
 
+static void vduse_domain_unmap_bounce_page(struct vduse_iova_domain *domain,
+					   u64 iova, u64 size);
+
 static int vduse_domain_map_bounce_page(struct vduse_iova_domain *domain,
 					 u64 iova, u64 size, u64 paddr)
 {
 	struct vduse_bounce_map *map, *head_map;
 	struct page *tmp_page;
+	u64 start = iova;
 	u64 last = iova + size - 1;
 
 	while (iova <= last) {
@@ -136,7 +140,7 @@ static int vduse_domain_map_bounce_page(struct vduse_iova_domain *domain,
 			if (!head_map->bounce_page) {
 				tmp_page = alloc_page(GFP_ATOMIC | __GFP_ZERO);
 				if (!tmp_page)
-					return -ENOMEM;
+					goto err_unmap;
 				if (cmpxchg(&head_map->bounce_page, NULL, tmp_page))
 					__free_page(tmp_page);
 			}
@@ -147,6 +151,11 @@ static int vduse_domain_map_bounce_page(struct vduse_iova_domain *domain,
 		iova += BOUNCE_MAP_SIZE;
 	}
 	return 0;
+
+err_unmap:
+	if (iova != start)
+		vduse_domain_unmap_bounce_page(domain, start, iova - start);
+	return -ENOMEM;
 }
 
 static void vduse_domain_unmap_bounce_page(struct vduse_iova_domain *domain,

---
base-commit: d849109353abbc32a3a10bbe65678b8f878fc099
change-id: 20261207-vduse-bounce-rollback-5aedaf3b7f19

Best regards,
--  
lixianming <lixianming.19951001@bytedance.com>

