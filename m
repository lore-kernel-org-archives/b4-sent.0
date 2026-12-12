From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:08 -0800
Subject: [PATCH 02/10] clk: rockchip: rk3399: Add SCLK_DPHY_PLL rate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-2-5752d3cc0ed1@gmail.com>
References: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
In-Reply-To: <20261211-ppp-v1-0-5752d3cc0ed1@gmail.com>
To: u-boot@lists.u-boot-project.org
Cc: Lukasz Majewski <lukma@nabladev.com>, Quentin Schulz <u-boot@0leil.net>, 
 Tom Rini <trini@konsulko.com>, Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 Johan Jonker <jbx6244@gmail.com>, 
 Alper Nebi Yasak <alpernebiyasak@gmail.com>, 
 =?utf-8?q?J=C3=A9r=C3=A9mie_Dautheribes_=28Schneider_Electric=29?= <jeremie.dautheribes@bootlin.com>, 
 Marek Vasut <marex@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Peter Robinson <pbrobinson@gmail.com>, Rudraksha Gupta <guptarud@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=847;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=7hcPv/u9V+fpiOd79D09zRVkJeJ4JS3920gcfYKhdec=;
 b=vLardsuEOy3HadmfxKbkzGF/5stGUWLXZfnhOqreAM5+iJ3vvUPDr3Gc0jik3fL1n+GkqBynI
 iv2pDkLYueNBc805AhhTn0Q0DjFxEZL+duV5I79uRQQskXvSIuOPK2C
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dw_mipi_dsi_rockchip reads the rate of its "ref" clock, SCLK_DPHY_PLL,
to configure the D-PHY PLL, but the RK3399 clock driver does not know
it. Return the 24 MHz oscillator rate: in clk-rk3399.c in Linux,
clk_dphy_pll is fed from xin24m through clk_mipidphy_ref.

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 drivers/clk/rockchip/clk_rk3399.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/clk/rockchip/clk_rk3399.c b/drivers/clk/rockchip/clk_rk3399.c
index c5c9a691b2d..4420d94583e 100644
--- a/drivers/clk/rockchip/clk_rk3399.c
+++ b/drivers/clk/rockchip/clk_rk3399.c
@@ -977,6 +977,7 @@ static ulong rk3399_clk_get_rate(struct clk *clk)
 	case SCLK_UART3:
 	case SCLK_USB3OTG0_REF:
 	case SCLK_USB3OTG1_REF:
+	case SCLK_DPHY_PLL:
 		return OSC_HZ;
 	case PCLK_HDMI_CTRL:
 		break;

-- 
2.56.1

