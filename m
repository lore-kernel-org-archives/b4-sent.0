From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:41 +0000
Subject: [PATCH 3/5] iommu/exynos: Fix locking and PM handling in
 domain_free() fallback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-iommu-exynos-owner-lifetime-v1-3-d55d25fefc95@gmail.com>
References: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
In-Reply-To: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
To: robin.murphy@arm.com, joro@8bytes.org, will@kernel.org, 
 m.szyprowski@samsung.com
Cc: iommu@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285718; l=2361;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=dMGU+3IyEEcJPDsvZa6Tss8+r6A5h+OjKLQ5WlZlrRU=;
 b=EO0+5Sr1vuYlqW7XnWLypSllKyN4ro9UCqRyKpPkxpQ3sbEPUqJR9cvVZVk2UUWk5u0s1u4Ub
 2nvtKaw6SmOBkQAx50C8wvrA0sQkkZwi1GmxEQ1N2kD0ytgpSMo5g3I
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The defensive cleanup loop in exynos_iommu_domain_free() holds
domain->lock (IRQs disabled) and data->lock while calling
__sysmmu_disable(data), which immediately re-acquires data->lock
(guaranteed self-deadlock), calls sleeping clk_disable_unprepare(), and
skips data->rpm_lock and data->active checks.

Drain domain->clients one controller at a time using
__sysmmu_detach_controller(). Because EXYNOS_IOMMU is built-in with
.suppress_bind_attrs = true and no .remove callback, data remains valid
after dropping domain->lock; __sysmmu_detach_controller() re-checks
data->domain == domain under data->rpm_lock and data->lock to handle
concurrent re-attachment cleanly.

In mainline v7.4-rc7, valid IOMMU core callers detach devices via
release_domain before freeing a domain, so this path is defensive
hardening found by inspection.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/iommu/exynos-iommu.c | 22 +++++++++++-----------
 1 file changed, 11 insertions(+), 11 deletions(-)

diff --git a/drivers/iommu/exynos-iommu.c b/drivers/iommu/exynos-iommu.c
index a7485f7..43530da 100644
--- a/drivers/iommu/exynos-iommu.c
+++ b/drivers/iommu/exynos-iommu.c
@@ -1015,24 +1015,24 @@ static void __sysmmu_detach_controller(struct sysmmu_drvdata *data,
 static void exynos_iommu_domain_free(struct iommu_domain *iommu_domain)
 {
 	struct exynos_iommu_domain *domain = to_exynos_domain(iommu_domain);
-	struct sysmmu_drvdata *data, *next;
 	unsigned long flags;
 	int i;
 
 	WARN_ON(!list_empty(&domain->clients));
 
-	spin_lock_irqsave(&domain->lock, flags);
+	for (;;) {
+		struct sysmmu_drvdata *data;
 
-	list_for_each_entry_safe(data, next, &domain->clients, domain_node) {
-		spin_lock(&data->lock);
-		__sysmmu_disable(data);
-		data->pgtable = 0;
-		data->domain = NULL;
-		list_del_init(&data->domain_node);
-		spin_unlock(&data->lock);
-	}
+		spin_lock_irqsave(&domain->lock, flags);
+		data = list_first_entry_or_null(&domain->clients,
+						struct sysmmu_drvdata,
+						domain_node);
+		spin_unlock_irqrestore(&domain->lock, flags);
+		if (!data)
+			break;
 
-	spin_unlock_irqrestore(&domain->lock, flags);
+		__sysmmu_detach_controller(data, domain);
+	}
 
 	dma_unmap_single(dma_dev, virt_to_phys(domain->pgtable), LV1TABLE_SIZE,
 			 DMA_TO_DEVICE);

-- 
2.98.0

