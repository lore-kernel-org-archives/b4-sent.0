From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:42 +0000
Subject: [PATCH 4/5] iommu/exynos: Serialize data->master ownership in
 of_xlate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-iommu-exynos-owner-lifetime-v1-4-d55d25fefc95@gmail.com>
References: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
In-Reply-To: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
To: robin.murphy@arm.com, joro@8bytes.org, will@kernel.org, 
 m.szyprowski@samsung.com
Cc: iommu@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285718; l=3434;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=J2sjSIwSWh2V8toR9NbVKDvJbqw8ELVp9wPxUVGBo4E=;
 b=8NyKOk4PlIsMP3AT4TsBcJaN5zXaKQ4sC3sl7fcZwpACpHPS30UrbEAREIX+CzUm7eH8GRH1v
 /yIKV6ZD19pDVXCHDn5VH9NFkaZFuNuzdrbmq80vHhhM317+3DOJLxU
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

of_iommu_configure() calls exynos_iommu_of_xlate() under
iommu_probe_device_lock, whereas iommu_release_device() holds
group->mutex without iommu_probe_device_lock. Previously,
exynos_iommu_of_xlate() overwrote data->master without locking or
checking whether another device already owned the SYSMMU.

Check data->master under data->lock before allocating owner (returning
-EBUSY if owned by a different device) and re-check when assigning
data->master and linking data->owner_node (unwinding a newly allocated
owner on -EBUSY). Also unlink data->owner_node if it is non-empty before
adding it to owner->controllers; on a multi-SYSMMU -EPROBE_DEFER retry
after dev_iommu_free() leaks the prior owner without calling
ops->release_device(), this cleanly detaches data->owner_node from the
orphaned prior owner instead of corrupting list links.

Known core boundary (not solvable in exynos-iommu.c alone): if
of_iommu_configure_dev() succeeds for one SYSMMU and then fails for a
subsequent SYSMMU (e.g. -EPROBE_DEFER), of_iommu_configure() and
iommu_init_device() free fwspec/dev->iommu without calling
ops->release_device(), leaving the first controller's owner/data->master
state attached until a core rollback hook is added in of_iommu.c.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/iommu/exynos-iommu.c | 28 +++++++++++++++++++++++++++-
 1 file changed, 27 insertions(+), 1 deletion(-)

diff --git a/drivers/iommu/exynos-iommu.c b/drivers/iommu/exynos-iommu.c
index 43530da..ad2a959 100644
--- a/drivers/iommu/exynos-iommu.c
+++ b/drivers/iommu/exynos-iommu.c
@@ -1493,6 +1493,8 @@ static int exynos_iommu_of_xlate(struct device *dev,
 	struct platform_device *sysmmu = of_find_device_by_node(spec->np);
 	struct exynos_iommu_owner *owner = dev_iommu_priv_get(dev);
 	struct sysmmu_drvdata *data, *entry;
+	unsigned long flags;
+	bool new_owner = false;
 
 	if (!sysmmu)
 		return -ENODEV;
@@ -1502,6 +1504,15 @@ static int exynos_iommu_of_xlate(struct device *dev,
 	if (!data)
 		return -ENODEV;
 
+	spin_lock_irqsave(&data->lock, flags);
+	if (data->master && data->master != dev) {
+		dev_err(dev, "SYSMMU %s already owned by %s\n",
+			dev_name(data->sysmmu), dev_name(data->master));
+		spin_unlock_irqrestore(&data->lock, flags);
+		return -EBUSY;
+	}
+	spin_unlock_irqrestore(&data->lock, flags);
+
 	if (!owner) {
 		owner = kzalloc_obj(*owner);
 		if (!owner)
@@ -1510,14 +1521,29 @@ static int exynos_iommu_of_xlate(struct device *dev,
 		INIT_LIST_HEAD(&owner->controllers);
 		owner->domain = &exynos_identity_domain;
 		dev_iommu_priv_set(dev, owner);
+		new_owner = true;
 	}
 
 	list_for_each_entry(entry, &owner->controllers, owner_node)
 		if (entry == data)
 			return 0;
 
-	list_add_tail(&data->owner_node, &owner->controllers);
+	spin_lock_irqsave(&data->lock, flags);
+	if (data->master && data->master != dev) {
+		dev_err(dev, "SYSMMU %s already owned by %s\n",
+			dev_name(data->sysmmu), dev_name(data->master));
+		spin_unlock_irqrestore(&data->lock, flags);
+		if (new_owner) {
+			dev_iommu_priv_set(dev, NULL);
+			kfree(owner);
+		}
+		return -EBUSY;
+	}
 	data->master = dev;
+	if (!list_empty(&data->owner_node))
+		list_del_init(&data->owner_node);
+	list_add_tail(&data->owner_node, &owner->controllers);
+	spin_unlock_irqrestore(&data->lock, flags);
 
 	return 0;
 }

-- 
2.98.0

