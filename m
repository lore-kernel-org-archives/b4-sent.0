From: Cunhao Lu <1579567540@qq.com>
Date: Tue, 08 Dec 2026 18:47:01 +0800
Subject: [PATCH v6 5/7] pmdomain: rockchip: Support active-low power-chain
 status
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-add-board-ok3572-c-pmdomain-v6-5-600a5260268d@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796726818; l=1094;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=Tl30IH7wPkKggK/XZFfvXLJpIyR16V02Srl6UUaXCYo=;
 b=ttcVh0hAqG0MSFrh1toEMN2SCAFTv82Wovt+/tPcl9tPNQMOIoeDHverhZI5s4Slk/1fyxHh3
 eHfv++sWM0kC9BOGgBxPI926rb/ekkCIuh+S1sJMyjT+r1Qn5aBs8eL
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The memory reset sequence waits for the power chain to come up before
cycling domain memory. RK3572 reports completion by clearing the chain
status bit.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
 drivers/pmdomain/rockchip/pm-domains.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index 7001b19c5414..41ea915c77cf 100644
--- a/drivers/pmdomain/rockchip/pm-domains.c
+++ b/drivers/pmdomain/rockchip/pm-domains.c
@@ -66,6 +66,8 @@ struct rockchip_domain_info {
 };
 
 struct rockchip_pmu_info {
+	bool chain_status_inverted;
+
 	u32 pwr_offset;
 	u32 status_offset;
 	u32 req_offset;
@@ -558,6 +560,9 @@ static bool rockchip_pmu_domain_is_chain_on(struct rockchip_pm_domain *pd)
 	regmap_read(pmu->regmap,
 		    pmu->info->chain_status_offset + pd->info->mem_offset, &val);
 
+	if (pmu->info->chain_status_inverted)
+		return !(val & pd->info->mem_status_mask);
+
 	/* 1'b1: power on, 1'b0: power off */
 	return val & pd->info->mem_status_mask;
 }

-- 
2.34.1

