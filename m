From: Igor Velkov <iav@iav.lv>
Date: Tue, 15 Dec 2026 19:22:01 +0000
Subject: [PATCH v2 3/4] arm64: dts: rockchip: Fix the USB hub description
 on Kobol Helios64
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-h64-usb-fault-leds-v2-3-2ec9f8eb7b14@iav.lv>
References: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
In-Reply-To: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Anand Moon <linux.amoon@gmail.com>
Cc: Dennis Gilmore <dgilmore@redhat.com>, devicetree@vger.kernel.org, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Icenowy Zheng <uwu@icenowy.me>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=5176; i=iav@iav.lv;
 h=from:subject:message-id; bh=Ek7Gcc+gIx9fpNfpyCVRs9tfpRcaWK4MiXtXOvphfGw=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmKk6Prz1U2y/7p4tWby7HaOv/1Sga5Hh324+es/ny6u
 CTfp7+3o5SFQYyLQVZMkWXCIY1bGUuu/vX3MH8AM4eVCWQIAxenAEzEdAEjw69HJ9cUiZzd4TSB
 zetn0N3Iksg57B2Xvc8ItulcDfaO6GZk2NmpPvftirZ+ax7JDP0M7355zZoVfI9+bCo9uKG3gbu
 UGwA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The xHCI controller has one USB 2.0 and one SuperSpeed root port,
numbered 1 and 2. The VL815 hub shows up as a USB 2.0 hub (2109:2815)
on the first and as a SuperSpeed hub (2109:0815) on the second. hub@1
matches the USB 2.0 hub, but carries the SuperSpeed ID with a leading
zero. The RTL8156 Ethernet adapter, wired to port 4 of both hubs,
connects at SuperSpeed, so its node under hub@1 stays unused.

hub@1 also has child nodes for ports 1 to 3. Since commit 82e82130a78b
("usb: core: Set connect_type of ports based on DT node") the USB core
takes such a node for a hard-wired device and reports USB 2.0 devices
plugged into these connectors as fixed.

Fix the ID of hub@1, add hub@2 for the SuperSpeed hub and describe the
adapter under both hubs. Replace the port child nodes with an OF graph
that links ports 1 to 3 of both hubs to the USB-A connectors J13 top,
J13 bottom and J1. The hubs and the connectors take power from
vcc5v0_usb.

Fixes: e92df2c61c10 ("arm64: dts: rockchip: define usb hub and 2.5GbE nic on helios64")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 .../boot/dts/rockchip/rk3399-kobol-helios64.dts    | 171 +++++++++++++++++++--
 1 file changed, 160 insertions(+), 11 deletions(-)

diff --git a/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts b/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts
index 05fd6e3696eb..f89be11ff0f1 100644
--- a/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts
+++ b/arch/arm64/boot/dts/rockchip/rk3399-kobol-helios64.dts
@@ -383,6 +383,87 @@ vdd_log: regulator-vdd-log {
 		regulator-min-microvolt = <830000>;
 		regulator-max-microvolt = <1400000>;
 	};
+
+	usb_a_j13_top: usb-a-connector-0 {
+		compatible = "usb-a-connector";
+		label = "J13 top";
+		vbus-supply = <&vcc5v0_usb>;
+
+		ports {
+			#address-cells = <1>;
+			#size-cells = <0>;
+
+			port@0 {
+				reg = <0>;
+
+				usb_a_j13_top_hs: endpoint {
+					remote-endpoint = <&hub_2_0_port1>;
+				};
+			};
+
+			port@1 {
+				reg = <1>;
+
+				usb_a_j13_top_ss: endpoint {
+					remote-endpoint = <&hub_3_0_port1>;
+				};
+			};
+		};
+	};
+
+	usb_a_j13_bottom: usb-a-connector-1 {
+		compatible = "usb-a-connector";
+		label = "J13 bottom";
+		vbus-supply = <&vcc5v0_usb>;
+
+		ports {
+			#address-cells = <1>;
+			#size-cells = <0>;
+
+			port@0 {
+				reg = <0>;
+
+				usb_a_j13_bottom_hs: endpoint {
+					remote-endpoint = <&hub_2_0_port2>;
+				};
+			};
+
+			port@1 {
+				reg = <1>;
+
+				usb_a_j13_bottom_ss: endpoint {
+					remote-endpoint = <&hub_3_0_port2>;
+				};
+			};
+		};
+	};
+
+	usb_a_j1: usb-a-connector-2 {
+		compatible = "usb-a-connector";
+		label = "J1";
+		vbus-supply = <&vcc5v0_usb>;
+
+		ports {
+			#address-cells = <1>;
+			#size-cells = <0>;
+
+			port@0 {
+				reg = <0>;
+
+				usb_a_j1_hs: endpoint {
+					remote-endpoint = <&hub_2_0_port3>;
+				};
+			};
+
+			port@1 {
+				reg = <1>;
+
+				usb_a_j1_ss: endpoint {
+					remote-endpoint = <&hub_3_0_port3>;
+				};
+			};
+		};
+	};
 };
 
 &cpu_b0 {
@@ -977,25 +1058,93 @@ usb@fe900000 {
 		#address-cells = <1>;
 		#size-cells = <0>;
 
-		hub@1 {
-			compatible = "usb2109,0815";
+		/* USB 2.0 half of the VL815 hub */
+		hub_2_0: hub@1 {
+			compatible = "usb2109,2815";
 			reg = <1>;
+			peer-hub = <&hub_3_0>;
+			vdd-supply = <&vcc5v0_usb>;
 			#address-cells = <1>;
 			#size-cells = <0>;
 
-			port@1 {
-				reg = <1>;
-				#trigger-source-cells = <0>;
+			ports {
+				#address-cells = <1>;
+				#size-cells = <0>;
+
+				port@1 {
+					reg = <1>;
+
+					hub_2_0_port1: endpoint {
+						remote-endpoint = <&usb_a_j13_top_hs>;
+					};
+				};
+
+				port@2 {
+					reg = <2>;
+
+					hub_2_0_port2: endpoint {
+						remote-endpoint = <&usb_a_j13_bottom_hs>;
+					};
+				};
+
+				port@3 {
+					reg = <3>;
+
+					hub_2_0_port3: endpoint {
+						remote-endpoint = <&usb_a_j1_hs>;
+					};
+				};
 			};
 
-			port@2 {
-				reg = <2>;
-				#trigger-source-cells = <0>;
+			device@4 {
+				compatible = "usbbda,8156";
+				reg = <4>;
+				#address-cells = <2>;
+				#size-cells = <0>;
+
+				interface@0 {	/* interface 0 of configuration 1 */
+					compatible = "usbifbda,8156.config1.0";
+					reg = <0 1>;
+				};
 			};
+		};
+
+		/* SuperSpeed half of the VL815 hub */
+		hub_3_0: hub@2 {
+			compatible = "usb2109,815";
+			reg = <2>;
+			peer-hub = <&hub_2_0>;
+			vdd-supply = <&vcc5v0_usb>;
+			#address-cells = <1>;
+			#size-cells = <0>;
 
-			port@3 {
-				reg = <3>;
-				#trigger-source-cells = <0>;
+			ports {
+				#address-cells = <1>;
+				#size-cells = <0>;
+
+				port@1 {
+					reg = <1>;
+
+					hub_3_0_port1: endpoint {
+						remote-endpoint = <&usb_a_j13_top_ss>;
+					};
+				};
+
+				port@2 {
+					reg = <2>;
+
+					hub_3_0_port2: endpoint {
+						remote-endpoint = <&usb_a_j13_bottom_ss>;
+					};
+				};
+
+				port@3 {
+					reg = <3>;
+
+					hub_3_0_port3: endpoint {
+						remote-endpoint = <&usb_a_j1_ss>;
+					};
+				};
 			};
 
 			device@4 {

-- 
2.53.0

