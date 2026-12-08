From: Cunhao Lu <1579567540@qq.com>
Date: Tue, 08 Dec 2026 18:46:59 +0800
Subject: [PATCH v6 3/7] pmdomain: rockchip: Allow per-domain idle and ACK
 status offsets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-add-board-ok3572-c-pmdomain-v6-3-600a5260268d@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796726818; l=1944;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=hr1LAxzPuScmo29JdC329SjUTFLN4ewzMzpRTMLPpAg=;
 b=e17EL/cSAMOfRy56SXIX9Mc3keHki58wWQQ9HZHd0h2DLpkQhG8dRh/4csvWZYPFK2IJqM8Bz
 m8+c82pL2+XCe+R5uupAUr9IoaDINjXbtGYi6sUBqmf7BRqtVzAH85q
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On RK3572 the NVM0, NPU and GPU idle ACK bits are in the
second register bank. Poll the idle status and ACK registers
selected by each domain. The zero offset selects the first bank on
existing SoCs.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
 drivers/pmdomain/rockchip/pm-domains.c | 13 ++++++++-----
 1 file changed, 8 insertions(+), 5 deletions(-)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index f8c741087fbe..c4d8ff2b515d 100644
--- a/drivers/pmdomain/rockchip/pm-domains.c
+++ b/drivers/pmdomain/rockchip/pm-domains.c
@@ -60,6 +60,7 @@ struct rockchip_domain_info {
 	u32 pwr_offset;
 	u32 mem_offset;
 	u32 req_offset;
+	u32 status_offset;
 	u32 delay_us;
 };
 
@@ -381,15 +382,18 @@ static bool rockchip_pmu_domain_is_idle(struct rockchip_pm_domain *pd)
 	const struct rockchip_domain_info *pd_info = pd->info;
 	unsigned int val;
 
-	regmap_read(pmu->regmap, pmu->info->idle_offset, &val);
+	regmap_read(pmu->regmap,
+		    pmu->info->idle_offset + pd_info->status_offset, &val);
 	return (val & pd_info->idle_mask) == pd_info->idle_mask;
 }
 
-static unsigned int rockchip_pmu_read_ack(struct rockchip_pmu *pmu)
+static unsigned int rockchip_pmu_read_ack(struct rockchip_pm_domain *pd)
 {
+	struct rockchip_pmu *pmu = pd->pmu;
 	unsigned int val;
 
-	regmap_read(pmu->regmap, pmu->info->ack_offset, &val);
+	regmap_read(pmu->regmap,
+		    pmu->info->ack_offset + pd->info->status_offset, &val);
 	return val;
 }
 
@@ -437,9 +441,8 @@ static int rockchip_pmu_set_idle_request(struct rockchip_pm_domain *pd,
 
 	wmb();
 
-	/* Wait util idle_ack = 1 */
 	target_ack = idle ? pd_info->ack_mask : 0;
-	ret = readx_poll_timeout_atomic(rockchip_pmu_read_ack, pmu, val,
+	ret = readx_poll_timeout_atomic(rockchip_pmu_read_ack, pd, val,
 					(val & pd_info->ack_mask) == target_ack,
 					0, 10000);
 	if (ret) {

-- 
2.34.1

