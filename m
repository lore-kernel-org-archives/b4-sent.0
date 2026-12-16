From: Han Gao <gaohan@iscas.ac.cn>
Date: Wed, 16 Dec 2026 21:12:16 +0800
Subject: [PATCH 2/2] clk: sophgo: sg2044: Keep the SPI flash AHB gate
 enabled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-sg2042-sf-gate-v1-2-da9acd6ad1ad@iscas.ac.cn>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797426737; l=1123;
 i=gaohan@iscas.ac.cn; s=20261021; h=from:subject:message-id;
 bh=Z0wBYxwnvg6E3AfmzCB4USiek6X8ud6mJ8V0OJ1RbXg=;
 b=9crxEou0Fece2MAHubz99rtmO1GULpczAb52EIv5qXi2ANpz/d3PFQo+7edDXIw+TvSj0sMTj
 43ckZLqGeleCwN4hKdcWe4REJQ6Yn0mkKwtBD/STTBw/I7eY14IE8AK
X-Developer-Key: i=gaohan@iscas.ac.cn; a=ed25519;
 pk=J8WHEK3filS86QaCaIHDGafqhxKyQ4K7+vFgRirTIiY=
X-Endpoint-Received: by B4 Relay for gaohan@iscas.ac.cn/20261021 with auth_id=1262
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CLK_GATE_AHB_SPIFMC clocks both SPI flash controllers. Firmware can
still use the boot flash after Linux starts, for example for UEFI
runtime variables. If Linux disables the gate, the firmware loses flash
access.

Mark the gate as critical.

Fixes: 41b08610dd26 ("clk: sophgo: Add clock controller support for SG2044 SoC")
Cc: stable@vger.kernel.org
Signed-off-by: Han Gao <gaohan@iscas.ac.cn>
---
 drivers/clk/sophgo/clk-sg2044.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/sophgo/clk-sg2044.c b/drivers/clk/sophgo/clk-sg2044.c
index e98b08db85564f88012f3f12d61be407d5e8cc45..62cb9236d9f577d4a47faeff2e96bfdbc229aa7c 100644
--- a/drivers/clk/sophgo/clk-sg2044.c
+++ b/drivers/clk/sophgo/clk-sg2044.c
@@ -1339,7 +1339,7 @@ static DEFINE_SG2044_GATE(CLK_GATE_APB_SPI, clk_gate_apb_spi,
 
 static DEFINE_SG2044_GATE(CLK_GATE_AHB_SPIFMC, clk_gate_ahb_spifmc,
 			  clk_div_top_axi0_parent,
-			  CLK_SET_RATE_PARENT,
+			  CLK_SET_RATE_PARENT | CLK_IS_CRITICAL,
 			  0x004, 5, 0);
 
 static DEFINE_SG2044_GATE(CLK_GATE_APB_I2C, clk_gate_apb_i2c,

-- 
2.47.3

