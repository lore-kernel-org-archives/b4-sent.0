From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sun, 06 Dec 2026 05:57:50 +0000
Subject: [PATCH v4 15/18] pmdomain: rockchip: Add rockchip_pmu_idle_reset()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-hantro-robust-v4-15-b99d33a5ec6d@gmail.com>
References: <20261206-hantro-robust-v4-0-b99d33a5ec6d@gmail.com>
In-Reply-To: <20261206-hantro-robust-v4-0-b99d33a5ec6d@gmail.com>
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Nicolas Frattaroli <frattaroli.nicolas@gmail.com>, 
 Andrzej Pietrasiewicz <andrzej.p@collabora.com>, 
 Ezequiel Garcia <ezequiel@vanguardiasur.com.ar>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Boris Brezillon <boris.brezillon@collabora.com>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 "Joerg Roedel (AMD)" <joro@8bytes.org>, Will Deacon <will@kernel.org>, 
 Robin Murphy <robin.murphy@arm.com>, Ulf Hansson <ulfh@kernel.org>
Cc: linux-media@vger.kernel.org, iommu@lists.linux.dev, 
 linux-rockchip@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-pm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sergei Khomenkov <shomenkow@gmail.com>, 
 Tharit Tangkijwanichakul <tharitt97@gmail.com>, 
 Sascha Hauer <s.hauer@pengutronix.de>, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796536657; l=3657;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=8nsXZAsnlVRWEVfwH9+ATyfwCUrfNDyobG4rP8xTCmc=;
 b=HEdoOLyI2KVBfhkKargkaUMmwIL8Vi6dpdyPxsDFjbu7axouv79P9IcSqBSIdjTaEN1KYXADy
 rd5O/UWKaBJBiXukzXkqRNVYm802ItQbSEQqul7zax9j0OYLt3HaR/k
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Randy Li, Caesar Wang and Jeffy Chen posted "soc: rockchip: power-domain:
export idle request" for this in 2017 and 2019; it was not merged.

A device reset during a bus transfer can hang the bus of its domain.
Let drivers reset a device with the bus stopped, as the vendor kernel
does: idle request, reset callback and idle release under the PMU mutex.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/pmdomain/rockchip/pm-domains.c | 52 ++++++++++++++++++++++++++++++++++
 include/soc/rockchip/pm_domains.h      | 12 ++++++++
 2 files changed, 64 insertions(+)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index db3879846db6..5dc1c4c6e211 100644
--- a/drivers/pmdomain/rockchip/pm-domains.c
+++ b/drivers/pmdomain/rockchip/pm-domains.c
@@ -743,6 +743,58 @@ static int rockchip_pd_power_off(struct generic_pm_domain *domain)
 	return ret;
 }
 
+/**
+ * rockchip_pmu_idle_reset() - Reset a device with the bus of its domain stopped
+ * @dev: device with a single power domain, which must be on
+ * @reset: resets the device; must not access the domain
+ * @data: argument of @reset
+ *
+ * A reset during a bus transfer can hang the bus. The caller must keep the
+ * other devices of the domain off the bus during the call. @reset runs with
+ * the PMU mutex held and must not change the state of a power domain.
+ *
+ * Return: 0, the error of @reset or of enabling the domain clocks, -EINVAL if
+ * @dev does not have exactly one Rockchip power domain, -EIO if the domain is
+ * off, or -ETIMEDOUT if the bus did not stop or restart; its state is then
+ * unknown.
+ */
+int rockchip_pmu_idle_reset(struct device *dev, int (*reset)(void *data),
+			    void *data)
+{
+	struct rockchip_pm_domain *pd;
+	struct generic_pm_domain *genpd;
+	int ret, ret2;
+
+	if (!dev->pm_domain)
+		return -EINVAL;
+
+	genpd = pd_to_genpd(dev->pm_domain);
+	if (genpd->power_on != rockchip_pd_power_on)
+		return -EINVAL;
+
+	pd = to_rockchip_pd(genpd);
+	guard(mutex)(&pd->pmu->mutex);
+
+	if (!rockchip_pmu_domain_is_on(pd))
+		return -EIO;
+
+	ret = clk_bulk_enable(pd->num_clks, pd->clks);
+	if (ret)
+		return ret;
+
+	rockchip_pmu_ungate_clk(pd, true);
+	ret = rockchip_pmu_set_idle_request(pd, true);
+	if (!ret)
+		ret = reset(data);
+	ret2 = rockchip_pmu_set_idle_request(pd, false);
+	rockchip_pmu_ungate_clk(pd, false);
+
+	clk_bulk_disable(pd->num_clks, pd->clks);
+
+	return ret2 ?: ret;
+}
+EXPORT_SYMBOL_GPL(rockchip_pmu_idle_reset);
+
 static int rockchip_pd_attach_dev(struct generic_pm_domain *genpd,
 				  struct device *dev)
 {
diff --git a/include/soc/rockchip/pm_domains.h b/include/soc/rockchip/pm_domains.h
index 7dbd941fc937..e1f488140b12 100644
--- a/include/soc/rockchip/pm_domains.h
+++ b/include/soc/rockchip/pm_domains.h
@@ -6,10 +6,16 @@
 #ifndef __SOC_ROCKCHIP_PM_DOMAINS_H__
 #define __SOC_ROCKCHIP_PM_DOMAINS_H__
 
+#include <linux/errno.h>
+
+struct device;
+
 #ifdef CONFIG_ROCKCHIP_PM_DOMAINS
 
 int rockchip_pmu_block(void);
 void rockchip_pmu_unblock(void);
+int rockchip_pmu_idle_reset(struct device *dev, int (*reset)(void *data),
+			    void *data);
 
 #else /* CONFIG_ROCKCHIP_PM_DOMAINS */
 
@@ -20,6 +26,12 @@ static inline int rockchip_pmu_block(void)
 
 static inline void rockchip_pmu_unblock(void) { }
 
+static inline int rockchip_pmu_idle_reset(struct device *dev,
+					  int (*reset)(void *data), void *data)
+{
+	return -EOPNOTSUPP;
+}
+
 #endif /* CONFIG_ROCKCHIP_PM_DOMAINS */
 
 #endif /* __SOC_ROCKCHIP_PM_DOMAINS_H__ */

-- 
2.55.0

