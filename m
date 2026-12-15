From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Tue, 15 Dec 2026 13:51:44 +0200
Subject: [PATCH v3 5/7] arm64: dts: s32n79: add the MRU MSI controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-s32n79-mru-msi-v3-5-6a6aa759cdff@oss.nxp.com>
References: <20261215-b4-s32n79-mru-msi-v3-0-6a6aa759cdff@oss.nxp.com>
In-Reply-To: <20261215-b4-s32n79-mru-msi-v3-0-6a6aa759cdff@oss.nxp.com>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Jassi Brar <jassisinghbrar@gmail.com>, Thomas Gleixner <tglx@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Rob Herring <robh@kernel.org>, 
 Frank Li <Frank.Li@nxp.com>, Sascha Hauer <s.hauer@pengutronix.de>
Cc: echanude@redhat.com, imx@lists.linux.dev, devicetree@vger.kernel.org, 
 NXP S32 Linux Team <s32@nxp.com>, eballetb@redhat.com, 
 Fabio Estevam <festevam@gmail.com>, clizzi@redhat.com, 
 linux-arm-kernel@lists.infradead.org, ghennadi.procopciuc@oss.nxp.com, 
 Radu Rendec <radu@rendec.net>, linux-kernel@vger.kernel.org, 
 aruizrui@redhat.com, Pengutronix Kernel Team <kernel@pengutronix.de>
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797335516; l=3535;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=OYgmh+qIG2d+TpzJDIUzjbX0ccBe0DsCAwVrVa6wFSo=;
 b=FsTzfJyKzyik/UF7AdXB4Nh+dqtBFu1UxQVyJV95LdZG8yX56jn3hm8vdMyih3kYe/SchewkG
 PkAMVPXGLcCCn84MYETJF8vLBTp+Y8yUCunEU4/dE+ovSM7CRs3CNjQ
X-Developer-Key: i=ghennadi.procopciuc@oss.nxp.com; a=ed25519;
 pk=hNLk4ZpONFOVJg3NdDWRU2LtaL+HBg4W2I1KU0+XBmo=
X-Endpoint-Received: by B4 Relay for ghennadi.procopciuc@oss.nxp.com/20261113 with auth_id=1509
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MRU MSI controller node with eight MRU instances as its children,
four from APS0 and four from APS2, each with its register space, SPI and
register interface clock. The other MRU instances are not part of the
node.

The node sits in a new bus@40a00000 that covers the APS MRU address
range. The controller node and its children are disabled by default.

Tested-by: Enric Balletbo i Serra <eballetb@redhat.com>
Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 arch/arm64/boot/dts/freescale/s32n79.dtsi | 97 +++++++++++++++++++++++++++++++
 1 file changed, 97 insertions(+)

diff --git a/arch/arm64/boot/dts/freescale/s32n79.dtsi b/arch/arm64/boot/dts/freescale/s32n79.dtsi
index 65cf65e82832..c9800ce571aa 100644
--- a/arch/arm64/boot/dts/freescale/s32n79.dtsi
+++ b/arch/arm64/boot/dts/freescale/s32n79.dtsi
@@ -12,6 +12,103 @@ / {
 	#address-cells = <2>;
 	#size-cells = <2>;
 
+	bus@40a00000 {
+		compatible = "simple-bus";
+		ranges = <0x40a00000 0x0 0x40a00000 0x2000000>;
+		#address-cells = <1>;
+		#size-cells = <1>;
+
+		mru_msi: msi-controller@40a40000 {
+			compatible = "nxp,s32n79-mru-msi";
+			ranges = <0x0 0x40a40000 0x1100000>;
+			#address-cells = <1>;
+			#size-cells = <1>;
+			msi-controller;
+			#msi-cells = <0>;
+			status = "disabled";
+
+			/* APS0 mru1 */
+			mailbox@0 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x0 0x40000>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 705 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+
+			/* APS0 mru2 */
+			mailbox@40000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x40000 0x40000>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 706 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+
+			/* APS0 mru3 */
+			mailbox@80000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x80000 0x40000>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 707 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+
+			/* APS0 mru4 */
+			mailbox@c0000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0xc0000 0x40000>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 708 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+
+			/* APS2 mru1 */
+			mailbox@1000000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x1000000 0x40000>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 735 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+
+			/* APS2 mru2 */
+			mailbox@1040000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x1040000 0x40000>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 736 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+
+			/* APS2 mru3 */
+			mailbox@1080000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x1080000 0x40000>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 737 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+
+			/* APS2 mru4 */
+			mailbox@10c0000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x10c0000 0x40000>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
+				interrupts = <GIC_SPI 738 IRQ_TYPE_LEVEL_HIGH>;
+				status = "disabled";
+			};
+		};
+	};
+
 	cis-bus {
 		compatible = "simple-bus";
 		ranges = <0x4f200000 0x0 0x4f200000 0xc00000>;

-- 
2.43.0

