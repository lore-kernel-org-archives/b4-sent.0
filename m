From: Peng Shun <pengshun2007@gmail.com>
Date: Mon, 21 Dec 2026 16:35:02 +0800
Subject: [PATCH v2 3/3] riscv: dts: spacemit: k3: Describe the five AP CAN
 controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-k3-flexcan-v2-3-1fbf9acd43e6@gmail.com>
References: <20261221-k3-flexcan-v2-0-1fbf9acd43e6@gmail.com>
In-Reply-To: <20261221-k3-flexcan-v2-0-1fbf9acd43e6@gmail.com>
To: Marc Kleine-Budde <mkl@pengutronix.de>, Yixun Lan <dlan@kernel.org>
Cc: Vincent Mailhol <mailhol@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Troy Mitchell <troy.mitchell@linux.spacemit.com>, 
 Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 linux-can@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org, 
 spacemit@lists.linux.dev, Liu Changjie <liucj1228@outlook.com>, 
 Peng Shun <pengshun2007@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797842107; l=3148;
 i=pengshun2007@gmail.com; h=from:subject:message-id;
 bh=sAQOVIGzVygmlwKBmV153Kw4qJvXlVj86SjDJ7xzjxI=;
 b=dettYO7NOc3gsX3wvTowE1ZJVwTj9Jlr8GYzQHTob5DJRQpZSuqzr7Ez6phdIbAFGfniumJ5E
 gp1+pJdtfamBzNebtjEpkmg7o5caF090VwUG5xV1s1v+WQ278enQpHy
X-Developer-Key: i=pengshun2007@gmail.com; a=ed25519;
 pk=PcxB1P611n3ND8UiPiuKGNas9VBq2nchxephyca3YYk=
X-Endpoint-Received: by B4 Relay for pengshun2007@gmail.com/default with auth_id=1927
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the five FlexCAN controllers in the application processor
domain. Each has a 16 KiB register window, an APB bus clock, a
functional clock and an APBC reset.

Select protocol clock source 0 as in the vendor device tree. The
driver defaults to source 1 if the property is absent. Leave the
functional clock rate unchanged and use the INT0 interrupt for
each controller, matching the vendor configuration.

Keep the nodes disabled so boards can enable the controllers they
route to a transceiver.

Signed-off-by: Peng Shun <pengshun2007@gmail.com>
---
 arch/riscv/boot/dts/spacemit/k3.dtsi | 60 ++++++++++++++++++++++++++++++++++++
 1 file changed, 60 insertions(+)

diff --git a/arch/riscv/boot/dts/spacemit/k3.dtsi b/arch/riscv/boot/dts/spacemit/k3.dtsi
index e89d2cc5ca8c..716c7515d777 100644
--- a/arch/riscv/boot/dts/spacemit/k3.dtsi
+++ b/arch/riscv/boot/dts/spacemit/k3.dtsi
@@ -1276,6 +1276,66 @@
 			status = "disabled";
 		};
 
+		can0: can@d4028000 {
+			compatible = "spacemit,k3-flexcan", "spacemit,k1-flexcan";
+			reg = <0x0 0xd4028000 0x0 0x4000>;
+			clocks = <&syscon_apbc CLK_APBC_CAN0_BUS>,
+				 <&syscon_apbc CLK_APBC_CAN0>;
+			clock-names = "ipg", "per";
+			resets = <&syscon_apbc RESET_APBC_CAN0>;
+			interrupts = <161 IRQ_TYPE_LEVEL_HIGH>;
+			fsl,clk-source = /bits/ 8 <0>;
+			status = "disabled";
+		};
+
+		can1: can@d402c000 {
+			compatible = "spacemit,k3-flexcan", "spacemit,k1-flexcan";
+			reg = <0x0 0xd402c000 0x0 0x4000>;
+			clocks = <&syscon_apbc CLK_APBC_CAN1_BUS>,
+				 <&syscon_apbc CLK_APBC_CAN1>;
+			clock-names = "ipg", "per";
+			resets = <&syscon_apbc RESET_APBC_CAN1>;
+			interrupts = <163 IRQ_TYPE_LEVEL_HIGH>;
+			fsl,clk-source = /bits/ 8 <0>;
+			status = "disabled";
+		};
+
+		can2: can@d4034000 {
+			compatible = "spacemit,k3-flexcan", "spacemit,k1-flexcan";
+			reg = <0x0 0xd4034000 0x0 0x4000>;
+			clocks = <&syscon_apbc CLK_APBC_CAN2_BUS>,
+				 <&syscon_apbc CLK_APBC_CAN2>;
+			clock-names = "ipg", "per";
+			resets = <&syscon_apbc RESET_APBC_CAN2>;
+			interrupts = <165 IRQ_TYPE_LEVEL_HIGH>;
+			fsl,clk-source = /bits/ 8 <0>;
+			status = "disabled";
+		};
+
+		can3: can@d4038000 {
+			compatible = "spacemit,k3-flexcan", "spacemit,k1-flexcan";
+			reg = <0x0 0xd4038000 0x0 0x4000>;
+			clocks = <&syscon_apbc CLK_APBC_CAN3_BUS>,
+				 <&syscon_apbc CLK_APBC_CAN3>;
+			clock-names = "ipg", "per";
+			resets = <&syscon_apbc RESET_APBC_CAN3>;
+			interrupts = <167 IRQ_TYPE_LEVEL_HIGH>;
+			fsl,clk-source = /bits/ 8 <0>;
+			status = "disabled";
+		};
+
+		can4: can@d403c000 {
+			compatible = "spacemit,k3-flexcan", "spacemit,k1-flexcan";
+			reg = <0x0 0xd403c000 0x0 0x4000>;
+			clocks = <&syscon_apbc CLK_APBC_CAN4_BUS>,
+				 <&syscon_apbc CLK_APBC_CAN4>;
+			clock-names = "ipg", "per";
+			resets = <&syscon_apbc RESET_APBC_CAN4>;
+			interrupts = <169 IRQ_TYPE_LEVEL_HIGH>;
+			fsl,clk-source = /bits/ 8 <0>;
+			status = "disabled";
+		};
+
 		spi0: spi@d4040000 {
 			compatible = "spacemit,k3-spi", "spacemit,k1-spi";
 			reg = <0x0 0xd4040000 0x0 0x30>;

-- 
2.56.1

