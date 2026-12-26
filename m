From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:40 +0000
Subject: [PATCH 2/5] iommu/exynos: Move rpm_lock to sysmmu_drvdata and
 track rpm_active
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-iommu-exynos-owner-lifetime-v1-2-d55d25fefc95@gmail.com>
References: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
In-Reply-To: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
To: robin.murphy@arm.com, joro@8bytes.org, will@kernel.org, 
 m.szyprowski@samsung.com
Cc: iommu@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285718; l=8926;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=RdYboNlwZ7rzW8QTqTsDU/REjGtPIt83ygEUoFLnExA=;
 b=419fW4sAQAQm4A97Bpy0a19uLvmCqKsksYZQkZho467cDZiXvVMrKDK7RC51Kb81XC+z+lACu
 WOMhcsHHuk9BieirA/2BIV/04SfCHBdSS13xuIdNqeWs9HSInSGxoXJ
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos_sysmmu_suspend() and exynos_sysmmu_resume() currently read
data->master without locking and dereference dev_iommu_priv_get(master)
to lock owner->rpm_lock. Because pm_runtime_force_suspend()/resume()
invoke those callbacks directly without setting RPM_SUSPENDING or
RPM_RESUMING, pm_runtime_barrier() cannot serialize against them,
preventing safe teardown of owner in exynos_iommu_release_device().

In addition, checking pm_runtime_active(data->sysmmu) in attach/detach
paths leaves three races:
- During RPM_SUSPENDING, identity_attach() skips __sysmmu_disable() and
  clears data->domain, so the waiting suspend callback also skips it.
- During RPM_RESUMING, attach_device() can skip __sysmmu_enable()
  after exynos_sysmmu_resume() already saw data->domain == NULL,
  leaving DMA bypassing the SYSMMU.
- After pm_runtime_force_suspend(), pm_runtime_active() still returns
  true because disable_depth is non-zero.

Move rpm_lock into struct sysmmu_drvdata, track rpm_active under
data->rpm_lock (initialized to !IS_ENABLED(CONFIG_PM)), initialize
domain_node and owner_node in exynos_sysmmu_probe(), and check
data->domain and data->active under data->lock. Introduce
__sysmmu_detach_controller() and iterate owner->controllers in
exynos_iommu_identity_attach() so detaching one master on a shared
domain no longer unlinks other masters' controllers.

Lock hierarchy (acyclic):
  iommu_probe_device_lock -> group->mutex -> data->rpm_lock ->
    domain->lock -> data->lock
  domain->pgtablelock -> domain->lock -> data->lock

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/iommu/exynos-iommu.c | 124 +++++++++++++++++++++++++------------------
 1 file changed, 71 insertions(+), 53 deletions(-)

diff --git a/drivers/iommu/exynos-iommu.c b/drivers/iommu/exynos-iommu.c
index ff5c390..a7485f7 100644
--- a/drivers/iommu/exynos-iommu.c
+++ b/drivers/iommu/exynos-iommu.c
@@ -17,6 +17,7 @@
 #include <linux/interrupt.h>
 #include <linux/kmemleak.h>
 #include <linux/list.h>
+#include <linux/mutex.h>
 #include <linux/of.h>
 #include <linux/of_platform.h>
 #include <linux/platform_device.h>
@@ -243,7 +244,6 @@ static const char * const sysmmu_v7_fault_names[] = {
 struct exynos_iommu_owner {
 	struct list_head controllers;	/* list of sysmmu_drvdata.owner_node */
 	struct iommu_domain *domain;	/* domain this device is attached */
-	struct mutex rpm_lock;		/* for runtime pm of all sysmmus */
 };
 
 /*
@@ -299,6 +299,8 @@ struct sysmmu_drvdata {
 	struct clk *aclk;		/* SYSMMU's aclk clock */
 	struct clk *pclk;		/* SYSMMU's pclk clock */
 	struct clk *clk_master;		/* master's device clock */
+	struct mutex rpm_lock;		/* serializes runtime PM & attach */
+	bool rpm_active;		/* guarded by rpm_lock */
 	spinlock_t lock;		/* lock for modifying state */
 	bool active;			/* current status */
 	struct exynos_iommu_domain *domain; /* domain we belong to */
@@ -807,6 +809,10 @@ static int exynos_sysmmu_probe(struct platform_device *pdev)
 
 	data->sysmmu = dev;
 	spin_lock_init(&data->lock);
+	mutex_init(&data->rpm_lock);
+	INIT_LIST_HEAD(&data->domain_node);
+	INIT_LIST_HEAD(&data->owner_node);
+	data->rpm_active = !IS_ENABLED(CONFIG_PM);
 
 	__sysmmu_get_version(data);
 
@@ -860,36 +866,38 @@ err_dma_set_mask:
 static int __maybe_unused exynos_sysmmu_suspend(struct device *dev)
 {
 	struct sysmmu_drvdata *data = dev_get_drvdata(dev);
-	struct device *master = data->master;
-
-	if (master) {
-		struct exynos_iommu_owner *owner = dev_iommu_priv_get(master);
+	unsigned long flags;
+	bool need_disable;
 
-		mutex_lock(&owner->rpm_lock);
-		if (data->domain) {
-			dev_dbg(data->sysmmu, "saving state\n");
-			__sysmmu_disable(data);
-		}
-		mutex_unlock(&owner->rpm_lock);
+	mutex_lock(&data->rpm_lock);
+	data->rpm_active = false;
+	spin_lock_irqsave(&data->lock, flags);
+	need_disable = data->domain && data->active;
+	spin_unlock_irqrestore(&data->lock, flags);
+	if (need_disable) {
+		dev_dbg(data->sysmmu, "saving state\n");
+		__sysmmu_disable(data);
 	}
+	mutex_unlock(&data->rpm_lock);
 	return 0;
 }
 
 static int __maybe_unused exynos_sysmmu_resume(struct device *dev)
 {
 	struct sysmmu_drvdata *data = dev_get_drvdata(dev);
-	struct device *master = data->master;
-
-	if (master) {
-		struct exynos_iommu_owner *owner = dev_iommu_priv_get(master);
+	unsigned long flags;
+	bool need_enable;
 
-		mutex_lock(&owner->rpm_lock);
-		if (data->domain) {
-			dev_dbg(data->sysmmu, "restoring state\n");
-			__sysmmu_enable(data);
-		}
-		mutex_unlock(&owner->rpm_lock);
+	mutex_lock(&data->rpm_lock);
+	data->rpm_active = true;
+	spin_lock_irqsave(&data->lock, flags);
+	need_enable = data->domain && !data->active;
+	spin_unlock_irqrestore(&data->lock, flags);
+	if (need_enable) {
+		dev_dbg(data->sysmmu, "restoring state\n");
+		__sysmmu_enable(data);
 	}
+	mutex_unlock(&data->rpm_lock);
 	return 0;
 }
 
@@ -976,6 +984,34 @@ err_pgtable:
 	return NULL;
 }
 
+static void __sysmmu_detach_controller(struct sysmmu_drvdata *data,
+				       struct exynos_iommu_domain *domain)
+{
+	unsigned long flags;
+	bool need_disable;
+
+	pm_runtime_get_noresume(data->sysmmu);
+	mutex_lock(&data->rpm_lock);
+	spin_lock_irqsave(&data->lock, flags);
+	need_disable = data->domain == domain && data->active;
+	spin_unlock_irqrestore(&data->lock, flags);
+
+	if (need_disable)
+		__sysmmu_disable(data);
+
+	spin_lock_irqsave(&domain->lock, flags);
+	spin_lock(&data->lock);
+	if (data->domain == domain) {
+		data->pgtable = 0;
+		data->domain = NULL;
+		list_del_init(&data->domain_node);
+	}
+	spin_unlock(&data->lock);
+	spin_unlock_irqrestore(&domain->lock, flags);
+	mutex_unlock(&data->rpm_lock);
+	pm_runtime_put(data->sysmmu);
+}
+
 static void exynos_iommu_domain_free(struct iommu_domain *iommu_domain)
 {
 	struct exynos_iommu_domain *domain = to_exynos_domain(iommu_domain);
@@ -1023,8 +1059,7 @@ static int exynos_iommu_identity_attach(struct iommu_domain *identity_domain,
 	struct exynos_iommu_owner *owner = dev_iommu_priv_get(dev);
 	struct exynos_iommu_domain *domain;
 	phys_addr_t pagetable;
-	struct sysmmu_drvdata *data, *next;
-	unsigned long flags;
+	struct sysmmu_drvdata *data;
 
 	if (owner->domain == identity_domain)
 		return 0;
@@ -1032,27 +1067,10 @@ static int exynos_iommu_identity_attach(struct iommu_domain *identity_domain,
 	domain = to_exynos_domain(owner->domain);
 	pagetable = virt_to_phys(domain->pgtable);
 
-	mutex_lock(&owner->rpm_lock);
-
-	list_for_each_entry(data, &owner->controllers, owner_node) {
-		pm_runtime_get_noresume(data->sysmmu);
-		if (pm_runtime_active(data->sysmmu))
-			__sysmmu_disable(data);
-		pm_runtime_put(data->sysmmu);
-	}
+	list_for_each_entry(data, &owner->controllers, owner_node)
+		__sysmmu_detach_controller(data, domain);
 
-	spin_lock_irqsave(&domain->lock, flags);
-	list_for_each_entry_safe(data, next, &domain->clients, domain_node) {
-		spin_lock(&data->lock);
-		data->pgtable = 0;
-		data->domain = NULL;
-		list_del_init(&data->domain_node);
-		spin_unlock(&data->lock);
-	}
 	owner->domain = identity_domain;
-	spin_unlock_irqrestore(&domain->lock, flags);
-
-	mutex_unlock(&owner->rpm_lock);
 
 	dev_dbg(dev, "%s: Restored IOMMU to IDENTITY from pgtable %pa\n",
 		__func__, &pagetable);
@@ -1083,27 +1101,28 @@ static int exynos_iommu_attach_device(struct iommu_domain *iommu_domain,
 	if (err)
 		return err;
 
-	mutex_lock(&owner->rpm_lock);
-
-	spin_lock_irqsave(&domain->lock, flags);
 	list_for_each_entry(data, &owner->controllers, owner_node) {
+		bool need_enable;
+
+		pm_runtime_get_noresume(data->sysmmu);
+		mutex_lock(&data->rpm_lock);
+		spin_lock_irqsave(&domain->lock, flags);
 		spin_lock(&data->lock);
 		data->pgtable = pagetable;
 		data->domain = domain;
 		list_add_tail(&data->domain_node, &domain->clients);
+		need_enable = data->rpm_active && !data->active;
 		spin_unlock(&data->lock);
-	}
-	owner->domain = iommu_domain;
-	spin_unlock_irqrestore(&domain->lock, flags);
+		spin_unlock_irqrestore(&domain->lock, flags);
 
-	list_for_each_entry(data, &owner->controllers, owner_node) {
-		pm_runtime_get_noresume(data->sysmmu);
-		if (pm_runtime_active(data->sysmmu))
+		if (need_enable)
 			__sysmmu_enable(data);
+
+		mutex_unlock(&data->rpm_lock);
 		pm_runtime_put(data->sysmmu);
 	}
 
-	mutex_unlock(&owner->rpm_lock);
+	owner->domain = iommu_domain;
 
 	dev_dbg(dev, "%s: Attached IOMMU with pgtable %pa\n", __func__,
 		&pagetable);
@@ -1489,7 +1508,6 @@ static int exynos_iommu_of_xlate(struct device *dev,
 			return -ENOMEM;
 
 		INIT_LIST_HEAD(&owner->controllers);
-		mutex_init(&owner->rpm_lock);
 		owner->domain = &exynos_identity_domain;
 		dev_iommu_priv_set(dev, owner);
 	}

-- 
2.98.0

