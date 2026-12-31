From: Petr Hodina <petr.hodina@protonmail.com>
Date: Thu, 31 Dec 2026 20:23:06 +0100
Subject: [PATCH v3 01/14] clk: rockchip: rk3399: add the clocks the DSI and
 VOP paths need
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-pinephone-pro-defconfig-v3-1-6695bcd44f80@protonmail.com>
References: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
In-Reply-To: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Simon Glass <sjg@chromium.org>, 
 Philipp Tomsich <philipp.tomsich@vrull.eu>, 
 Kever Yang <kever.yang@rock-chips.com>, 
 Quentin Schulz <quentin.schulz@cherry.de>, 
 Peter Robinson <pbrobinson@gmail.com>, Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, Ondrej Jirman <megi@xff.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 David Heidelberg <david@ixit.cz>, Rudraksha Gupta <guptarud@gmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798744990; l=4764;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=DWL+6Sb0UKHtaRyFNRn/U6dVyi+umy67me0dzhefWiA=;
 b=1Xyv8Za/f93AljvTcIpACsok8efw/QFu5LVAui5X3g9lfeYoZ9NX2rMMXIRt8YmINsTwqLuT0
 08FVOFnNxqiDmZNmVRPfN8nUVW+GWVtJmg1FQd9U0Cx/oQTbYn6wkrY
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Handle SCLK_DPHY_PLL (fixed 24MHz), set_rate for ACLK_VOP0 and
HCLK_VOP0. Add enable/disable for SCLK_DPHY_TX0_CFG and PCLK_VIO_GRF.

Implement set_parent for the VOP dclks, so that the assigned-clock-parents
of the VOPs are applied instead of failing the probe: the dclk divider
selects VPLL, CPLL or GPLL, and the dclk selects the divider or the
fractional divider. The rate is still set by rk3399_vop_set_clk().

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/clk/rockchip/clk_rk3399.c | 88 +++++++++++++++++++++++++++++++++++++++
 1 file changed, 88 insertions(+)

diff --git a/drivers/clk/rockchip/clk_rk3399.c b/drivers/clk/rockchip/clk_rk3399.c
index 6e87db18be0..640d91facb9 100644
--- a/drivers/clk/rockchip/clk_rk3399.c
+++ b/drivers/clk/rockchip/clk_rk3399.c
@@ -231,7 +231,10 @@ enum {
 	DCLK_VOP_DCLK_SEL_DIVOUT        = 0,
 	DCLK_VOP_PLL_SEL_SHIFT          = 8,
 	DCLK_VOP_PLL_SEL_MASK           = 3 << DCLK_VOP_PLL_SEL_SHIFT,
+	DCLK_VOP_DCLK_SEL_FRAC          = 1,
 	DCLK_VOP_PLL_SEL_VPLL           = 0,
+	DCLK_VOP_PLL_SEL_CPLL           = 1,
+	DCLK_VOP_PLL_SEL_GPLL           = 2,
 	DCLK_VOP_DIV_CON_MASK           = 0xff,
 	DCLK_VOP_DIV_CON_SHIFT          = 0,
 
@@ -977,6 +980,7 @@ static ulong rk3399_clk_get_rate(struct clk *clk)
 	case SCLK_UART3:
 	case SCLK_USB3OTG0_REF:
 	case SCLK_USB3OTG1_REF:
+	case SCLK_DPHY_PLL:
 		return OSC_HZ;
 	case PCLK_HDMI_CTRL:
 		break;
@@ -1064,6 +1068,8 @@ static ulong rk3399_clk_set_rate(struct clk *clk, ulong rate)
 	case DCLK_VOP1:
 		ret = rk3399_vop_set_clk(priv->cru, clk->id, rate);
 		break;
+	case ACLK_VOP0:
+	case HCLK_VOP0:
 	case ACLK_VOP1:
 	case HCLK_VOP1:
 	case HCLK_SD:
@@ -1160,6 +1166,71 @@ static int __maybe_unused rk3399_pciephy_set_parent(struct clk *clk,
 	return -EINVAL;
 }
 
+/*
+ * The dclk of a VOP comes from a divider, fed by VPLL, CPLL or GPLL, or from
+ * a fractional divider. This only selects the parents, the rate is set by
+ * rk3399_vop_set_clk().
+ */
+static int __maybe_unused rk3399_vop_set_parent(struct clk *clk,
+						struct clk *parent)
+{
+	struct rk3399_clk_priv *priv = dev_get_priv(clk->dev);
+	void *reg;
+	ulong div_id, frac_id;
+	u32 sel;
+
+	if (parent->dev != clk->dev)
+		return -EINVAL;
+
+	switch (clk->id) {
+	case DCLK_VOP0_DIV:
+	case DCLK_VOP0:
+		reg = &priv->cru->clksel_con[49];
+		div_id = DCLK_VOP0_DIV;
+		frac_id = DCLK_VOP0_FRAC;
+		break;
+	case DCLK_VOP1_DIV:
+	case DCLK_VOP1:
+		reg = &priv->cru->clksel_con[50];
+		div_id = DCLK_VOP1_DIV;
+		frac_id = DCLK_VOP1_FRAC;
+		break;
+	default:
+		return -ENOENT;
+	}
+
+	if (clk->id == div_id) {
+		switch (parent->id) {
+		case PLL_VPLL:
+			sel = DCLK_VOP_PLL_SEL_VPLL;
+			break;
+		case PLL_CPLL:
+			sel = DCLK_VOP_PLL_SEL_CPLL;
+			break;
+		case PLL_GPLL:
+			sel = DCLK_VOP_PLL_SEL_GPLL;
+			break;
+		default:
+			return -EINVAL;
+		}
+		rk_clrsetreg(reg, DCLK_VOP_PLL_SEL_MASK,
+			     sel << DCLK_VOP_PLL_SEL_SHIFT);
+		return 0;
+	}
+
+	if (parent->id == div_id)
+		sel = DCLK_VOP_DCLK_SEL_DIVOUT;
+	else if (parent->id == frac_id)
+		sel = DCLK_VOP_DCLK_SEL_FRAC;
+	else
+		return -EINVAL;
+
+	rk_clrsetreg(reg, DCLK_VOP_DCLK_SEL_MASK,
+		     sel << DCLK_VOP_DCLK_SEL_SHIFT);
+
+	return 0;
+}
+
 static int __maybe_unused rk3399_clk_set_parent(struct clk *clk,
 						struct clk *parent)
 {
@@ -1168,6 +1239,11 @@ static int __maybe_unused rk3399_clk_set_parent(struct clk *clk,
 		return rk3399_gmac_set_parent(clk, parent);
 	case SCLK_PCIEPHY_REF:
 		return rk3399_pciephy_set_parent(clk, parent);
+	case DCLK_VOP1_DIV:
+	case DCLK_VOP0_DIV:
+	case DCLK_VOP1:
+	case DCLK_VOP0:
+		return rk3399_vop_set_parent(clk, parent);
 	}
 
 	debug("%s: unsupported clk %ld\n", __func__, clk->id);
@@ -1261,6 +1337,12 @@ static int rk3399_clk_enable(struct clk *clk)
 		if (readl(&priv->cru->clksel_con[18]) & BIT(10))
 			rk_clrreg(&priv->cru->clkgate_con[12], BIT(6));
 		break;
+	case SCLK_DPHY_TX0_CFG:
+		rk_clrreg(&priv->cru->clkgate_con[21], BIT(1));
+		break;
+	case PCLK_VIO_GRF:
+		rk_clrreg(&priv->cru->clkgate_con[29], BIT(12));
+		break;
 	default:
 		debug("%s: unsupported clk %ld\n", __func__, clk->id);
 		return -ENOENT;
@@ -1356,6 +1438,12 @@ static int rk3399_clk_disable(struct clk *clk)
 		if (readl(&priv->cru->clksel_con[18]) & BIT(10))
 			rk_setreg(&priv->cru->clkgate_con[12], BIT(6));
 		break;
+	case SCLK_DPHY_TX0_CFG:
+		rk_setreg(&priv->cru->clkgate_con[21], BIT(1));
+		break;
+	case PCLK_VIO_GRF:
+		rk_setreg(&priv->cru->clkgate_con[29], BIT(12));
+		break;
 	default:
 		debug("%s: unsupported clk %ld\n", __func__, clk->id);
 		return -ENOENT;

-- 
2.56.1

