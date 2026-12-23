From: Wenjie Qiao <wenjie.qiao@amlogic.com>
Date: Wed, 23 Dec 2026 07:52:25 +0000
Subject: [PATCH 2/3] arm64: dts: amlogic: add IVCS HDMI TX nodes on A9
 [2/3]
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-ivcs-bridge-v1-2-fafd18e39de8@amlogic.com>
References: <20261223-ivcs-bridge-v1-0-fafd18e39de8@amlogic.com>
In-Reply-To: <20261223-ivcs-bridge-v1-0-fafd18e39de8@amlogic.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-amlogic@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, Wenjie Qiao <wenjie.qiao@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798012348; l=1704;
 i=wenjie.qiao@amlogic.com; s=20261223; h=from:subject:message-id;
 bh=BoH03nU9Pn9tdnOj3sP4U1dXtJi51zuQzyQ55HHxIpc=;
 b=7c2KsCvj7xxAI1CQviOxFG+cgdkzMbNPu1r/eG+MytMPKW6oodpo/e7EXxADVzqhR72jbhjWa
 GgNRgSnq57gCAeuXwHeG7d21CHgGM/qtIk5v6JXckx6rk4K5WitKJnl
X-Developer-Key: i=wenjie.qiao@amlogic.com; a=ed25519;
 pk=cuwaEIAXbeUkQh9w+f/oJ9ZCei1JcBeA854qs492Ab0=
X-Endpoint-Received: by B4 Relay for wenjie.qiao@amlogic.com/20261223 with auth_id=1974
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the HDMI TX HPD and DDC pin groups and the Amlogic A9 SoC HDMI TX
controller node, including its TOP and CORE register regions and
interrupts.

Signed-off-by: Wenjie Qiao <wenjie.qiao@amlogic.com>
---
 arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi | 28 ++++++++++++++++++++++++++++
 1 file changed, 28 insertions(+)

diff --git a/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi b/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi
index 78ecf139b5c2..7d7f433f29ef 100644
--- a/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi
+++ b/arch/arm64/boot/dts/amlogic/amlogic-a9.dtsi
@@ -184,6 +184,20 @@ gpiocc: gpio@300 {
 					#gpio-cells = <2>;
 					gpio-ranges = <&periphs_pinctrl 0 (AMLOGIC_GPIO_CC<<8) 2>;
 				};
+
+				func-hdmitx-pins {
+					hdmitx_hpd_pins: group-hdmitx-hpd-pins {
+						pinmux = <AML_PINMUX(AMLOGIC_GPIO_H, 6, 1)>;
+						bias-disable;
+					};
+
+					hdmitx_ddc_pins: group-hdmitx-ddc-pins {
+						pinmux = <AML_PINMUX(AMLOGIC_GPIO_H, 4, 1)>,
+							 <AML_PINMUX(AMLOGIC_GPIO_H, 5, 1)>;
+						bias-disable;
+						drive-strength-microamp = <4000>;
+					};
+				};
 			};
 
 			gpio_intc: interrupt-controller@4080 {
@@ -279,5 +293,19 @@ uart_b: serial@1e000 {
 				status = "disabled";
 			};
 		};
+
+		hdmi_tx: hdmi-tx@fe300000 {
+			compatible = "amlogic,a9-hdmi-tx";
+			reg = <0x0 0xfe300000 0x0 0x10000>,
+			      <0x0 0xfe310000 0x0 0x10000>;
+			reg-names = "top",
+				    "core";
+			status = "disabled";
+			interrupts = <GIC_SPI 204 IRQ_TYPE_LEVEL_HIGH>;
+			#address-cells = <1>;
+			#size-cells = <0>;
+			pinctrl-names = "default";
+			pinctrl-0 = <&hdmitx_hpd_pins>, <&hdmitx_ddc_pins>;
+		};
 	};
 };

-- 
2.53.0

