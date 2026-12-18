From: Cunhao Lu <1579567540@qq.com>
Date: Fri, 18 Dec 2026 09:04:31 +0000
Subject: [PATCH v7 2/7] pmdomain: rockchip: Use an unsigned clock-ungate
 mask
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-add-board-ok3572-c-pmdomain-v7-2-716d4a7448d3@qq.com>
References: <20261218-add-board-ok3572-c-pmdomain-v7-0-716d4a7448d3@qq.com>
In-Reply-To: <20261218-add-board-ok3572-c-pmdomain-v7-0-716d4a7448d3@qq.com>
To: Ulf Hansson <ulfh@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Elaine Zhang <zhangqing@rock-chips.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Lina Iyer <lina.iyer@linaro.org>, Kevin Hilman <khilman@baylibre.com>, 
 "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>, linux-pm@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797584699; l=1257;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=K4QpDSPO6on7aSBp3qitkGMj+ifUjZ9kufsOiLhDfHk=;
 b=xGrwvGh84Zttn3RJIYe3TrTvGqU2xu4lB6dh0O2tAQfRa9wlQqHX5qpcZXFviNsLAEX8cOOXV
 cJneZuFyx52ApZ50x/D5bJkNj7p4CLjRngbzZokg8rGBrVS/GGkAlB5
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PHP domain on RK3576 uses bit 15 of the clock-ungate register.
Its high-word write enable occupies bit 31. Store the mask as u32 so
the left shift that constructs the register value is unsigned.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
 drivers/pmdomain/rockchip/pm-domains.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index 44ad85baba05..730c15cd77d3 100644
--- a/drivers/pmdomain/rockchip/pm-domains.c
+++ b/drivers/pmdomain/rockchip/pm-domains.c
@@ -54,9 +54,9 @@ struct rockchip_domain_info {
 	bool need_regulator;
 	int pwr_w_mask;
 	int req_w_mask;
-	int clk_ungate_mask;
 	int mem_status_mask;
 	int repair_status_mask;
+	u32 clk_ungate_mask;
 	u32 pwr_offset;
 	u32 mem_offset;
 	u32 req_offset;
@@ -397,8 +397,8 @@ static int rockchip_pmu_ungate_clk(struct rockchip_pm_domain *pd, bool ungate)
 {
 	const struct rockchip_domain_info *pd_info = pd->info;
 	struct rockchip_pmu *pmu = pd->pmu;
+	u32 clk_ungate_w_mask = pd_info->clk_ungate_mask << 16;
 	unsigned int val;
-	int clk_ungate_w_mask = pd_info->clk_ungate_mask << 16;
 
 	if (!pd_info->clk_ungate_mask)
 		return 0;

-- 
2.53.0

