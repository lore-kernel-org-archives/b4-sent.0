From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 16 Dec 2026 12:34:04 +0000
Subject: [PATCH v2] phy: broadcom: brcm-usb: unwind clocks on probe failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-brcm-usb-v2-1-5ae4b867b758@gmail.com>
X-B4-Tracking: v=1; b=H4sIADuFImsC/yXM3QpAQBCG4VvZ5tiWHdriVuTArsEoP+0gJfduc
 fjU+30XCAUmgVJdEOhg4WWOwESBH5q5J81tNGCK1qCx2gU/6V2czgvnscia1NoOYr4G6vj8rqr
 6t+xuJL+9e7jvB27uGXBsAAAA
X-Change-ID: 20261216-brcm-usb-49bc293a066f
To: vkoul@kernel.org, justin.chen@broadcom.com, alcooperx@gmail.com
Cc: linux-phy@lists.infradead.org, stable@vger.kernel.org, 
 vulab@iscas.ac.cn, mani@kernel.org, ae878000@gmail.com, 
 neil.armstrong@linaro.org, mhun512@gmail.com, 
 bcm-kernel-feedback-list@broadcom.com, linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797424444; l=6080;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=20fCok1n0JPsDtTEit+CP4dDqRyWswjID5gGrFQHl4I=;
 b=ESFt2gz7AhzOb3VAJAPR0jaRbavFHDxL22K4LPOEtrquW/KsHNdEHtY/sojxaUDldzyLlZ+Bs
 O2Up+jy8x6AA823kfE58PCV5ljj3gITxP3/8fYKp74Mv3AFrzTLMpYl
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Myeonghun Pak <mhun512@gmail.com>

brcm_usb_phy_dvr_init() enables the optional USB2 and USB3 clocks before
creating all PHYs and acquiring the remaining probe resources.  Several
later failures return without disabling clocks that were already enabled,
and deferred probe retries can keep increasing their enable counts.

The clock references taken with of_clk_get_by_name() and clk_get() are
also never put, neither on probe failure nor on removal.

Get the clocks with devm_clk_get(), and disable the clocks that were
enabled, in reverse order, when initialization fails.  Keep the existing
clock enable and disable sequence on successful probe.

This issue was identified during our ongoing static-analysis research while
reviewing kernel code. OpenAI GPT-5.6 assisted with the analysis.

[Suyuan Wang: use two error labels instead of tracking each enable, as
 suggested by Manivannan, and use devm_clk_get() so that the clock
 references are put as well]

Fixes: 49859e55e364 ("phy: usb: phy-brcm-usb: Add Broadcom STB USB phy driver")
Cc: stable@vger.kernel.org
Co-developed-by: Ijae Kim <ae878000@gmail.com>
Signed-off-by: Ijae Kim <ae878000@gmail.com>
Signed-off-by: Myeonghun Pak <mhun512@gmail.com>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Manivannan asked for a simpler error path on 12 October. I have not
seen a v2, so I am sending one. Myeonghun is still the author.

The clock reference leak was also reported by Wentao Liang, and Mani
asked there for all the leaks to be fixed in one patch:
https://lore.kernel.org/all/20261103104240.1373792-1-vulab@iscas.ac.cn/

I dropped Justin's Reviewed-by because the code changed.

The handling of clock lookup errors is unchanged: as before, anything
other than -EPROBE_DEFER is treated as a missing clock. Switching to
devm_clk_get_optional() would make such errors fail the probe, which I
think is better done separately.

Changes in v2:
- Use two error labels instead of the per-clock "enabled" flags. The
  first label is not used when the USB3 clock failed to enable (Mani).
- Get the clocks with devm_clk_get(), so the references are also put on
  probe failure and on removal. dvr_init() no longer needs the
  device_node argument.
- Rebase on next-20261211.

v1: https://lore.kernel.org/all/20260913012956.16443-1-mhun512@gmail.com/

Compile tested on arm64 (W=1). I don't have the hardware.
---
 drivers/phy/broadcom/phy-brcm-usb.c | 39 ++++++++++++++++++++++++-------------
 1 file changed, 25 insertions(+), 14 deletions(-)

diff --git a/drivers/phy/broadcom/phy-brcm-usb.c b/drivers/phy/broadcom/phy-brcm-usb.c
index 0662ff450628..966f6f5eabf3 100644
--- a/drivers/phy/broadcom/phy-brcm-usb.c
+++ b/drivers/phy/broadcom/phy-brcm-usb.c
@@ -401,14 +401,13 @@ static int brcm_usb_get_regs(struct platform_device *pdev,
 }
 
 static int brcm_usb_phy_dvr_init(struct platform_device *pdev,
-				 struct brcm_usb_phy_data *priv,
-				 struct device_node *dn)
+				 struct brcm_usb_phy_data *priv)
 {
 	struct device *dev = &pdev->dev;
 	struct phy *gphy = NULL;
 	int err;
 
-	priv->usb_20_clk = of_clk_get_by_name(dn, "sw_usb");
+	priv->usb_20_clk = devm_clk_get(dev, "sw_usb");
 	if (IS_ERR(priv->usb_20_clk)) {
 		if (PTR_ERR(priv->usb_20_clk) == -EPROBE_DEFER)
 			return -EPROBE_DEFER;
@@ -423,7 +422,8 @@ static int brcm_usb_phy_dvr_init(struct platform_device *pdev,
 		gphy = devm_phy_create(dev, NULL, &brcm_usb_phy_ops);
 		if (IS_ERR(gphy)) {
 			dev_err(dev, "failed to create EHCI/OHCI PHY\n");
-			return PTR_ERR(gphy);
+			err = PTR_ERR(gphy);
+			goto err_disable_usb_20_clk;
 		}
 		priv->phys[BRCM_USB_PHY_2_0].phy = gphy;
 		priv->phys[BRCM_USB_PHY_2_0].id = BRCM_USB_PHY_2_0;
@@ -434,29 +434,34 @@ static int brcm_usb_phy_dvr_init(struct platform_device *pdev,
 		gphy = devm_phy_create(dev, NULL, &brcm_usb_phy_ops);
 		if (IS_ERR(gphy)) {
 			dev_err(dev, "failed to create XHCI PHY\n");
-			return PTR_ERR(gphy);
+			err = PTR_ERR(gphy);
+			goto err_disable_usb_20_clk;
 		}
 		priv->phys[BRCM_USB_PHY_3_0].phy = gphy;
 		priv->phys[BRCM_USB_PHY_3_0].id = BRCM_USB_PHY_3_0;
 		phy_set_drvdata(gphy, &priv->phys[BRCM_USB_PHY_3_0]);
 
-		priv->usb_30_clk = of_clk_get_by_name(dn, "sw_usb3");
+		priv->usb_30_clk = devm_clk_get(dev, "sw_usb3");
 		if (IS_ERR(priv->usb_30_clk)) {
-			if (PTR_ERR(priv->usb_30_clk) == -EPROBE_DEFER)
-				return -EPROBE_DEFER;
+			if (PTR_ERR(priv->usb_30_clk) == -EPROBE_DEFER) {
+				err = -EPROBE_DEFER;
+				goto err_disable_usb_20_clk;
+			}
 			dev_info(dev,
 				 "USB3.0 clock not found in Device Tree\n");
 			priv->usb_30_clk = NULL;
 		}
 		err = clk_prepare_enable(priv->usb_30_clk);
 		if (err)
-			return err;
+			goto err_disable_usb_20_clk;
 	}
 
-	priv->suspend_clk = clk_get(dev, "usb0_freerun");
+	priv->suspend_clk = devm_clk_get(dev, "usb0_freerun");
 	if (IS_ERR(priv->suspend_clk)) {
-		if (PTR_ERR(priv->suspend_clk) == -EPROBE_DEFER)
-			return -EPROBE_DEFER;
+		if (PTR_ERR(priv->suspend_clk) == -EPROBE_DEFER) {
+			err = -EPROBE_DEFER;
+			goto err_disable_usb_30_clk;
+		}
 		dev_err(dev, "Suspend Clock not found in Device Tree\n");
 		priv->suspend_clk = NULL;
 	}
@@ -469,7 +474,7 @@ static int brcm_usb_phy_dvr_init(struct platform_device *pdev,
 				       brcm_usb_phy_wake_isr, 0,
 				       dev_name(dev), dev);
 		if (err < 0)
-			return err;
+			goto err_disable_usb_30_clk;
 		device_set_wakeup_capable(dev, 1);
 	} else {
 		dev_info(dev,
@@ -477,6 +482,12 @@ static int brcm_usb_phy_dvr_init(struct platform_device *pdev,
 	}
 
 	return 0;
+
+err_disable_usb_30_clk:
+	clk_disable_unprepare(priv->usb_30_clk);
+err_disable_usb_20_clk:
+	clk_disable_unprepare(priv->usb_20_clk);
+	return err;
 }
 
 static int brcm_usb_phy_probe(struct platform_device *pdev)
@@ -542,7 +553,7 @@ static int brcm_usb_phy_probe(struct platform_device *pdev)
 			return -EINVAL;
 	}
 
-	err = brcm_usb_phy_dvr_init(pdev, priv, dn);
+	err = brcm_usb_phy_dvr_init(pdev, priv);
 	if (err)
 		return err;
 



