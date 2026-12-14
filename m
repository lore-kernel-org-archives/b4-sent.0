From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 10:47:28 +0800
Subject: [PATCH v9 3/7] drm/msm/dsi/phy: clean up the PLL when vco_prepare
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-rcg-v7-v9-3-43a04ed7c811@163.com>
References: <20261214-rcg-v7-v9-0-43a04ed7c811@163.com>
In-Reply-To: <20261214-rcg-v7-v9-0-43a04ed7c811@163.com>
To: konradybcio@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216448; l=1187;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=A0pmqTEtL0EgkTx6fcP1U5MQrKScnu/r9/WME8TOaNA=;
 b=PneopaWIlegDrFc+d08G+BR7w4udEluZv4inc+k90amZ7mqKlIJwgyLWlgBrEuZJMq0PQBS9S
 w/oXM3XJLiPDxkt8PLopQqfQnyda8gTwh5dUJc19yz/M0CHwbBYnPG6
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dsi_pll_7nm_vco_prepare() takes a PLL bias reference before checking that
the VCO locked.  When the lock fails, for example because the PHY has not
been powered yet, it returns with the bias reference held and the PLL
control bit still asserted, so the next prepare sees a leaked reference
and a stale control bit.

Clear REG_DSI_7nm_PHY_CMN_PLL_CNTRL and drop the bias references on the
failure path.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
 drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c b/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c
index ce86dbf61..25f7c2570 100644
--- a/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c
+++ b/drivers/gpu/drm/msm/dsi/phy/dsi_phy_7nm.c
@@ -513,6 +513,10 @@ static int dsi_pll_7nm_vco_prepare(struct clk_hw *hw)
 	rc = dsi_pll_7nm_lock_status(pll_7nm);
 	if (rc) {
 		pr_err("PLL(%d) lock failed\n", pll_7nm->phy->id);
+		writel(0, pll_7nm->phy->base + REG_DSI_7nm_PHY_CMN_PLL_CNTRL);
+		dsi_pll_disable_pll_bias(pll_7nm);
+		if (pll_7nm->slave)
+			dsi_pll_disable_pll_bias(pll_7nm->slave);
 		goto error;
 	}
 

-- 
2.56.1

