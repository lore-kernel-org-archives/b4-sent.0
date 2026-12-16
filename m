From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 20:45:41 +0800
Subject: [PATCH 08/12] clk: sophgo: sg2042: Keep the APB timer clocks
 enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-pisces-v1-8-f0466c2bda53@iscas.ac.cn>
References: <20261216-sg2042-pisces-v1-0-f0466c2bda53@iscas.ac.cn>
In-Reply-To: <20261216-sg2042-pisces-v1-0-f0466c2bda53@iscas.ac.cn>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen Wang <chen.wang@linux.dev>, 
 Inochi Amaoto <inochiama@gmail.com>, Chao Wei <chao.wei@sophgo.com>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, 
 Thomas Gleixner <tglx@kernel.org>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>, Richard Cochran <richardcochran@gmail.com>
Cc: Chen Wang <unicorn_wang@outlook.com>, devicetree@vger.kernel.org, 
 sophgo@lists.linux.dev, linux-kernel@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-riscv@lists.infradead.org, Icenowy Zheng <uwu@icenowy.me>, 
 Yao Zi <me@ziyao.cc>, Han Gao <rabenda.cn@gmail.com>, 
 netdev@vger.kernel.org, Han Gao <gaohan@iscas.ac.cn>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425350; l=2028;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=/O/ieu0lH9yDaMck98huy9MvmdII+5w9HHFwquEPjEQ=;
 b=Ip9GfdCboQaSHhwHvRZ5eLjFujvzZTMYVFjOF683IgjjLsWzr1HCrtDLhLFcdScRGdKmMI9w3
 NsiPdJFOxR8DEWqq7QMuCENbJPvpZvbNiXNPdkcG0v7g2aFtaE9THcH
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Firmware can use TIMER3 of the DesignWare APB timer as its time source.
On a dual-socket SG2042 system, it provides the TIME CSR for the harts
of both sockets. Linux has no user of TIMER3, so it turns off the timer
clock and possibly the APB clock of the timer block as unused.

Mark both clocks critical.

Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clk/sophgo/clk-sg2042-clkgen.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/sophgo/clk-sg2042-clkgen.c b/drivers/clk/sophgo/clk-sg2042-clkgen.c
index b63afd6236f41ccb742082fb544e9c977c7b3535..67583f321d75ca352bd5178ff9163df06d48c8d5 100644
--- a/drivers/clk/sophgo/clk-sg2042-clkgen.c
+++ b/drivers/clk/sophgo/clk-sg2042-clkgen.c
@@ -710,8 +710,9 @@ static const struct sg2042_gate_clock sg2042_gate_clks_level_2[] = {
 		       CLK_SET_RATE_PARENT, R_CLKENREG0, 12),
 	SG2042_GATE_HW(GATE_CLK_TIMER2, "clk_gate_timer2", clk_div_timer2,
 		       CLK_SET_RATE_PARENT, R_CLKENREG0, 13),
+	/* Firmware can use TIMER3 as its time source. */
 	SG2042_GATE_HW(GATE_CLK_TIMER3, "clk_gate_timer3", clk_div_timer3,
-		       CLK_SET_RATE_PARENT, R_CLKENREG0, 14),
+		       CLK_SET_RATE_PARENT | CLK_IS_CRITICAL, R_CLKENREG0, 14),
 	SG2042_GATE_HW(GATE_CLK_TIMER4, "clk_gate_timer4", clk_div_timer4,
 		       CLK_SET_RATE_PARENT, R_CLKENREG0, 15),
 	SG2042_GATE_HW(GATE_CLK_TIMER5, "clk_gate_timer5", clk_div_timer5,
@@ -750,7 +751,7 @@ static const struct sg2042_gate_clock sg2042_gate_clks_level_2[] = {
 	SG2042_GATE_HW(GATE_CLK_AXI_SRAM, "clk_gate_axi_sram", clk_div_top_axi0,
 		       CLK_IGNORE_UNUSED, R_CLKENREG0, 10),
 	SG2042_GATE_HW(GATE_CLK_APB_TIMER, "clk_gate_apb_timer", clk_div_top_axi0,
-		       CLK_IGNORE_UNUSED, R_CLKENREG0, 11),
+		       CLK_IS_CRITICAL, R_CLKENREG0, 11),
 	SG2042_GATE_HW(GATE_CLK_APB_EFUSE, "clk_gate_apb_efuse", clk_div_top_axi0,
 		       0, R_CLKENREG0, 21),
 	SG2042_GATE_HW(GATE_CLK_APB_GPIO, "clk_gate_apb_gpio", clk_div_top_axi0,

-- 
2.47.3

