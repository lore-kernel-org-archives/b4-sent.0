From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Thu, 17 Dec 2026 19:24:00 +0100
Subject: [PATCH RFT v3 11/11] clk: meson: g12a: enable rate setting for
 vid_pll_div
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aml_pll_clock-v3-11-a4a73d5a8d9a@aliel.fr>
References: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
In-Reply-To: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: Lucas Tanure <tanure@linux.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1533;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=klRMxQ4Pw+xxGeVMjHMaIMKh9FH83y6uhVGOyeUhCr8=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7aKxtkPQRo8r15/XP2/r/2XquYjU61DHX0VxX+OWs5cv
 rX1WIJkRykLgxgXg6yYIkv/XMsT7y4fPfN1j3oKzBxWJpAhDFycAjCR/NOMDE/nbb1+Qt2/uMa+
 7suZZRxdQUpTVujqFm6/XvFiYhP3GX6G/5FZ3jU7/S692eCgWzHtXT/Xn91dwsf19x6ou3bmdEC
 hKS8A
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Now that `meson_vid_pll_div_ops` supports rate configuration, switch
`gxbb_vid_pll_div` from read-only to read-write clock operations.

Add the `preset` bitfield definition in `HHI_VID_PLL_CLK_DIV` and drop
`CLK_SET_RATE_PARENT` so the video PLL divider can adjust its ratio
independently of its parent clock.

Add CLK_OPS_PARENT_ENABLE and CLK_SET_RATE_GATE to make sure vid_pll is
disabled and its "hdmi_pll" parent is enabled.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/clk/meson/g12a.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/meson/g12a.c b/drivers/clk/meson/g12a.c
index 9eb1fdb35b65..841199981acd 100644
--- a/drivers/clk/meson/g12a.c
+++ b/drivers/clk/meson/g12a.c
@@ -2906,6 +2906,11 @@ static struct clk_regmap g12a_vid_pll_div = {
 			.shift   = 0,
 			.width   = 15,
 		},
+		.preset = {
+			.reg_off = HHI_VID_PLL_CLK_DIV,
+			.shift   = 15,
+			.width   = 1,
+		},
 		.sel = {
 			.reg_off = HHI_VID_PLL_CLK_DIV,
 			.shift   = 16,
@@ -2914,10 +2919,11 @@ static struct clk_regmap g12a_vid_pll_div = {
 	},
 	.hw.init = &(struct clk_init_data) {
 		.name = "vid_pll_div",
-		.ops = &meson_vid_pll_div_ro_ops,
+		.ops = &meson_vid_pll_div_ops,
 		.parent_hws = (const struct clk_hw *[]) { &g12a_hdmi_pll.hw },
 		.num_parents = 1,
-		.flags = CLK_SET_RATE_PARENT | CLK_GET_RATE_NOCACHE,
+		.flags = CLK_GET_RATE_NOCACHE | CLK_OPS_PARENT_ENABLE |
+			 CLK_SET_RATE_GATE,
 	},
 };
 

-- 
2.56.1

