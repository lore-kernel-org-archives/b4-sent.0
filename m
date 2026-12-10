From: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
Date: Thu, 10 Dec 2026 13:56:49 +0200
Subject: [PATCH v2 5/7] arm64: dts: s32n79: add the MRU MSI controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-s32n79-mru-msi-v2-5-1a6a67d990c8@oss.nxp.com>
References: <20261210-b4-s32n79-mru-msi-v2-0-1a6a67d990c8@oss.nxp.com>
In-Reply-To: <20261210-b4-s32n79-mru-msi-v2-0-1a6a67d990c8@oss.nxp.com>
To: Conor Dooley <conor+dt@kernel.org>, Thomas Gleixner <tglx@kernel.org>, 
 Jassi Brar <jassisinghbrar@gmail.com>, Frank Li <Frank.Li@nxp.com>, 
 Rob Herring <robh@kernel.org>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>
Cc: echanude@redhat.com, aruizrui@redhat.com, Radu Rendec <radu@rendec.net>, 
 ghennadi.procopciuc@oss.nxp.com, clizzi@redhat.com, 
 NXP S32 Linux Team <s32@nxp.com>, linux-kernel@vger.kernel.org, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, linux-arm-kernel@lists.infradead.org, 
 eballetb@redhat.com, devicetree@vger.kernel.org, imx@lists.linux.dev
X-Mailer: b4 0.15.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903817; l=3478;
 i=ghennadi.procopciuc@oss.nxp.com; s=20261113; h=from:subject:message-id;
 bh=jq7W5tQes0uHBGQrJXs5JOw0Ie495AL3KUeWGBaAO0A=;
 b=YwYXmq0TOKVrx+4r+LoJMFukRlDKEroHFSjbDbgjiCDrZzCOxk2UlvypCqFhYv/D00cD5i5kQ
 2DikVEibjyvCswbr40WmkIGUqDMuyosz/jEkmAbWg9I+MDiYIx7lcIi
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

Signed-off-by: Ghennadi Procopciuc <ghennadi.procopciuc@oss.nxp.com>
---
 arch/arm64/boot/dts/freescale/s32n79.dtsi | 97 +++++++++++++++++++++++++++++++
 1 file changed, 97 insertions(+)

diff --git a/arch/arm64/boot/dts/freescale/s32n79.dtsi b/arch/arm64/boot/dts/freescale/s32n79.dtsi
index 65cf65e82832..7d36c19d1f0e 100644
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
+				interrupts = <GIC_SPI 705 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				status = "disabled";
+			};
+
+			/* APS0 mru2 */
+			mailbox@40000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x40000 0x40000>;
+				interrupts = <GIC_SPI 706 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				status = "disabled";
+			};
+
+			/* APS0 mru3 */
+			mailbox@80000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x80000 0x40000>;
+				interrupts = <GIC_SPI 707 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				status = "disabled";
+			};
+
+			/* APS0 mru4 */
+			mailbox@c0000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0xc0000 0x40000>;
+				interrupts = <GIC_SPI 708 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x10a>;
+				clock-names = "ipg";
+				status = "disabled";
+			};
+
+			/* APS2 mru1 */
+			mailbox@1000000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x1000000 0x40000>;
+				interrupts = <GIC_SPI 735 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
+				status = "disabled";
+			};
+
+			/* APS2 mru2 */
+			mailbox@1040000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x1040000 0x40000>;
+				interrupts = <GIC_SPI 736 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
+				status = "disabled";
+			};
+
+			/* APS2 mru3 */
+			mailbox@1080000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x1080000 0x40000>;
+				interrupts = <GIC_SPI 737 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
+				status = "disabled";
+			};
+
+			/* APS2 mru4 */
+			mailbox@10c0000 {
+				compatible = "nxp,s32n79-mru";
+				reg = <0x10c0000 0x40000>;
+				interrupts = <GIC_SPI 738 IRQ_TYPE_LEVEL_HIGH>;
+				clocks = <&clks 0x12e>;
+				clock-names = "ipg";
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

