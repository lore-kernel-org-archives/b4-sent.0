From: Ricardo Pardini <ricardo@pardini.net>
Date: Sun, 06 Dec 2026 18:38:06 +0100
Subject: [PATCH 4/4] arm64: dts: rockchip: Add Mixtile Blade 3 U.2 PCIe
 endpoint overlay
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rk3588-mixtile-blade3-v1-4-49e5e73f3968@pardini.net>
References: <20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net>
In-Reply-To: <20261206-rk3588-mixtile-blade3-v1-0-49e5e73f3968@pardini.net>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Ricardo Pardini <ricardo@pardini.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4434; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=ZseBKSRDS/ij38M0wZmHouACJ96WCl/NAPrTFuQV9Fo=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrFZ2MQ0zFxNKeTlcja4YihgpZJJLuBYWGNE1iZ
 bhPMTjoQ36JATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCaxWdjAAKCRA7Xj/jnsft
 6TJhCACkEjwxvEmcMyzCeMvAsQrJ1t4UA3CIVKMavB6uKg+UE5MslkHi8ZtNmj3nfk+2HZtGKQ+
 +RKRUvzw2oy1Fv2KauX9f39tUYTNlYHeJLNLImapc6RP+gS9h+vqYmf8pZQqGaXTuUCg3a6NVIb
 PY7wOXi8BuwUZbupXSnF3ySpB+FGScRRoOMqbbeycG6++Qowwgu3GC+QHo61GI2tfqeiMLbje2p
 SQioG50gdKIwI/oXyn0F5KNUlL+AOFwrrteM8CAXOk9yAiKVc20yCL5fnRuys4aFwpzoBqr4F2k
 3vShc1OewY7uOX/exJMsTIb1RiH4DaT09E98hUs9VUvLdTXL
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Blade 3 U.2 connector carries the RK3588 PCIe 3.0 x4 lanes. The
Mixtile U.2 breakout board splits them into two x2 ports on SFF-8643
connectors: J2 (PHY lanes 0/1) and J3 (lanes 2/3). With a cable from
one board's J2 to another board's J3, two Blade 3 can be linked.

Add an overlay for that setup, loaded on both boards: the PCIe3_4L
Dual Mode controller, the only one with endpoint mode, runs as a x2
endpoint on J2, and the PCIe3_2L controller as a x2 root complex on
J3. The board whose J2 holds the cable is the endpoint. PERST# for J3
is on GPIO4_B4, CLKREQ# on the U.2 connector, which the breakout board
uses as PORT1_RESET.

As in the ROCK 5B endpoint overlay, each board uses its own reference
clock (SRNS) and the PCIe SMMU is disabled.

Mixtile's U.2 documentation labels the two ports the other way round;
the board (pages 12 and 18) and breakout schematics agree with this
overlay.

Tested Gen3 x2 with pci-epf-test between two Blade 3.

Link: https://damwold5pt25n.cloudfront.net/blade3/file/Schematic_Blade_3_v1.2.0.pdf
Link: https://downloads.mixtile.com/blade3/file/BLADE3_U2_Breakout_Board_Schematic_V110.pdf
Signed-off-by: Ricardo Pardini <ricardo@pardini.net>
---
 arch/arm64/boot/dts/rockchip/Makefile              |  5 ++
 .../rockchip/rk3588-mixtile-blade3-u2-pcie-ep.dtso | 56 ++++++++++++++++++++++
 2 files changed, 61 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/Makefile b/arch/arm64/boot/dts/rockchip/Makefile
index a9ba38d8ff42..82e1e689d2a8 100644
--- a/arch/arm64/boot/dts/rockchip/Makefile
+++ b/arch/arm64/boot/dts/rockchip/Makefile
@@ -207,6 +207,7 @@ dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-jaguar-ethernet-switch.dtbo
 dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-jaguar-pre-ict-tester.dtbo
 dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-lubancat-5io.dtb
 dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-mixtile-blade3.dtb
+dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-mixtile-blade3-u2-pcie-ep.dtbo
 dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-mnt-reform2.dtb
 dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-nanopc-t6.dtb
 dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-nanopc-t6-lts.dtb
@@ -345,6 +346,10 @@ dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-jaguar-pre-ict-tester.dtb
 rk3588-jaguar-pre-ict-tester-dtbs := rk3588-jaguar.dtb \
 	rk3588-jaguar-pre-ict-tester.dtbo
 
+dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-mixtile-blade3-u2-pcie-ep.dtb
+rk3588-mixtile-blade3-u2-pcie-ep-dtbs := rk3588-mixtile-blade3.dtb \
+	rk3588-mixtile-blade3-u2-pcie-ep.dtbo
+
 dtb-$(CONFIG_ARCH_ROCKCHIP) += rk3588-rock-5b-pcie-ep.dtb
 rk3588-rock-5b-pcie-ep-dtbs := rk3588-rock-5b.dtb \
 	rk3588-rock-5b-pcie-ep.dtbo
diff --git a/arch/arm64/boot/dts/rockchip/rk3588-mixtile-blade3-u2-pcie-ep.dtso b/arch/arm64/boot/dts/rockchip/rk3588-mixtile-blade3-u2-pcie-ep.dtso
new file mode 100644
index 000000000000..54c6e0fb40fe
--- /dev/null
+++ b/arch/arm64/boot/dts/rockchip/rk3588-mixtile-blade3-u2-pcie-ep.dtso
@@ -0,0 +1,56 @@
+// SPDX-License-Identifier: (GPL-2.0+ OR MIT)
+/*
+ * Mixtile Blade 3: split the U.2 PCIe 3.0 x4 into two x2 links for a
+ * board-to-board link through two U.2 breakout boards and an SFF-8643
+ * cable (one board's Port A to the other board's Port B).
+ *
+ * - breakout J2 (PHY lanes 0/1, PCIe3_4L Dual Mode controller): endpoint
+ * - breakout J3 (PHY lanes 2/3, PCIe3_2L controller): root complex,
+ *   PERST# on GPIO4_B4 (CLKREQ# on the U.2 connector, the breakout's
+ *   PORT1_RESET)
+ *
+ * Load it on both boards: the board whose J2 holds the cable is the
+ * endpoint. Each board uses its own reference clock (SRNS).
+ * This takes the U.2 connector away from NVMe and the Cluster Box.
+ */
+
+/dts-v1/;
+/plugin/;
+
+#include <dt-bindings/gpio/gpio.h>
+#include <dt-bindings/pinctrl/rockchip.h>
+
+&mmu600_pcie {
+	status = "disabled";
+};
+
+&pcie30phy {
+	data-lanes = <1 1 2 2>;
+	rockchip,rx-common-refclk-mode = <0 0 0 0>;
+};
+
+&pcie3x2 {
+	pinctrl-names = "default";
+	pinctrl-0 = <&pcie30x2_rst>;
+	reset-gpios = <&gpio4 RK_PB4 GPIO_ACTIVE_HIGH>;
+	vpcie3v3-supply = <&vcc3v3_pcie_refclk>;
+	status = "okay";
+};
+
+&pcie3x4 {
+	status = "disabled";
+};
+
+&pcie3x4_ep {
+	num-lanes = <2>;
+	vpcie3v3-supply = <&vcc3v3_pcie_refclk>;
+	status = "okay";
+};
+
+&pinctrl {
+	pcie {
+		pcie30x2_rst: pcie30x2-rst {
+			rockchip,pins = <4 RK_PB4 RK_FUNC_GPIO &pcfg_pull_none>;
+		};
+	};
+};

-- 
2.47.3

