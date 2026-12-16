From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 21:12:15 +0800
Subject: [PATCH 1/2] clk: sophgo: sg2042-clkgen: Keep the SPI flash AHB
 gate enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-sf-gate-v1-1-da9acd6ad1ad@iscas.ac.cn>
References: <20261216-sg2042-sf-gate-v1-0-da9acd6ad1ad@iscas.ac.cn>
In-Reply-To: <20261216-sg2042-sf-gate-v1-0-da9acd6ad1ad@iscas.ac.cn>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>
Cc: Chen Wang <unicorn_wang@outlook.com>, linux-clk@vger.kernel.org, 
 sophgo@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Icenowy Zheng <uwu@icenowy.me>, Yao Zi <me@ziyao.cc>, 
 Han Gao <rabenda.cn@gmail.com>, stable@vger.kernel.org, 
 Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797426737; l=1326;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=jh7vMEAXDe9k4FWmLhvGlp94r1kWpExHE2vfjS3eKNY=;
 b=SrIql87TrvlM4jihUM1EYfssL8BNd2wq90j6+GCMnS4XwuP8N0IEoHODTyaXKGDv+CIKHBybw
 4HWtHV+dOchBeKuI/FrAmFWN6lwlYWoypnm+l4NLMqxWmLFLOT8SF8V
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

GATE_CLK_AHB_SF clocks both SPI flash controllers. Firmware can still use
the boot flash after Linux starts, for example for UEFI runtime
variables. If Linux disables the gate, the firmware loses flash access.

Mark the gate as critical.

Fixes: 48cf7e01386e ("clk: sophgo: Add SG2042 clock driver")
Cc: stable@vger.kernel.org
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clk/sophgo/clk-sg2042-clkgen.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/sophgo/clk-sg2042-clkgen.c b/drivers/clk/sophgo/clk-sg2042-clkgen.c
index 6abc2c973c4907463d4422753e340f4927bf655b..4a95a4dfb5a533eb72bc3036ab611ab9fc3ac9be 100644
--- a/drivers/clk/sophgo/clk-sg2042-clkgen.c
+++ b/drivers/clk/sophgo/clk-sg2042-clkgen.c
@@ -743,7 +743,7 @@ static const struct sg2042_gate_clock sg2042_gate_clks_level_2[] = {
 	SG2042_GATE_HW(GATE_CLK_AHB_ROM, "clk_gate_ahb_rom", clk_div_top_axi0,
 		       0, R_CLKENREG0, 8),
 	SG2042_GATE_HW(GATE_CLK_AHB_SF, "clk_gate_ahb_sf", clk_div_top_axi0,
-		       0, R_CLKENREG0, 9),
+		       CLK_IS_CRITICAL, R_CLKENREG0, 9),
 	SG2042_GATE_HW(GATE_CLK_AXI_SRAM, "clk_gate_axi_sram", clk_div_top_axi0,
 		       CLK_IGNORE_UNUSED, R_CLKENREG0, 10),
 	SG2042_GATE_HW(GATE_CLK_APB_TIMER, "clk_gate_apb_timer", clk_div_top_axi0,

-- 
2.47.3

