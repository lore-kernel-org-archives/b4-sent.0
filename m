From: Cunhao Lu <1579567540@qq.com>
Date: Fri, 18 Dec 2026 09:04:33 +0000
Subject: [PATCH v7 4/7] pmdomain: rockchip: Allow a per-domain clock-ungate
 bank
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-add-board-ok3572-c-pmdomain-v7-4-716d4a7448d3@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797584699; l=1165;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=um3Hm4o9Bz13RA++/4bQLOlhkpdsXpXyORrBwkCC2oA=;
 b=YQP7w0ZnnDl3+C9nNe6jCVCoHZf5w+pAOammi3GwVzDhsqEkn29irehuZcufSCbHp11xbjEJ2
 92VzQJpxi3iAFhXhuBcH1InwSXY+0skjmyltmrGYz+/go/v1HB0wDgQ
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
index a5c7f4d6a06a..2bab09f782a3 100644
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
2.53.0

