From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:39 +0000
Subject: [PATCH 1/5] iommu/exynos: Harden fault handler against NULL master
 and pgtable
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-iommu-exynos-owner-lifetime-v1-1-d55d25fefc95@gmail.com>
References: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
In-Reply-To: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
To: robin.murphy@arm.com, joro@8bytes.org, will@kernel.org, 
 m.szyprowski@samsung.com
Cc: iommu@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285718; l=3281;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=6Jbn71ysHQ9sEGdxdAH0FmwzXGkfQVI5oaF/YyPmMWs=;
 b=i4itvScTyXBmrY7fFRyLF0y6FQ4OwquIwizyo+7nak7CZq67Ta+S1y0zVjeb9zog4VmMKuhOd
 M/jYG0FZlkBBIZl+SrUu+mebBN2LTsTpiLxtfjPlYYe/THPXq5sVBH1
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos_sysmmu_irq() checks data->active outside data->lock and passes
data->master unconditionally to show_fault_information() (which calls
dev_name() on it) and report_iommu_fault(), while
show_fault_information() calls phys_to_virt(data->pgtable) even if
data->pgtable is zero.

Move WARN_ON(!data->active) inside data->lock, snapshot data->master
while holding data->lock, fall back to "unknown master" when printing
fault information without a master, skip the page-table dump when
data->pgtable is zero, and guard report_iommu_fault() on both
data->domain and master.

This prepares the driver for safely clearing data->master during device
release.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/iommu/exynos-iommu.c | 26 +++++++++++++++-----------
 1 file changed, 15 insertions(+), 11 deletions(-)

diff --git a/drivers/iommu/exynos-iommu.c b/drivers/iommu/exynos-iommu.c
index 7c337ba..ff5c390 100644
--- a/drivers/iommu/exynos-iommu.c
+++ b/drivers/iommu/exynos-iommu.c
@@ -556,12 +556,13 @@ static void __sysmmu_get_version(struct sysmmu_drvdata *data)
 }
 
 static void show_fault_information(struct sysmmu_drvdata *data,
+				   struct device *master,
 				   const struct sysmmu_fault *fault)
 {
 	sysmmu_pte_t *ent;
 
 	dev_err(data->sysmmu, "%s: [%s] %s FAULT occurred at %#x\n",
-		dev_name(data->master),
+		master ? dev_name(master) : "unknown master",
 		fault->type == IOMMU_FAULT_READ ? "READ" : "WRITE",
 		fault->name, fault->addr);
 	/* AxID identifies the issuing port inside the master */
@@ -571,24 +572,26 @@ static void show_fault_information(struct sysmmu_drvdata *data,
 			FIELD_GET(FAULT_INFO_AXID, fault->info),
 			FIELD_GET(FAULT_INFO_AXLEN, fault->info));
 	dev_dbg(data->sysmmu, "Page table base: %pa\n", &data->pgtable);
-	ent = section_entry(phys_to_virt(data->pgtable), fault->addr);
-	dev_dbg(data->sysmmu, "\tLv1 entry: %#x\n", *ent);
-	if (lv1ent_page(ent)) {
-		ent = page_entry(ent, fault->addr);
-		dev_dbg(data->sysmmu, "\t Lv2 entry: %#x\n", *ent);
+	if (data->pgtable) {
+		ent = section_entry(phys_to_virt(data->pgtable), fault->addr);
+		dev_dbg(data->sysmmu, "\tLv1 entry: %#x\n", *ent);
+		if (lv1ent_page(ent)) {
+			ent = page_entry(ent, fault->addr);
+			dev_dbg(data->sysmmu, "\t Lv2 entry: %#x\n", *ent);
+		}
 	}
 }
 
 static irqreturn_t exynos_sysmmu_irq(int irq, void *dev_id)
 {
 	struct sysmmu_drvdata *data = dev_id;
+	struct device *master;
 	unsigned int itype;
 	struct sysmmu_fault fault;
 	int ret = -ENOSYS;
 
-	WARN_ON(!data->active);
-
 	spin_lock(&data->lock);
+	WARN_ON(!data->active);
 	clk_enable(data->clk_master);
 
 	itype = __ffs(readl(SYSMMU_REG(data, int_status)));
@@ -597,10 +600,11 @@ static irqreturn_t exynos_sysmmu_irq(int irq, void *dev_id)
 		dev_err(data->sysmmu, "Unhandled interrupt bit %u\n", itype);
 		goto out;
 	}
-	show_fault_information(data, &fault);
+	master = data->master;
+	show_fault_information(data, master, &fault);
 
-	if (data->domain) {
-		ret = report_iommu_fault(&data->domain->domain, data->master,
+	if (data->domain && master) {
+		ret = report_iommu_fault(&data->domain->domain, master,
 					 fault.addr, fault.type);
 	}
 	if (ret)

-- 
2.98.0

