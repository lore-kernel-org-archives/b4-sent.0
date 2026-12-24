From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 24 Dec 2026 09:49:51 +0000
Subject: [PATCH v2] phy: xgene: Disable and release the optional clock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-xgene-phy-v2-1-eb1f7f86ba0d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAL7qLGsC/yXMwQ5EMBRG4VeRu9aES5B5FZkF7Y9r0ZF2SEW8u
 2L5JSfnIA8n8PRJDnLYxMvPRnCakJ46O0KJiSbOuMqZSxVGWKhl2lVhauYGbIzOKfaLwyDhebX
 f137tZ+j/PaDzvAC03s0ZbQAAAA==
X-Change-ID: 20261224-xgene-phy-3d7228e2ddc1
To: vkoul@kernel.org
Cc: olteanv@gmail.com, linux-kernel@vger.kernel.org, 
 linux-phy@lists.infradead.org, mani@kernel.org, neil.armstrong@linaro.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798105791; l=3202;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=rKEqyukngxG7W6YV8gEhNwOr5bOgQo7eJP30W9yQVyI=;
 b=MR5bSbVZPRWhJ5rV4U50bpXNehYaT3O2sXbShqKX0GG65IIqFe+PyKIi8F6pM1xs0HJsdpe6d
 03r1D//QZ74BSkFnWyXevd4V/OAuFPukzSkKST07KHxaRqcQEstgKWN
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

xgene_phy_hw_init() enables the optional clock, but nothing disables
it: the driver has no .exit callback, so the clock stays enabled after
phy_exit(), and repeated init and exit cycles keep increasing its
enable count. The clock is also never released, since
xgene_phy_probe() gets it with clk_get() and has no remove callback.

Add an .exit callback that disables the clock, and use devm_clk_get()
so the clock is put on probe failure and on unbind. Check the return
value of clk_prepare_enable() in xgene_phy_hw_init(), so that .exit
only disables a clock that was enabled. A missing clock still returns
an error pointer that the driver ignores, as before.

Found with a static analysis tool and checked by hand.

Fixes: 88e670fe9d24 ("PHY: add APM X-Gene SoC 15Gbps Multi-purpose PHY driver")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Changes in v2:
- Add an .exit callback that disables the clock, and check the return
  value of clk_prepare_enable(). With only the devm_clk_get() change of
  v1, unbind would put the clock while it is still enabled (Sashiko,
  Mani).
- Change the subject and commit message to match.

I kept ignoring errors from getting the clock, as the driver does
today. Using devm_clk_get_optional() and failing the probe on a real
error (such as -EPROBE_DEFER) would be better, but it changes the
behaviour on boards I can't test, so I left it for a separate patch.

Compile tested only (arm64, W=1); I don't have X-Gene hardware.

v1: https://lore.kernel.org/linux-phy/20261207-xgene-phy-v1-1-1ebfb7eedc49@gmail.com/
---
 drivers/phy/phy-xgene.c | 21 ++++++++++++++++++---
 1 file changed, 18 insertions(+), 3 deletions(-)

diff --git a/drivers/phy/phy-xgene.c b/drivers/phy/phy-xgene.c
index 615e9fca97a2..45bdb489c8ae 100644
--- a/drivers/phy/phy-xgene.c
+++ b/drivers/phy/phy-xgene.c
@@ -1592,9 +1592,13 @@ static int xgene_phy_hw_init(struct phy *phy)
 	/* Setup clock properly after PHY configuration */
 	if (!IS_ERR(ctx->clk)) {
 		/* HW requires an toggle of the clock */
-		clk_prepare_enable(ctx->clk);
+		rc = clk_prepare_enable(ctx->clk);
+		if (rc)
+			return rc;
 		clk_disable_unprepare(ctx->clk);
-		clk_prepare_enable(ctx->clk);
+		rc = clk_prepare_enable(ctx->clk);
+		if (rc)
+			return rc;
 	}
 
 	/* Compute average value */
@@ -1605,8 +1609,19 @@ static int xgene_phy_hw_init(struct phy *phy)
 	return 0;
 }
 
+static int xgene_phy_hw_exit(struct phy *phy)
+{
+	struct xgene_phy_ctx *ctx = phy_get_drvdata(phy);
+
+	if (!IS_ERR(ctx->clk))
+		clk_disable_unprepare(ctx->clk);
+
+	return 0;
+}
+
 static const struct phy_ops xgene_phy_ops = {
 	.init		= xgene_phy_hw_init,
+	.exit		= xgene_phy_hw_exit,
 	.owner		= THIS_MODULE,
 };
 
@@ -1667,7 +1682,7 @@ static int xgene_phy_probe(struct platform_device *pdev)
 		return PTR_ERR(ctx->sds_base);
 
 	/* Retrieve optional clock */
-	ctx->clk = clk_get(&pdev->dev, NULL);
+	ctx->clk = devm_clk_get(&pdev->dev, NULL);
 
 	/* Load override parameters */
 	xgene_phy_get_param(pdev, "apm,tx-eye-tuning",



