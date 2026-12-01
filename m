From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:23:35 +0400
Subject: [PATCH 4/6] ASoC: mxs-saif: Use devm helpers to register mclk
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-misc-v1-4-eda774714731@mbzuai.ac.ae>
References: <20261201-s2p-asoc-misc-v1-0-eda774714731@mbzuai.ac.ae>
In-Reply-To: <20261201-s2p-asoc-misc-v1-0-eda774714731@mbzuai.ac.ae>
To: Mark Brown <broonie@kernel.org>, Jaroslav Kysela <perex@perex.cz>, 
 Takashi Iwai <tiwai@suse.com>, Frank Li <Frank.Li@nxp.com>, 
 Sascha Hauer <s.hauer@pengutronix.de>, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, Shawn Guo <shawnguo@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>, Sugar Zhang <sugar.zhang@rock-chips.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>, Sameer Pujar <spujar@nvidia.com>, 
 Liam Girdwood <lgirdwood@gmail.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 imx@lists.linux.dev, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-tegra@vger.kernel.org, 
 Wentao Liang <vulab@iscas.ac.cn>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153016; l=2522;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=cs4qeJ3fLUjPfEm1VNMrbw1MOMyT0L+RFPyDXv2u2GM=;
 b=b78eXggQ/E483ebF+SHfjRZE/lVW7S2av/4S/H1dhbhk/5m7R3lLVoXogueoApLAk9olMg5Ow
 yolIO6zwzU2AoaqBP+sBKGl6xBpumqvsC++bHW/Bm3onVpGYhkD8GUB
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mxs_saif_mclk_init() registers the "mxs_saif_mclk" divider and an OF
clock provider for it, and nothing unregisters them. The divider uses
saif->base + SAIF_CTRL as its register and saif->base is mapped with
devm_platform_ioremap_resource(). When probe fails later, for example
with -EPROBE_DEFER from the DMA PCM registration, or the driver is
unbound, the clock stays registered and points into a mapping that is
gone.

On the next probe clk_register_divider() returns -EEXIST, which
mxs_saif_mclk_init() treats as success, so the clock keeps the old
register address.

Register the divider with devm_clk_hw_register_divider() and the
provider with devm_of_clk_add_hw_provider(). Both are then removed
before the register mapping when the driver is unbound or probe fails.

Fixes: 7c9e6150f2e7 ("ASoC: mxs: register saif mclk to clock framework")
---
This also covers the error path fixed by Wentao Liang's patch; only one
of the two is needed:
https://lore.kernel.org/all/20261104024048.1508618-1-vulab@iscas.ac.cn/

Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/mxs/mxs-saif.c | 21 ++++++++++-----------
 1 file changed, 10 insertions(+), 11 deletions(-)

diff --git a/sound/soc/mxs/mxs-saif.c b/sound/soc/mxs/mxs-saif.c
index abdead349a4d..d6aaf200c9aa 100644
--- a/sound/soc/mxs/mxs-saif.c
+++ b/sound/soc/mxs/mxs-saif.c
@@ -765,24 +765,23 @@ static irqreturn_t mxs_saif_irq(int irq, void *dev_id)
 static int mxs_saif_mclk_init(struct platform_device *pdev)
 {
 	struct mxs_saif *saif = platform_get_drvdata(pdev);
-	struct device_node *np = pdev->dev.of_node;
-	struct clk *clk;
+	struct clk_hw *hw;
 	int ret;
 
-	clk = clk_register_divider(&pdev->dev, "mxs_saif_mclk",
-				   __clk_get_name(saif->clk), 0,
-				   saif->base + SAIF_CTRL,
-				   BP_SAIF_CTRL_BITCLK_MULT_RATE, 3,
-				   0, NULL);
-	if (IS_ERR(clk)) {
-		ret = PTR_ERR(clk);
+	hw = devm_clk_hw_register_divider(&pdev->dev, "mxs_saif_mclk",
+					  __clk_get_name(saif->clk), 0,
+					  saif->base + SAIF_CTRL,
+					  BP_SAIF_CTRL_BITCLK_MULT_RATE, 3,
+					  0, NULL);
+	if (IS_ERR(hw)) {
+		ret = PTR_ERR(hw);
 		if (ret == -EEXIST)
 			return 0;
 		dev_err(&pdev->dev, "failed to register mclk: %d\n", ret);
-		return PTR_ERR(clk);
+		return PTR_ERR(hw);
 	}
 
-	ret = of_clk_add_provider(np, of_clk_src_simple_get, clk);
+	ret = devm_of_clk_add_hw_provider(&pdev->dev, of_clk_hw_simple_get, hw);
 	if (ret)
 		return ret;
 

-- 
Git-157)

