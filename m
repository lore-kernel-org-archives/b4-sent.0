From: Liu Yufei <lyf98405@gmail.com>
Date: Sat, 02 Jan 2027 10:06:33 +0800
Subject: [PATCH 2/4] dt-bindings: clock: hisilicon: Add Hi3516CV610 CRG
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-hi3516cv610-soc-v1-2-266fddf12163@gmail.com>
References: <20270102-b4-hi3516cv610-soc-v1-0-266fddf12163@gmail.com>
In-Reply-To: <20270102-b4-hi3516cv610-soc-v1-0-266fddf12163@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Wei Xu <xuwei5@hisilicon.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Liu Yufei <lyf98405@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798855591; l=5414;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=H0iSlxAQZqMoHx03UKwt19WXQw0CgMecMz048QmDvEY=;
 b=mnpqRykT4D8z2cr9eFuticuIn9lh79cs2BDCbca7R3PJjbGUFXr2dMBWx6dtvgCeZVGNjEkPb
 JzTqWE2GsPuBwmyBoG/eqbf62Vt4KlWts+qjQlvZlCGH4dDl0cSnh8/
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add Devicetree binding schema and clock/reset ID definitions for the
HiSilicon Hi3516CV610 Clock and Reset Generator (CRG).

Signed-off-by: Liu Yufei <lyf98405@gmail.com>
---
Supersedes [PATCH v2 1/2] from the standalone clock series:
https://lore.kernel.org/all/20261217-b4-hi3516cv610-clk-v2-0-f51053c3d8b1@gmail.com/

Changes since standalone clk v2:
- Drop the osc24m fixed-clock provider node and redundant soc wrapper
  from the example (Conor Dooley, sashiko-bot).
- Order #clock-cells before clocks in properties, required, and example
  to satisfy dt-check-style --mode=strict.
---
 .../clock/hisilicon,hi3516cv610-clock.yaml         | 54 ++++++++++++++
 include/dt-bindings/clock/hi3516cv610-clock.h      | 84 ++++++++++++++++++++++
 2 files changed, 138 insertions(+)

diff --git a/Documentation/devicetree/bindings/clock/hisilicon,hi3516cv610-clock.yaml b/Documentation/devicetree/bindings/clock/hisilicon,hi3516cv610-clock.yaml
new file mode 100644
index 000000000..f3d16003a
--- /dev/null
+++ b/Documentation/devicetree/bindings/clock/hisilicon,hi3516cv610-clock.yaml
@@ -0,0 +1,54 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/clock/hisilicon,hi3516cv610-clock.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: HiSilicon Hi3516CV610 Clock and Reset Generator (CRG)
+
+maintainers:
+  - Liu Yufei <lyf98405@gmail.com>
+
+description: |
+  The HiSilicon Hi3516CV610 Clock and Reset Generator (CRG) provides clock
+  muxing, gating, and software reset control for the SoC peripherals.
+
+  See also:
+    dt-bindings/clock/hi3516cv610-clock.h
+
+properties:
+  compatible:
+    const: hisilicon,hi3516cv610-clock
+
+  reg:
+    maxItems: 1
+
+  '#clock-cells':
+    const: 1
+
+  clocks:
+    maxItems: 1
+    description: External 24 MHz reference oscillator
+
+  '#reset-cells':
+    const: 1
+
+required:
+  - compatible
+  - reg
+  - '#clock-cells'
+  - clocks
+  - '#reset-cells'
+
+additionalProperties: false
+
+examples:
+  - |
+    clock-controller@11010000 {
+        compatible = "hisilicon,hi3516cv610-clock";
+        reg = <0x11010000 0x5000>;
+        #clock-cells = <1>;
+        clocks = <&osc24m>;
+        #reset-cells = <1>;
+    };
+...
diff --git a/include/dt-bindings/clock/hi3516cv610-clock.h b/include/dt-bindings/clock/hi3516cv610-clock.h
new file mode 100644
index 000000000..f88a5906e
--- /dev/null
+++ b/include/dt-bindings/clock/hi3516cv610-clock.h
@@ -0,0 +1,84 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Liu Yufei <lyf98405@gmail.com>
+ */
+
+#ifndef __DT_BINDINGS_CLOCK_HI3516CV610_H
+#define __DT_BINDINGS_CLOCK_HI3516CV610_H
+
+/* Mux clocks */
+#define HI3516CV610_CPU_MUX		0
+#define HI3516CV610_FMC_MUX		1
+#define HI3516CV610_MMC0_MUX		2
+#define HI3516CV610_MMC1_MUX		3
+#define HI3516CV610_UART0_MUX		4
+#define HI3516CV610_UART1_MUX		5
+#define HI3516CV610_UART2_MUX		6
+#define HI3516CV610_I2C0_MUX		7
+#define HI3516CV610_I2C1_MUX		8
+#define HI3516CV610_I2C2_MUX		9
+#define HI3516CV610_ETH_MUX		10
+#define HI3516CV610_PWM1_MUX		11
+
+/* Gate clocks */
+#define HI3516CV610_FMC_CLK		12
+#define HI3516CV610_MMC0_CLK		13
+#define HI3516CV610_MMC0_HCLK		14
+#define HI3516CV610_MMC1_CLK		15
+#define HI3516CV610_MMC1_HCLK		16
+#define HI3516CV610_UART0_CLK		17
+#define HI3516CV610_UART1_CLK		18
+#define HI3516CV610_UART2_CLK		19
+#define HI3516CV610_SPI0_CLK		20
+#define HI3516CV610_SPI1_CLK		21
+#define HI3516CV610_I2C0_CLK		22
+#define HI3516CV610_I2C1_CLK		23
+#define HI3516CV610_I2C2_CLK		24
+#define HI3516CV610_ETH0_CLK		25
+#define HI3516CV610_FEPHY_CLK		26
+#define HI3516CV610_EDMAC_AXICLK	27
+#define HI3516CV610_EDMAC_APBCLK	28
+#define HI3516CV610_GPIO0_CLK		29
+#define HI3516CV610_GPIO1_CLK		30
+#define HI3516CV610_GPIO2_CLK		31
+#define HI3516CV610_GPIO3_CLK		32
+#define HI3516CV610_GPIO4_CLK		33
+#define HI3516CV610_GPIO5_CLK		34
+#define HI3516CV610_GPIO6_CLK		35
+#define HI3516CV610_GPIO7_CLK		36
+#define HI3516CV610_GPIO8_CLK		37
+#define HI3516CV610_GPIO9_CLK		38
+#define HI3516CV610_GPIO10_CLK		39
+#define HI3516CV610_LSADC_CLK		40
+#define HI3516CV610_PWM1_CLK		41
+#define HI3516CV610_TIMER01_APBCLK	42
+#define HI3516CV610_TIMER01_CLK		43
+#define HI3516CV610_TIMER23_APBCLK	44
+#define HI3516CV610_TIMER23_CLK		45
+
+/* Resets */
+#define HI3516CV610_RST_CPU0_CORE	0
+#define HI3516CV610_RST_CPU1_CORE	1
+#define HI3516CV610_RST_EDMAC		2
+#define HI3516CV610_RST_MMC0_CRG	3
+#define HI3516CV610_RST_MMC0_DLL	4
+#define HI3516CV610_RST_MMC0_SAMPLE	5
+#define HI3516CV610_RST_MMC0_CARD	6
+#define HI3516CV610_RST_MMC1_CRG	7
+#define HI3516CV610_RST_MMC1_DLL	8
+#define HI3516CV610_RST_MMC1_SAMPLE	9
+#define HI3516CV610_RST_MMC1_CARD	10
+#define HI3516CV610_RST_ETH0		11
+#define HI3516CV610_RST_FEPHY		12
+#define HI3516CV610_RST_UART0		13
+#define HI3516CV610_RST_UART1		14
+#define HI3516CV610_RST_UART2		15
+#define HI3516CV610_RST_I2C0		16
+#define HI3516CV610_RST_I2C1		17
+#define HI3516CV610_RST_I2C2		18
+#define HI3516CV610_RST_SPI0		19
+#define HI3516CV610_RST_SPI1		20
+#define HI3516CV610_RST_PWM1		21
+#define HI3516CV610_RST_LSADC		22
+
+#endif /* __DT_BINDINGS_CLOCK_HI3516CV610_H */

-- 
2.53.0

