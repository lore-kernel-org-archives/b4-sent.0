From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 23:23:36 +0400
Subject: [PATCH 5/6] ASoC: rockchip: rockchip_pdm: Fix unbalanced clk
 disable in remove
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-s2p-asoc-misc-v1-5-eda774714731@mbzuai.ac.ae>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796153016; l=1397;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=udQq+DRU6zRewThOy2P14m7ln7Frw3nzQRgVnioaid0=;
 b=xzyUyGpbocKx9zlqaNzBscvWC0NYYL/bB9+YIU9LQt/+G/yTxpREmod0kUO8r2YSKPENcC/Ed
 yt0EthlV20kAKpR8QP+EB4ZJS2WfUwFS5iw2zvP5a3cRHHngONFUe7q
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pdm->clk is enabled only by rockchip_pdm_runtime_resume() and disabled
by rockchip_pdm_runtime_suspend(). rockchip_pdm_remove() disables
runtime PM, calls rockchip_pdm_runtime_suspend() by hand if the device
is not suspended yet, and then calls clk_disable_unprepare(pdm->clk)
once more. The driver holds no enable on that clock at this point, so
every unbind disables and unprepares it one time too many. The clk core
warns that the clock is already disabled and already unprepared, unless
another consumer still has it enabled.

Drop the extra call. The clk_disable_unprepare(pdm->hclk) that follows
stays because it pairs with the clk_prepare_enable() in
rockchip_pdm_probe().

Fixes: fc05a5b22253 ("ASoC: rockchip: add support for pdm controller")
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
 sound/soc/rockchip/rockchip_pdm.c | 1 -
 1 file changed, 1 deletion(-)

diff --git a/sound/soc/rockchip/rockchip_pdm.c b/sound/soc/rockchip/rockchip_pdm.c
index a0a89f5bddd9..cc057b47b4d0 100644
--- a/sound/soc/rockchip/rockchip_pdm.c
+++ b/sound/soc/rockchip/rockchip_pdm.c
@@ -670,7 +670,6 @@ static void rockchip_pdm_remove(struct platform_device *pdev)
 	if (!pm_runtime_status_suspended(&pdev->dev))
 		rockchip_pdm_runtime_suspend(&pdev->dev);
 
-	clk_disable_unprepare(pdm->clk);
 	clk_disable_unprepare(pdm->hclk);
 }
 

-- 
Git-157)

