From: Matt Cabrices <mattcabrices@gmail.com>
Date: Sat, 26 Dec 2026 23:01:32 -0500
Subject: [PATCH] iommu/mediatek: Hold a reference to the cached groups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-iommu-mediatek-group-ref-v1-1-d00195c7bf8f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrDugIyTgVaSL1IzpVJJIYkQQ7
 960Lr8H7z8hcxLOMDQnJN4lSwwV3aOB6W2CYxRbDdSS6ogUSvS+oGcrZuMFXYplxcQz9qSs0rr
 XxhDU+1pHOf7p8Xk7l9eHp+3Xg+v6AmfNkN98AAAA
X-Change-ID: 20261226-iommu-mediatek-group-ref-326d67737aa2
To: Yong Wu <yong.wu@mediatek.com>, Joerg Roedel <joro@8bytes.org>, 
 Will Deacon <will@kernel.org>, Robin Murphy <robin.murphy@arm.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: iommu@lists.linux.dev, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Matt Cabrices <mattcabrices@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798344092; l=2353;
 i=mattcabrices@gmail.com; s=20261227; h=from:subject:message-id;
 bh=tfrwnxfMLgs7OrH8jSFGvfbTPdwxDysEOXtK1dpvzSU=;
 b=v6lNh0HDk07xer3NVy4wrXUum1kYItHGNsnXuWtms1gDOZrFkLgL7gmZoyZI9EUybhwMCiAqo
 Xg8MInytNtGAJQezfc1XGpiJdXZCAa6ZAVn53mSH5EKUCqPXGxJAgNv
X-Developer-Key: i=mattcabrices@gmail.com; a=ed25519;
 pk=O3EYwFJ6RGuQV3rCuhEBLpdFyMKFDsZy/HLXUaj1LU8=
X-Endpoint-Received: by B4 Relay for mattcabrices@gmail.com/20261227 with auth_id=2005
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver remembers the group of each IOVA region in m4u_group[], but
the only references to it are those of the devices. Once the last device
of a group is removed, the group is freed, and the next device of that
region gets the stale pointer:

  BUG: KASAN: slab-use-after-free in iommu_group_ref_get+0x30/0x48
   iommu_group_ref_get
   mtk_iommu_device_group
   __iommu_probe_device
   iommu_bus_notifier

This needs a master that comes and goes, such as a platform device which
a driver creates for one of its ports, and unregisters when it is unbound
or its probe is deferred.

Take a reference for m4u_group[], and drop it when the IOMMU is removed.

Found by unloading and loading a video decoder driver, still out of tree,
that registers such devices, under QEMU with KASAN. With this change the
report is gone, and the driver can be reloaded on an MT6835 tablet.

Found and written with Claude (Anthropic), which also wrote this
changelog.

Fixes: 0df4fabe208d ("iommu/mediatek: Add mt8173 IOMMU driver")
Cc: stable@vger.kernel.org
Signed-off-by: Matt Cabrices <mattcabrices@gmail.com>
---
 drivers/iommu/mtk_iommu.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/iommu/mtk_iommu.c b/drivers/iommu/mtk_iommu.c
index 0e03959..3eb3598 100644
--- a/drivers/iommu/mtk_iommu.c
+++ b/drivers/iommu/mtk_iommu.c
@@ -990,8 +990,9 @@ static struct iommu_group *mtk_iommu_device_group(struct device *dev)
 	group = data->m4u_group[groupid];
 	if (!group) {
 		group = iommu_group_alloc();
+		/* m4u_group keeps a reference of its own: the devices may go and come back */
 		if (!IS_ERR(group))
-			data->m4u_group[groupid] = group;
+			data->m4u_group[groupid] = iommu_group_ref_get(group);
 	} else {
 		iommu_group_ref_get(group);
 	}
@@ -1470,6 +1471,9 @@ static void mtk_iommu_remove(struct platform_device *pdev)
 	iommu_device_sysfs_remove(&data->iommu);
 	iommu_device_unregister(&data->iommu);
 
+	for (i = 0; i < MTK_IOMMU_GROUP_MAX; i++)
+		iommu_group_put(data->m4u_group[i]);
+
 	list_del(&data->list);
 
 	if (MTK_IOMMU_IS_TYPE(data->plat_data, MTK_IOMMU_TYPE_MM)) {

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261226-iommu-mediatek-group-ref-326d67737aa2

Best regards,
--  
Matt Cabrices <mattcabrices@gmail.com>

