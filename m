From: Mingjie Shen <shen497@purdue.edu>
Date: Thu, 10 Dec 2026 01:57:04 -0500
Subject: [PATCH 1/2] clk: ti: clkctrl: Fix the out-of-bounds write in the
 default clkdm name
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-clk-ti-clkctrl-clkdm-oob-v1-1-3f06e4b26fa0@purdue.edu>
References: <20261210-clk-ti-clkctrl-clkdm-oob-v1-0-3f06e4b26fa0@purdue.edu>
In-Reply-To: <20261210-clk-ti-clkctrl-clkdm-oob-v1-0-3f06e4b26fa0@purdue.edu>
To: Tero Kristo <kristo@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Tony Lindgren <tony@atomide.com>
Cc: linux-omap@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mingjie Shen <shen497@purdue.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796885875; l=2102;
 i=shen497@purdue.edu; s=20261208; h=from:subject:message-id;
 bh=M5oxxQF/B6dEG4Gc6zOGB/62N1MHixfEdk0L+SNeSY0=;
 b=aaiLq+W9QVy3/9mJgCnciRVQOgnkr772rugU5ZnoQo6rk8shbuzeGotSYu7GM79sXQyMdGltD
 DRX11oW9uVPB/ZGlHrMRRujq7zNlBaYA0hX0YgaE1h3Ug1+ZbgLYFgB
X-Developer-Key: i=shen497@purdue.edu; a=ed25519;
 pk=rs2rPQlpawFh2T+3EKQj3jd+QRFMHIBWwdxiQd1iiCA=
X-Endpoint-Received: by B4 Relay for shen497@purdue.edu/20261208 with auth_id=1790
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A clkctrl node with neither clock-output-names nor a ti,clkctrl-<name>
compatible gets its clkdm name from its node name.
_ti_omap4_clkctrl_setup() replaces the clkctrl suffix of the node name
with clkdm:

	provider->clkdm_name[strlen(provider->clkdm_name) - 7] = 0;
	...
	strcat(provider->clkdm_name, "clkdm");

It does not check that the node name ends with clkctrl. For a node name
shorter than 7 characters, strlen() - 7 wraps around, and the zero byte
is written before the clkdm_name array. strcat() then writes past its
end.

The dm814x and dm816x clkctrl nodes are named clk and have taken this
path since commit 255584b13834 ("clk: ti: Stop using legacy clkctrl
names for omap4 and 5") stopped setting TI_CLK_CLKCTRL_COMPAT for them.
For each of them, the zero lands 4 bytes before the 4-byte buffer, and
strcat() writes 5 bytes past its end. The resulting clkdm name clkclkdm
matches no clockdomain, so their clocks get no clockdomain.

Give a node whose name does not end with clkctrl no clkdm name.
omap2_init_clk_clkdm() skips the clocks without one, so the clocks of
the dm814x and dm816x nodes named clk still get no clockdomain.

Fixes: 255584b13834 ("clk: ti: Stop using legacy clkctrl names for omap4 and 5")
Signed-off-by: Mingjie Shen <shen497@purdue.edu>
---
 drivers/clk/ti/clkctrl.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/clk/ti/clkctrl.c b/drivers/clk/ti/clkctrl.c
index f779906cc8ef..2e4ff9f32803 100644
--- a/drivers/clk/ti/clkctrl.c
+++ b/drivers/clk/ti/clkctrl.c
@@ -622,8 +622,15 @@ static void __init _ti_omap4_clkctrl_setup(struct device_node *node)
 
 		/*
 		 * Create default clkdm name, replace _clkctrl from end of
-		 * node name with _clkdm
+		 * node name with _clkdm. Without the _clkctrl suffix, there
+		 * is no clkdm name.
 		 */
+		if (!strends(provider->clkdm_name, "clkctrl")) {
+			kfree(provider->clkdm_name);
+			provider->clkdm_name = NULL;
+			goto clkdm_found;
+		}
+
 		provider->clkdm_name[strlen(provider->clkdm_name) - 7] = 0;
 	}
 

-- 
2.56.0

