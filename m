From: Rudraksha Gupta <guptarud@gmail.com>
Date: Fri, 11 Dec 2026 19:35:07 -0800
Subject: [PATCH 01/10] clk: rockchip: rk3399: Accept DCLK_VOP1 parents
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ppp-v1-1-5752d3cc0ed1@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046507; l=1205;
 i=guptarud@gmail.com; s=20240916; h=from:subject:message-id;
 bh=oD1yGc+VJa4A2rus0sRsh7v+H4ldZiz9CqaNYTt79M4=;
 b=f5tXIZ2prZ0Avr5KulSBjYCRBUaLHcA8cmayc5/hVUZszY+5l/lfpN8lBNsrbScLn1gHebhnH
 BFGnhN0ByZOA86tYE49ErK7/7e7B0/xV0cUeWD+xTqt2E4gaVXi39ui
X-Developer-Key: i=guptarud@gmail.com; a=ed25519;
 pk=ETrudRugWAtOpr0OhRiheQ1lXM4Kk4KGFnBySlKDi2I=
X-Endpoint-Received: by B4 Relay for guptarud@gmail.com/20240916 with auth_id=211
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The vopl node in rk3399-pinephone-pro.dts assigns parents to
DCLK_VOP1_DIV and DCLK_VOP1. The RK3399 clock driver rejects them, so
clk_set_defaults() fails and vopl, which drives the display, does not
probe.

Accept them, as is already done for the ACLK_VOP1 and HCLK_VOP1 rates.
rk3399_vop_set_clk() sets up the DCLK source anyway. vopb has the same
properties, but only vopl, the first video device, is probed for the
video console.

Signed-off-by: Rudraksha Gupta <guptarud@gmail.com>
---
 drivers/clk/rockchip/clk_rk3399.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/clk/rockchip/clk_rk3399.c b/drivers/clk/rockchip/clk_rk3399.c
index 6e87db18be0..c5c9a691b2d 100644
--- a/drivers/clk/rockchip/clk_rk3399.c
+++ b/drivers/clk/rockchip/clk_rk3399.c
@@ -1168,6 +1168,10 @@ static int __maybe_unused rk3399_clk_set_parent(struct clk *clk,
 		return rk3399_gmac_set_parent(clk, parent);
 	case SCLK_PCIEPHY_REF:
 		return rk3399_pciephy_set_parent(clk, parent);
+	case DCLK_VOP1_DIV:
+	case DCLK_VOP1:
+		/* VOP DCLK parent is configured in rk3399_vop_set_clk() */
+		return 0;
 	}
 
 	debug("%s: unsupported clk %ld\n", __func__, clk->id);

-- 
2.56.1

