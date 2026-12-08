From: Cunhao Lu <1579567540@qq.com>
Date: Tue, 08 Dec 2026 18:47:00 +0800
Subject: [PATCH v6 4/7] pmdomain: rockchip: Allow a per-domain clock-ungate
 bank
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-add-board-ok3572-c-pmdomain-v6-4-600a5260268d@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796726818; l=1165;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=n5P0VwKzKbZfQmawsrgd+ov0C14QvTGZPJAOBxz8qHo=;
 b=+lQuuZK92D4IvwXRrKMrUPm6LJxIqnEvjfuEeUeTPMHEE7wo4RhRtA1cgtxzMAZF90msxWhSx
 AyQDt4DpFt0AEJZcLnjAcje8YjIdquIt7KiB7d7AUfc7+1MJ7Ph0985
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RK3572 ungates the NVM0, NPU and GPU clocks through the register at
0x154. Other domains use the register at 0x150. Add the domain offset
when writing the high-word mask so each transition ungates its clocks.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
 drivers/pmdomain/rockchip/pm-domains.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index c4d8ff2b515d..7001b19c5414 100644
--- a/drivers/pmdomain/rockchip/pm-domains.c
+++ b/drivers/pmdomain/rockchip/pm-domains.c
@@ -61,6 +61,7 @@ struct rockchip_domain_info {
 	u32 mem_offset;
 	u32 req_offset;
 	u32 status_offset;
+	u32 clk_ungate_offset;
 	u32 delay_us;
 };
 
@@ -412,7 +413,10 @@ static int rockchip_pmu_ungate_clk(struct rockchip_pm_domain *pd, bool ungate)
 
 	val = ungate ? (pd_info->clk_ungate_mask | clk_ungate_w_mask) :
 			clk_ungate_w_mask;
-	regmap_write(pmu->regmap, pmu->info->clk_ungate_offset, val);
+
+	regmap_write(pmu->regmap,
+		     pmu->info->clk_ungate_offset + pd_info->clk_ungate_offset,
+		     val);
 
 	return 0;
 }

-- 
2.34.1

