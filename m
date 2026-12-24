From: Ruiqi Liu <Pnut@vip.qq.com>
Date: Fri, 25 Dec 2026 00:19:19 +0800
Subject: [PATCH v2 3/3] arm64: dts: rockchip: Add PMU0 GRF and reboot-mode
 for RK3588
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-b4-rk3588-reboot-mode-v2-3-0135b767204d@vip.qq.com>
References: <20261225-b4-rk3588-reboot-mode-v2-0-0135b767204d@vip.qq.com>
In-Reply-To: <20261225-b4-rk3588-reboot-mode-v2-0-0135b767204d@vip.qq.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, Ruiqi Liu <Pnut@vip.qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798129158; l=1777;
 i=Pnut@vip.qq.com; s=20261224; h=from:subject:message-id;
 bh=w4cwnf3e3Awnr8Y8YZuZ5WOKa+f1WAEG1A9u36N/mMo=;
 b=7Na/aiFy+3SB6T6B7vidg+Dg1RxN/9aTTVDv3AXl7HnYzF89RjflcVNotSObtiWwAJ7fxWbHq
 NNB0JfEj+w1BTqMYzmwveulpcWpMhLiAOUSop5ypMwgd7eGUPgXgCrN
X-Developer-Key: i=Pnut@vip.qq.com; a=ed25519;
 pk=CdIoF9l3A1vHgPJXQ58zcWntxB44bGqWSczMOfSm8Xk=
X-Endpoint-Received: by B4 Relay for Pnut@vip.qq.com/20261224 with auth_id=1990
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RK3588 PMU0 GRF syscon (0xfd588000, size 0x2000) and its
syscon-reboot-mode child at offset 0x80 (PMU0_GRF_OS_REG0) in
rk3588-base.dtsi.

The 0xfd588080 scratch register is fixed in RK3588/RK3588S silicon and
shared across RK3588 boards in upstream U-Boot
(CONFIG_ROCKCHIP_BOOT_MODE_REG=0xfd588080).  Placing reboot-mode in the
SoC base dtsi follows existing Rockchip SoCs such as px30 and rk3308.

Signed-off-by: Ruiqi Liu <Pnut@vip.qq.com>
---
 arch/arm64/boot/dts/rockchip/rk3588-base.dtsi | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/arch/arm64/boot/dts/rockchip/rk3588-base.dtsi b/arch/arm64/boot/dts/rockchip/rk3588-base.dtsi
index aa69fd379..4d4b926a1 100644
--- a/arch/arm64/boot/dts/rockchip/rk3588-base.dtsi
+++ b/arch/arm64/boot/dts/rockchip/rk3588-base.dtsi
@@ -11,6 +11,7 @@
 #include <dt-bindings/reset/rockchip,rk3588-cru.h>
 #include <dt-bindings/phy/phy.h>
 #include <dt-bindings/ata/ahci.h>
+#include <dt-bindings/soc/rockchip,boot-mode.h>
 #include <dt-bindings/thermal/thermal.h>
 
 / {
@@ -574,6 +575,22 @@ mmu600_php: iommu@fcb00000 {
 		status = "disabled";
 	};
 
+	pmu0_grf: syscon@fd588000 {
+		compatible = "rockchip,rk3588-pmu0-grf", "syscon", "simple-mfd";
+		reg = <0x0 0xfd588000 0x0 0x2000>;
+
+		reboot_mode: reboot-mode {
+			compatible = "syscon-reboot-mode";
+			offset = <0x80>;
+			mode-bootloader = <BOOT_BL_DOWNLOAD>;
+			mode-fastboot = <BOOT_FASTBOOT>;
+			mode-loader = <BOOT_BL_DOWNLOAD>;
+			mode-normal = <BOOT_NORMAL>;
+			mode-recovery = <BOOT_RECOVERY>;
+			mode-ums = <BOOT_UMS>;
+		};
+	};
+
 	pmu1grf: syscon@fd58a000 {
 		compatible = "rockchip,rk3588-pmugrf", "syscon", "simple-mfd";
 		reg = <0x0 0xfd58a000 0x0 0x10000>;

-- 
Git-157)

