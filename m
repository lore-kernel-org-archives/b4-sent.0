From: Suyuan Wang <shyckless@gmail.com>
Date: Fri, 11 Dec 2026 13:18:49 +0000
Subject: [PATCH net-next v2] net: stmmac: dwmac-tegra: Disable clocks if
 reset deassert fails in resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dwmac-tegra-v2-1-ae1957265cf6@gmail.com>
X-B4-Tracking: v=1; b=H4sIADn4G2sC/yWMwQrCMBAFf6XsuQtmlVr8Fekhpi91BaMkqQZK/
 920HodhZqGEqEh0aRaK+GjSV6ggbUPubsME1rEyyUE6I8bw+H1axxlTtAzf966Toz/hTLV4R3g
 t++1KAZkDSqbhb9J8e8DlbUbr+gOFB828eQAAAA==
X-Change-ID: 20261211-dwmac-tegra-ef88c623f4e7
To: jonathanh@nvidia.com, davem@davemloft.net, kuba@kernel.org, 
 p.zabel@pengutronix.de, maxime.chevallier@bootlin.com, pabeni@redhat.com, 
 edumazet@kernel.org, mcoquelin.stm32@gmail.com, thierry.reding@kernel.org, 
 alexandre.torgue@foss.st.com, andrew+netdev@lunn.ch
Cc: linux-arm-kernel@lists.infradead.org, james.hilliard1@gmail.com, 
 linux-stm32@st-md-mailman.stormreply.com, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-tegra@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796995129; l=2065;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=usfJrBUMEJyCu9PLGpHvrAekgNGG1LNlr7Y5Jx0KlsI=;
 b=mbQX4Qf66zDbNWLdRCskYxxLlqv4JcYi/jZkk+YdtN7LV81lKCky6+tgSRX9Sz1pk7XUCUomo
 hyYSidzOuK+ATzCsixqYqa1d8Xkgng5oIFh9hE0oeAZ/clGotxCzGFn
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
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v2:
- Target net-next instead of net and drop Cc: stable, since the
  failure has not been seen or reported (Maxime).

v1: https://lore.kernel.org/all/20261210-dwmac-tegra-v1-1-59cafddab58b@gmail.com/

The same reset-deassert cleanup is part of a larger change in James
Hilliard's stmmac series, which is deferred in net-next:
https://lore.kernel.org/all/20260927-submit-stmmac-reset-fixes-v1-v5-13-feec6c14dd06@gmail.com/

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



