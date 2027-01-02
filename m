From: Liu Yufei <lyf98405@gmail.com>
Date: Sat, 02 Jan 2027 10:06:35 +0800
Subject: [PATCH 4/4] ARM: dts: hisilicon: Add Hi3516CV610 SoC and DEMB
 board
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-b4-hi3516cv610-soc-v1-4-266fddf12163@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798855591; l=4646;
 i=lyf98405@gmail.com; s=20261028; h=from:subject:message-id;
 bh=rniM9PZHbMleNmpUw2+QgVt2AcH3eiMdB6KIuhddytw=;
 b=YK8/bxXeygb4zS0t+DBMHZ+9vjZG5NKKZaMFDZGDHtIVCl5i3h6QaQqwkWivVSWKkbSCqPqby
 ZI4fRRIHZn3CXELHyIDiP05wLd1yyjjpjn0tEBLud57wGbV3k7/K0U0
X-Developer-Key: i=lyf98405@gmail.com; a=ed25519;
 pk=lc+pS6pGKgsSIrWd9Plh5gs4dnZRQT6qkyv+hvAy7hs=
X-Endpoint-Received: by B4 Relay for lyf98405@gmail.com/20261028 with auth_id=1873
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add initial minimal Device Tree support for the HiSilicon Hi3516CV610
SoC and DEMB evaluation board, including CPU0, GIC, ARM architected
timer, CRG clock/reset controller, pinmux, and PL011 UART0 console.

Only CPU0 is enabled initially; SMP bring-up for CPU1 requires dedicated
smp_ops and will be added in a follow-up series.

The vendor U-Boot does not program CNTFRQ (booting without an explicit
frequency fails with "arch_timer: frequency not available"), so
clock-frequency = <24000000> is required in the architected timer node.

Signed-off-by: Liu Yufei <lyf98405@gmail.com>
---
 arch/arm/boot/dts/hisilicon/Makefile             |  1 +
 arch/arm/boot/dts/hisilicon/hi3516cv610-demb.dts | 30 ++++++++
 arch/arm/boot/dts/hisilicon/hi3516cv610.dtsi     | 90 ++++++++++++++++++++++++
 3 files changed, 121 insertions(+)

diff --git a/arch/arm/boot/dts/hisilicon/Makefile b/arch/arm/boot/dts/hisilicon/Makefile
index 5ce0512c0..a65290e32 100644
--- a/arch/arm/boot/dts/hisilicon/Makefile
+++ b/arch/arm/boot/dts/hisilicon/Makefile
@@ -6,6 +6,7 @@ dtb-$(CONFIG_ARCH_HIP01) += \
 dtb-$(CONFIG_ARCH_HIP04) += \
 	hip04-d01.dtb
 dtb-$(CONFIG_ARCH_HISI) += \
+	hi3516cv610-demb.dtb \
 	hi3519-demb.dtb
 dtb-$(CONFIG_ARCH_HIX5HD2) += \
 	hisi-x5hd2-dkb.dtb
diff --git a/arch/arm/boot/dts/hisilicon/hi3516cv610-demb.dts b/arch/arm/boot/dts/hisilicon/hi3516cv610-demb.dts
new file mode 100644
index 000000000..f1ce4ddf1
--- /dev/null
+++ b/arch/arm/boot/dts/hisilicon/hi3516cv610-demb.dts
@@ -0,0 +1,30 @@
+// SPDX-License-Identifier: (GPL-2.0-or-later OR MIT)
+/*
+ * Device Tree for HiSilicon Hi3516CV610 DEMB Board
+ */
+
+/dts-v1/;
+
+#include "hi3516cv610.dtsi"
+
+/ {
+	model = "HiSilicon Hi3516CV610 DEMB Board";
+	compatible = "hisilicon,hi3516cv610-demb", "hisilicon,hi3516cv610";
+
+	aliases {
+		serial0 = &uart0;
+	};
+
+	chosen {
+		stdout-path = "serial0:115200n8";
+	};
+
+	memory@40000000 {
+		device_type = "memory";
+		reg = <0x40000000 0x08000000>;
+	};
+};
+
+&uart0 {
+	status = "okay";
+};
diff --git a/arch/arm/boot/dts/hisilicon/hi3516cv610.dtsi b/arch/arm/boot/dts/hisilicon/hi3516cv610.dtsi
new file mode 100644
index 000000000..54611d8cf
--- /dev/null
+++ b/arch/arm/boot/dts/hisilicon/hi3516cv610.dtsi
@@ -0,0 +1,90 @@
+// SPDX-License-Identifier: (GPL-2.0-or-later OR MIT)
+/*
+ * Device Tree Include for HiSilicon Hi3516CV610 SoC
+ */
+
+#include <dt-bindings/clock/hi3516cv610-clock.h>
+#include <dt-bindings/interrupt-controller/arm-gic.h>
+
+/ {
+	#address-cells = <1>;
+	#size-cells = <1>;
+	interrupt-parent = <&gic>;
+
+	osc24m: clock-24m {
+		compatible = "fixed-clock";
+		#clock-cells = <0>;
+		clock-frequency = <24000000>;
+	};
+
+	cpus {
+		#address-cells = <1>;
+		#size-cells = <0>;
+
+		cpu@0 {
+			device_type = "cpu";
+			compatible = "arm,cortex-a7";
+			reg = <0>;
+			clocks = <&crg HI3516CV610_CPU_MUX>;
+		};
+	};
+
+	soc {
+		compatible = "simple-bus";
+		#address-cells = <1>;
+		#size-cells = <1>;
+		ranges;
+
+		crg: clock-controller@11010000 {
+			compatible = "hisilicon,hi3516cv610-clock";
+			reg = <0x11010000 0x5000>;
+			#clock-cells = <1>;
+			clocks = <&osc24m>;
+			#reset-cells = <1>;
+		};
+
+		uart0: serial@11040000 {
+			compatible = "arm,pl011", "arm,primecell";
+			reg = <0x11040000 0x1000>;
+			clocks = <&crg HI3516CV610_UART0_CLK>,
+				 <&crg HI3516CV610_UART0_CLK>;
+			clock-names = "uartclk", "apb_pclk";
+			interrupts = <GIC_SPI 10 IRQ_TYPE_LEVEL_HIGH>;
+			pinctrl-0 = <&uart0_pins>;
+			pinctrl-names = "default";
+			status = "disabled";
+		};
+
+		pmx1: pinmux@11130000 {
+			compatible = "pinconf-single";
+			reg = <0x11130000 0x6c>;
+			#pinctrl-cells = <1>;
+			pinctrl-single,function-mask = <0x0000000f>;
+			pinctrl-single,register-width = <32>;
+
+			uart0_pins: uart0-pins {
+				pinctrl-single,pins =
+					<0x58 0x1>, /* UART0_RXD */
+					<0x5c 0x1>; /* UART0_TXD */
+			};
+		};
+
+		gic: interrupt-controller@12401000 {
+			compatible = "arm,cortex-a7-gic";
+			reg = <0x12401000 0x1000>,
+			      <0x12402000 0x2000>;
+			#interrupt-cells = <3>;
+			interrupt-controller;
+		};
+	};
+
+	timer {
+		compatible = "arm,armv7-timer";
+		always-on;
+		clock-frequency = <24000000>;
+		interrupts = <GIC_PPI 13 (GIC_CPU_MASK_SIMPLE(1) | IRQ_TYPE_LEVEL_LOW)>,
+			     <GIC_PPI 14 (GIC_CPU_MASK_SIMPLE(1) | IRQ_TYPE_LEVEL_LOW)>,
+			     <GIC_PPI 11 (GIC_CPU_MASK_SIMPLE(1) | IRQ_TYPE_LEVEL_LOW)>,
+			     <GIC_PPI 10 (GIC_CPU_MASK_SIMPLE(1) | IRQ_TYPE_LEVEL_LOW)>;
+	};
+};

-- 
2.53.0

