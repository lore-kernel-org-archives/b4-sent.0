From: Cunhao Lu <1579567540@qq.com>
Date: Tue, 08 Dec 2026 18:47:02 +0800
Subject: [PATCH v6 6/7] pmdomain: rockchip: Handle pm_genpd_init() failures
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-add-board-ok3572-c-pmdomain-v6-6-600a5260268d@qq.com>
References: <20261208-add-board-ok3572-c-pmdomain-v6-0-600a5260268d@qq.com>
In-Reply-To: <20261208-add-board-ok3572-c-pmdomain-v6-0-600a5260268d@qq.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Elaine Zhang <zhangqing@rock-chips.com>, Ulf Hansson <ulfh@kernel.org>, 
 Lina Iyer <lina.iyer@linaro.org>, Kevin Hilman <khilman@baylibre.com>, 
 "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796726818; l=1751;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=vSRJnxaO9F0+ie2MmEQkNi24ZaC5XlPoQhSOkKXUNKo=;
 b=t05hxKGcq2IPdzXa1zBaIDw5YApQn1cDwEP32U7dyYWNFMG8+9lX1hujjmVTlELAaPu32uXAj
 FQnS2WeUYnpBPXQl6/Ax2ACWzMa/LjeKaD6EYmbgpCIHZ5ZzMmqEx4F
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pm_genpd_init() can fail to allocate the default power state. The
Rockchip driver ignores this error and adds the partially initialized
domain to the provider's domain table.

Return the error through the existing clock cleanup path before adding
the domain to the table.

Fixes: 59d65b73a23c ("PM / Domains: Make genpd state allocation dynamic")
Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
 drivers/pmdomain/rockchip/pm-domains.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index 41ea915c77cf..c308fa32aca0 100644
--- a/drivers/pmdomain/rockchip/pm-domains.c
+++ b/drivers/pmdomain/rockchip/pm-domains.c
@@ -849,6 +849,7 @@ static int rockchip_pm_add_one_domain(struct rockchip_pmu *pmu,
 	const struct rockchip_domain_info *pd_info;
 	struct rockchip_pm_domain *pd;
 	struct device_node *qos_node;
+	bool is_off;
 	int i, j;
 	u32 id;
 	int error;
@@ -974,11 +975,16 @@ static int rockchip_pm_add_one_domain(struct rockchip_pmu *pmu,
 	pd->genpd.flags = GENPD_FLAG_PM_CLK | GENPD_FLAG_NO_STAY_ON;
 	if (pd_info->active_wakeup)
 		pd->genpd.flags |= GENPD_FLAG_ACTIVE_WAKEUP;
-	pm_genpd_init(&pd->genpd, NULL,
-		      pd->off_at_probe || !rockchip_pmu_domain_is_on(pd) ||
-		      (pd->info->mem_status_mask && !rockchip_pmu_domain_is_mem_on(pd)));
+
+	is_off = pd->off_at_probe || !rockchip_pmu_domain_is_on(pd) ||
+		 (pd_info->mem_status_mask && !rockchip_pmu_domain_is_mem_on(pd));
+
+	error = pm_genpd_init(&pd->genpd, NULL, is_off);
+	if (error)
+		goto err_unprepare_clocks;
 
 	pmu->genpd_data.domains[id] = &pd->genpd;
+
 	return 0;
 
 err_unprepare_clocks:

-- 
2.34.1

