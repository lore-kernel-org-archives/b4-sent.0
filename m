From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/5] iommu/exynos: Move rpm_lock to sysmmu_drvdata and fix
 owner lifetime
Date: Sat, 26 Dec 2026 11:48:38 +0000
Message-Id: <20261226-iommu-exynos-owner-lifetime-v1-0-d55d25fefc95@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NSw7CIBQAr9KwloRShKZXMV3weegzFhSo1jS9u
 2hdTjKZWUmGhJDJ0KwkwRMzxlChPTTEXnQ4A0VXmXDGZcu5pBinaaawvEPMNL4CJHpDDwUnoN5
 0glsO0ilGauGewOPyq5/GnfNsrmDLN/k3Ejzmui27RozOQG2dYBkaZrmxCpTyvRb1f3TS6U5pJ
 vpKHpRzwgAXZNy2D1Amru3LAAAA
X-Change-ID: 20261226-iommu-exynos-owner-lifetime-fb342c2e6d70
To: robin.murphy@arm.com, joro@8bytes.org, will@kernel.org, 
 m.szyprowski@samsung.com
Cc: iommu@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285718; l=2736;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=RixIXKL73DxFXRs5VNYfJFYjQOkYoM4G7EAcA1dqEvo=;
 b=tM4ulCduE1G5RAuSAc7Ca/PjcnshU1ybsfdxFCweqh4w5PeTH7Owo3YDYaHVPkM3fgDCBi0D0
 mcPPNyMa8cAAzY0eaHmpTT8wYqSIbVu9lfap5KHNF0QFAqYG4k3tdN0
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 5-patch series fixes struct exynos_iommu_owner and data->master
lifetime bugs in drivers/iommu/exynos-iommu.c by moving rpm_lock into
struct sysmmu_drvdata, tracking rpm_active across both runtime PM and
pm_runtime_force_suspend()/resume(), fixing locking/PM bugs in
identity_attach() and domain_free(), serializing data->master in
of_xlate(), and properly releasing owner/link/master state in
exynos_iommu_release_device().

Overview:
  1/5: Harden exynos_sysmmu_irq() and show_fault_information() against
       NULL master and zero pgtable, moving WARN_ON(!data->active)
       under data->lock.
  2/5: Move rpm_lock from owner to sysmmu_drvdata, add rpm_active,
       initialize list heads in probe, introduce
       __sysmmu_detach_controller(), and fix identity_attach()
       multi-device detach and RPM_SUSPENDING/RPM_RESUMING/force-suspend
       races.
  3/5: Fix self-deadlock and sleep-in-atomic in
       exynos_iommu_domain_free() using __sysmmu_detach_controller().
  4/5: Serialize data->master ownership checks and updates in
       exynos_iommu_of_xlate().
  5/5: Safely detach (defensive), remove device link with
       device_link_remove(), clear data->master under data->lock, unlink
       owner_node, clear dev->iommu->priv directly (avoiding lockdep
       splat), and kfree(owner) in exynos_iommu_release_device().

This series stacks cleanly on top of the previously sent probe error
cleanup patch ("iommu/exynos: clean up runtime PM and dma_dev on probe
error").

Known core boundary:
- Partial multi-SYSMMU failure inside of_iommu_configure()
  (of_iommu_configure_dev() / of_iommu_configure()) frees dev->iommu
  without calling ops->release_device() and requires a core rollback
  hook in a separate patch.

Testing:
- Compile-tested per patch (bisectable) on v7.4-rc7 (arm64 W=1
  KCFLAGS=-Werror) under both CONFIG_PM=y and CONFIG_PM=n.
- Not runtime or lockdep tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (5):
      iommu/exynos: Harden fault handler against NULL master and pgtable
      iommu/exynos: Move rpm_lock to sysmmu_drvdata and track rpm_active
      iommu/exynos: Fix locking and PM handling in domain_free() fallback
      iommu/exynos: Serialize data->master ownership in of_xlate()
      iommu/exynos: Release owner state and clear data->master on remove

 drivers/iommu/exynos-iommu.c | 238 +++++++++++++++++++++++++++++--------------
 1 file changed, 159 insertions(+), 79 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-iommu-exynos-owner-lifetime-fb342c2e6d70

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

