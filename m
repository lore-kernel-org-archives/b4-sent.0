From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 14:14:12 +0000
Subject: [PATCH net] net: stmmac: dwmac-tegra: Disable clocks if reset
 deassert fails in resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-dwmac-tegra-v1-1-59cafddab58b@gmail.com>
X-B4-Tracking: v=1; b=H4sIALOzGmsC/yWMwQrCMBAFf6W8s4FNkFr8FfGQZrftFholiVYo/
 fdGPc7AzIYsSSXj2mxI8tasj1jBnhqEycdRjHJlOHKtdZYMr4sPpsiYvDlz1xKT9Rcm1OKZZND
 P73ZDlIL7X+ZXP0so3w/2/QB2XKK/dAAAAA==
X-Change-ID: 20261210-dwmac-tegra-4d860d01a7d0
To: maxime.chevallier@bootlin.com, edumazet@kernel.org, 
 andrew+netdev@lunn.ch, p.zabel@pengutronix.de, pabeni@redhat.com, 
 mcoquelin.stm32@gmail.com, kuba@kernel.org, jonathanh@nvidia.com, 
 thierry.reding@kernel.org, davem@davemloft.net, 
 alexandre.torgue@foss.st.com
Cc: linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-tegra@vger.kernel.org, linux-stm32@st-md-mailman.stormreply.com, 
 james.hilliard1@gmail.com, netdev@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912052; l=1932;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=KDt1BlBDNfuU4iukhhKb7Ripb4dCXlE4ysAgCCOr0dw=;
 b=GRJsmpWvDa/tbmhBz4QytgSETTLH7vyAEuU+YsCetCLKSg1RuVs+rm/JcXpmw34tRwwjKQy+E
 vRfdHcNU4XpAzw5IOFVmZgb5x0nAN6rfW3jzct4kBqOaHKmAv5Lukgd
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

tegra_mgbe_resume() enables the MGBE clocks first and then deasserts
the MAC reset. If reset_control_deassert() fails, the function returns
without disabling the clocks again:

	err = reset_control_deassert(mgbe->rst_mac);
	if (err < 0)
		return err;

The later error paths in the same function (the TX lane timeout and a
failed stmmac_resume()) already call clk_bulk_disable_unprepare(), so
the clocks stay enabled only on this one path.

Disable the clocks on this error path too.

Found with a static analysis tool and checked by hand.

Fixes: d8ca113724e7 ("net: stmmac: tegra: Add MGBE support")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
The same reset-deassert cleanup is part of a larger change in James
Hilliard's stmmac series, which is deferred in net-next:
https://lore.kernel.org/all/20260927-submit-stmmac-reset-fixes-v1-v5-13-feec6c14dd06@gmail.com/

This patch sends just this cleanup separately for net.

Compile tested on arm64 (W=1). I don't have the hardware.
---
 drivers/net/ethernet/stmicro/stmmac/dwmac-tegra.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/stmicro/stmmac/dwmac-tegra.c b/drivers/net/ethernet/stmicro/stmmac/dwmac-tegra.c
index f786b6ce4480..102faa960d0c 100644
--- a/drivers/net/ethernet/stmicro/stmmac/dwmac-tegra.c
+++ b/drivers/net/ethernet/stmicro/stmmac/dwmac-tegra.c
@@ -79,8 +79,10 @@ static int __maybe_unused tegra_mgbe_resume(struct device *dev)
 		return err;
 
 	err = reset_control_deassert(mgbe->rst_mac);
-	if (err < 0)
+	if (err < 0) {
+		clk_bulk_disable_unprepare(ARRAY_SIZE(mgbe_clks), mgbe->clks);
 		return err;
+	}
 
 	/* Enable common interrupt at wrapper level */
 	writel(MAC_SBD_INTR, mgbe->regs + MGBE_WRAP_COMMON_INTR_ENABLE);



