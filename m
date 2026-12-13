From: Ben Grisdale <bengris32@protonmail.ch>
Date: Sun, 13 Dec 2026 15:26:13 +0000
Subject: [PATCH 5/5] arm64: dts: mediatek: mt6797: Switch to the new power
 domain binding
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt6797-power-domains-v1-5-2bb5854f6ed2@protonmail.ch>
References: <20261213-mt6797-power-domains-v1-0-2bb5854f6ed2@protonmail.ch>
In-Reply-To: <20261213-mt6797-power-domains-v1-0-2bb5854f6ed2@protonmail.ch>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lee Jones <lee@kernel.org>, Ulf Hansson <ulfh@kernel.org>
Cc: Matthias Brugger <mbrugger@suse.com>, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, mfd@lists.linux.dev, 
 linux-pm@vger.kernel.org, Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797175583; l=4080;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=xNndn/x6E37PxQTq+1gBzxRpWTCPhoXQQ834T4F6xa0=;
 b=D7edZHKk0Ln6YHlNAgrA+ux9SpQEtNg/S829GcJY1300bb8Cl9SDBvtoWD+g7cTicu9xlEiuj
 eFck0porSOqClDYM8LM34YawEZ7eR4bG8W8rlKbFTStJ/5yvKYy/1j2
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe SCPSYS as a syscon with the SPM power controller as a child
node, so that the power domains are handled by the new mtk-pm-domains
driver. MM is the parent of the VDEC, VENC, ISP and MJC domains, as in
the legacy driver, and MFG_ASYNC is the parent of MFG, which is in turn
the parent of the four MFG cores.

Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 arch/arm64/boot/dts/mediatek/mt6797.dtsi | 99 +++++++++++++++++++++++++++++---
 1 file changed, 91 insertions(+), 8 deletions(-)

diff --git a/arch/arm64/boot/dts/mediatek/mt6797.dtsi b/arch/arm64/boot/dts/mediatek/mt6797.dtsi
index 28fbd4654a80..142c520d955a 100644
--- a/arch/arm64/boot/dts/mediatek/mt6797.dtsi
+++ b/arch/arm64/boot/dts/mediatek/mt6797.dtsi
@@ -8,6 +8,7 @@
 #include <dt-bindings/interrupt-controller/irq.h>
 #include <dt-bindings/interrupt-controller/arm-gic.h>
 #include <dt-bindings/pinctrl/mt6797-pinfunc.h>
+#include <dt-bindings/power/mt6797-power.h>
 
 / {
 	compatible = "mediatek,mt6797";
@@ -206,15 +207,97 @@ pins-bus {
 		};
 	};
 
-	scpsys: power-controller@10006000 {
-		compatible = "mediatek,mt6797-scpsys";
-		#power-domain-cells = <1>;
+	scpsys: syscon@10006000 {
+		compatible = "mediatek,mt6797-scpsys", "syscon", "simple-mfd";
 		reg = <0 0x10006000 0 0x1000>;
-		clocks = <&topckgen CLK_TOP_MUX_MFG>,
-			 <&topckgen CLK_TOP_MUX_MM>,
-			 <&topckgen CLK_TOP_MUX_VDEC>;
-		clock-names = "mfg", "mm", "vdec";
-		infracfg = <&infrasys>;
+
+		/* System Power Manager */
+		spm: power-controller {
+			compatible = "mediatek,mt6797-power-controller";
+			#address-cells = <1>;
+			#size-cells = <0>;
+			#power-domain-cells = <1>;
+			access-controllers = <&infrasys>;
+
+			/* power domains of the SoC */
+			power-domain@MT6797_POWER_DOMAIN_MM {
+				reg = <MT6797_POWER_DOMAIN_MM>;
+				clocks = <&topckgen CLK_TOP_MUX_MM>;
+				clock-names = "mm";
+				#address-cells = <1>;
+				#size-cells = <0>;
+				#power-domain-cells = <1>;
+
+				power-domain@MT6797_POWER_DOMAIN_VDEC {
+					reg = <MT6797_POWER_DOMAIN_VDEC>;
+					clocks = <&topckgen CLK_TOP_MUX_VDEC>;
+					clock-names = "vdec";
+					#power-domain-cells = <0>;
+				};
+
+				power-domain@MT6797_POWER_DOMAIN_VENC {
+					reg = <MT6797_POWER_DOMAIN_VENC>;
+					clocks = <&topckgen CLK_TOP_MUX_VENC>;
+					clock-names = "venc";
+					#power-domain-cells = <0>;
+				};
+
+				power-domain@MT6797_POWER_DOMAIN_ISP {
+					reg = <MT6797_POWER_DOMAIN_ISP>;
+					#power-domain-cells = <0>;
+				};
+
+				power-domain@MT6797_POWER_DOMAIN_MJC {
+					reg = <MT6797_POWER_DOMAIN_MJC>;
+					clocks = <&topckgen CLK_TOP_MUX_MJC>;
+					clock-names = "mjc";
+					#power-domain-cells = <0>;
+				};
+			};
+
+			power-domain@MT6797_POWER_DOMAIN_AUDIO {
+				reg = <MT6797_POWER_DOMAIN_AUDIO>;
+				clocks = <&infrasys CLK_INFRA_AUDIO_26M>;
+				clock-names = "audio";
+				#power-domain-cells = <0>;
+			};
+
+			power-domain@MT6797_POWER_DOMAIN_MFG_ASYNC {
+				reg = <MT6797_POWER_DOMAIN_MFG_ASYNC>;
+				clocks = <&topckgen CLK_TOP_MUX_MFG_52M>;
+				clock-names = "mfg";
+				#address-cells = <1>;
+				#size-cells = <0>;
+				#power-domain-cells = <1>;
+
+				mfg: power-domain@MT6797_POWER_DOMAIN_MFG {
+					reg = <MT6797_POWER_DOMAIN_MFG>;
+					#address-cells = <1>;
+					#size-cells = <0>;
+					#power-domain-cells = <1>;
+
+					power-domain@MT6797_POWER_DOMAIN_MFG_CORE0 {
+						reg = <MT6797_POWER_DOMAIN_MFG_CORE0>;
+						#power-domain-cells = <0>;
+					};
+
+					power-domain@MT6797_POWER_DOMAIN_MFG_CORE1 {
+						reg = <MT6797_POWER_DOMAIN_MFG_CORE1>;
+						#power-domain-cells = <0>;
+					};
+
+					power-domain@MT6797_POWER_DOMAIN_MFG_CORE2 {
+						reg = <MT6797_POWER_DOMAIN_MFG_CORE2>;
+						#power-domain-cells = <0>;
+					};
+
+					power-domain@MT6797_POWER_DOMAIN_MFG_CORE3 {
+						reg = <MT6797_POWER_DOMAIN_MFG_CORE3>;
+						#power-domain-cells = <0>;
+					};
+				};
+			};
+		};
 	};
 
 	watchdog: watchdog@10007000 {

-- 
2.56.0

