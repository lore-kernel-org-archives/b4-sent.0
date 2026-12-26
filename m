From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:43 +0000
Subject: [PATCH 5/5] iommu/exynos: Release owner state and clear
 data->master on remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-iommu-exynos-owner-lifetime-v1-5-d55d25fefc95@gmail.com>
References: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
In-Reply-To: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
To: robin.murphy@arm.com, joro@8bytes.org, will@kernel.org, 
 m.szyprowski@samsung.com
Cc: iommu@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285718; l=2903;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=7T5BWTKy3XbcOT793IHJsFPnHK31FONkHJVho1fsM3E=;
 b=zxXRzeOt+Vm6lcbOePr2AxpB5vxfOrPeAU12biV6zPO/0TO2uf59r2XRK5hS+AWIw8AQntt7R
 sX3Xku8LkEsDXWjIR5pV3//5bmLNXJFvjNxwJ8AX04KU1jAJSVuCSbI
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

exynos_iommu_release_device() previously called device_link_del()
directly on data->link (which can be NULL if device_link_add() failed,
or already freed by device_links_purge() before
BUS_NOTIFY_REMOVED_DEVICE fires), leaked struct exynos_iommu_owner, and
left data->master and data->owner_node dangling after dev_iommu_free().

With rpm_lock now owned by struct sysmmu_drvdata, fault handling
guarded against NULL data->master, and data->master updates serialized
by data->lock:

- Defensively detach any unexpectedly still-attached domain (under
  normal core ordering iommu_deinit_device() already attaches
  release_domain before calling ops->release_device()).
- Replace device_link_del(data->link) with a NULL-checked
  device_link_remove(dev, data->sysmmu) and clear data->link.
- Clear data->master and unlink data->owner_node atomically under
  data->lock when data->master == dev (preventing a race with
  exynos_iommu_of_xlate() for another device).
- Clear dev->iommu->priv directly (avoiding dev_iommu_priv_set()'s
  lockdep_assert_held(&iommu_probe_device_lock), which is not held by
  __iommu_group_remove_device()) and kfree(owner).

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/iommu/exynos-iommu.c | 38 +++++++++++++++++++++++++++++++++++---
 1 file changed, 35 insertions(+), 3 deletions(-)

diff --git a/drivers/iommu/exynos-iommu.c b/drivers/iommu/exynos-iommu.c
index ad2a959..5ee3e10 100644
--- a/drivers/iommu/exynos-iommu.c
+++ b/drivers/iommu/exynos-iommu.c
@@ -1481,10 +1481,42 @@ static struct iommu_device *exynos_iommu_probe_device(struct device *dev)
 static void exynos_iommu_release_device(struct device *dev)
 {
 	struct exynos_iommu_owner *owner = dev_iommu_priv_get(dev);
-	struct sysmmu_drvdata *data;
+	struct sysmmu_drvdata *data, *next;
+	unsigned long flags;
 
-	list_for_each_entry(data, &owner->controllers, owner_node)
-		device_link_del(data->link);
+	if (!owner)
+		return;
+
+	list_for_each_entry_safe(data, next, &owner->controllers, owner_node) {
+		struct exynos_iommu_domain *dom;
+
+		spin_lock_irqsave(&data->lock, flags);
+		dom = data->domain;
+		spin_unlock_irqrestore(&data->lock, flags);
+		if (WARN_ON_ONCE(dom))
+			__sysmmu_detach_controller(data, dom);
+
+		if (data->link) {
+			device_link_remove(dev, data->sysmmu);
+			data->link = NULL;
+		}
+
+		spin_lock_irqsave(&data->lock, flags);
+		if (data->master == dev) {
+			data->master = NULL;
+			list_del_init(&data->owner_node);
+		} else {
+			WARN_ON_ONCE(1);
+		}
+		spin_unlock_irqrestore(&data->lock, flags);
+	}
+
+	/*
+	 * Do not call dev_iommu_priv_set() here: iommu_release_device()
+	 * invokes us under group->mutex without iommu_probe_device_lock.
+	 */
+	dev->iommu->priv = NULL;
+	kfree(owner);
 }
 
 static int exynos_iommu_of_xlate(struct device *dev,

-- 
2.98.0

