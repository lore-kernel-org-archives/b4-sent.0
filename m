From: Liu Yufei <lyf98405@gmail.com>
Subject: [PATCH v2 0/2] clk: hisilicon: Add Hi3516CV610 CRG driver
Date: Thu, 17 Dec 2026 22:00:00 +0800
Message-Id: <20261217-b4-hi3516cv610-clk-v2-0-f51053c3d8b1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAODqI2sC/32Nyw6CMBBFf4XM2jGdlpeu/A/Doq0FRnmYFhsN4
 d8F3Ls8ybnnzhCcZxfgnMzgXeTA47CCPCRgWz00Dvm2Mkghc5KUokmxZZVRbmNOAm33QJvqk6b
 SybpUsA6f3tX83qPX6sfhZe7OTltpM1oO0+g/+2ukzft7EAkFClXUhc4KY4y6NL3m7mjHHqplW
 b6ETWXOxgAAAA==
X-Change-ID: 20261214-b4-hi3516cv610-clk-c4a9a18e2f83
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Liu Yufei <lyf98405@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797516001; l=2059;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=FvRl4lsXvwXw1ZKv3sTzewVcsKaVzTPUv9X9v0OHz/E=;
 b=BBGRACKQY1O37Iv4dREjLMS6zy17H/bHwYg7JiT0K0Y6F0EdIEJCh+H/epZ3qk6lymKcLfvWM
 QQyvW6MYeF3Bb32Nw/zNID5FCAP253rOmoCEgnMcM6m5h1w0XUmTlIa
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the Devicetree bindings and Clock and Reset Generator
(CRG) driver for the HiSilicon Hi3516CV610 SoC.

Patch 1 adds the CRG Devicetree binding schema and clock/reset IDs.
Patch 2 implements the Hi3516CV610 CRG clock and reset controller driver.

Tested on a HiSilicon Hi3516CV610 DEMB board: booted Linux 7.3 into an
initramfs shell over PL011 ttyAMA0 wired to the CRG clock, and verified
the clock tree via /sys/kernel/debug/clk/clk_summary (CPU at 950 MHz,
UART0 at 24 MHz).

Public TRM: https://gitcode.com/HiSpark/Hi3516CV610

Signed-off-by: Liu Yufei <lyf98405@gmail.com>
---
Changes in v2:
- Drop redundant "bindings" from Patch 1 subject.
- Select COMMON_CLK_HISI in Kconfig so COMPILE_TEST builds include the driver.
- Decouple mmc0_hclk and mmc1_hclk from mmc0_mux/mmc1_mux (no parent, flags 0).
- Replace mutable static clk_hw structs with const descriptor tables using
  devm_clk_hw_register_mux_parent_hws() / devm_clk_hw_register_gate_parent_hw(),
  and set suppress_bind_attrs = true.
- Require external 24 MHz reference clock (osc24m) in DT binding and wire PLLs
  and 24 MHz mux inputs via clk_parent_data.
- Align mmc0/1_mux parent rates and timer01/23 clock names/parents with the TRM,
  and drop redundant CLK_SET_RATE_PARENT flags.
- Link to v1: https://patch.msgid.link/20261214-b4-hi3516cv610-clk-v1-0-037f7a57bbb3@gmail.com

---
Liu Yufei (2):
      dt-bindings: clock: hisilicon: Add Hi3516CV610 CRG
      clk: hisilicon: Add Hi3516CV610 CRG driver

 .../clock/hisilicon,hi3516cv610-clock.yaml         |  65 +++
 drivers/clk/hisilicon/Kconfig                      |  12 +
 drivers/clk/hisilicon/Makefile                     |   1 +
 drivers/clk/hisilicon/clk-hi3516cv610.c            | 458 +++++++++++++++++++++
 include/dt-bindings/clock/hi3516cv610-clock.h      |  84 ++++
 5 files changed, 620 insertions(+)
---
base-commit: c03c1a14507dfaf8b856c2608f9ac216021fc222
change-id: 20261214-b4-hi3516cv610-clk-c4a9a18e2f83

Best regards,
--  
Liu Yufei <lyf98405@gmail.com>

