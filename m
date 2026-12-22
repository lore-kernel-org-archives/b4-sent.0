From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 22 Dec 2026 21:50:24 +0100
Subject: [PATCH RFT v4 12/13] clk: meson: gxbb: allow reparenting of the
 CTS and HDMI TX muxes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-aml_pll_clock-v4-12-ea35e7707803@aliel.fr>
References: <20261222-aml_pll_clock-v4-0-ea35e7707803@aliel.fr>
In-Reply-To: <20261222-aml_pll_clock-v4-0-ea35e7707803@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: Lucas Tanure <tanure@linux.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1209;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=J4444Y/q1PQ1JZCbx7TZj8RATeVp6sakQVnVk4Je2TY=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bWo92xjuIH55V4Xavs8TopuDWvZ49tBteLZdM1dnwWL
 it+V5XeUcrCIMbFICumyNI/1/LEu8tHz3zdo54CM4eVCWQIAxenAEyE2ZyRYfPtXyWnXi3ffKrj
 wde3ksGNt+J2KX0R/qakf6hpz+elP9sYGfo/p21Qnl6c4NEeMi+CfzWPJOuxX4vCX7GGBM6ZbKa
 axQwA
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CLK_SET_RATE_NO_REPARENT prevents the CTS and HDMI TX muxes from
selecting another parent on a rate request, so the display driver
cannot get the divider it needs through clk_set_rate().

Drop the flag to let the clock framework select the parent whose rate
best matches the request.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/clk/meson/gxbb.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/meson/gxbb.c b/drivers/clk/meson/gxbb.c
index 09850160d7a5..4301c2a23365 100644
--- a/drivers/clk/meson/gxbb.c
+++ b/drivers/clk/meson/gxbb.c
@@ -2491,7 +2491,7 @@ static struct clk_regmap gxbb_cts_encp_sel = {
 		.ops = &clk_regmap_mux_ops,
 		.parent_hws = gxbb_cts_parents,
 		.num_parents = ARRAY_SIZE(gxbb_cts_parents),
-		.flags = CLK_SET_RATE_NO_REPARENT | CLK_GET_RATE_NOCACHE,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 
@@ -2592,7 +2592,7 @@ static struct clk_regmap gxbb_hdmi_tx_sel = {
 		 */
 		.parent_hws = gxbb_hdmi_tx_parents,
 		.num_parents = ARRAY_SIZE(gxbb_hdmi_tx_parents),
-		.flags = CLK_SET_RATE_NO_REPARENT | CLK_GET_RATE_NOCACHE,
+		.flags = CLK_GET_RATE_NOCACHE,
 	},
 };
 

-- 
2.56.1

