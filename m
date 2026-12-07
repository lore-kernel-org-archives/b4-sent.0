From: Suyuan Wang <shyckless@gmail.com>
Date: Mon, 07 Dec 2026 16:25:12 +0000
Subject: [PATCH] phy: xgene: Use devm_clk_get() for the optional clock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-xgene-phy-v1-1-1ebfb7eedc49@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOfdFmsC/yXMQQqAIBBA0avErBPMwrCrRAvLqaaFhVYY4d2zW
 j74/Bs8OkIPTXaDw5M8rTahyDMYZm0nZGSSQXAhC8FrFia0yLb5YlKWlTFKjspoSP3mcKTwvdr
 utz/6BYf9HUCMD2qODEVtAAAA
X-Change-ID: 20261207-xgene-phy-6634dd96f9da
To: vkoul@kernel.org
Cc: linux-kernel@vger.kernel.org, neil.armstrong@linaro.org, 
 linux-phy@lists.infradead.org, mani@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796660712; l=1324;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=Iv3cR97pRm57t6KE7kNjT1DX3tvKHH5LWpdv9Gygul4=;
 b=Lwp3m36ijQ8UD4AAcw8q9NFj5H4N+mQZSmaKDRabzolMR7UwgC8eYGofQnQubjYxdB65ZFvnl
 MXveChFtY6lCbfdluN/bdTzNI0uGBx/SufmHKMi1PR0+aV0VYqLj8oi
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

xgene_phy_probe() gets the optional clock with clk_get(), but the clock
is never released. It leaks when devm_phy_create() or
devm_of_phy_provider_register() fails, and when the driver is unbound,
since there is no remove callback.

Use devm_clk_get() so the clock is put on all these paths. A missing
clock still returns an error pointer that the driver ignores, as
before.

Found with a static analysis tool and checked by hand.

Fixes: 88e670fe9d24 ("PHY: add APM X-Gene SoC 15Gbps Multi-purpose PHY driver")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on arm64 (W=1). I don't have the hardware.
---
 drivers/phy/phy-xgene.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/phy/phy-xgene.c b/drivers/phy/phy-xgene.c
index 615e9fca97a2..89e384514c70 100644
--- a/drivers/phy/phy-xgene.c
+++ b/drivers/phy/phy-xgene.c
@@ -1667,7 +1667,7 @@ static int xgene_phy_probe(struct platform_device *pdev)
 		return PTR_ERR(ctx->sds_base);
 
 	/* Retrieve optional clock */
-	ctx->clk = clk_get(&pdev->dev, NULL);
+	ctx->clk = devm_clk_get(&pdev->dev, NULL);
 
 	/* Load override parameters */
 	xgene_phy_get_param(pdev, "apm,tx-eye-tuning",



