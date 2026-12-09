From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:59 +0100
Subject: [PATCH 10/10] arm64: dts: qcom: sdm670-google: Enable fuel gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-10-44e9c345ec53@ixit.cz>
References: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
In-Reply-To: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Richard Acayan <mailingradian@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2989; i=david@ixit.cz;
 h=from:subject:message-id; bh=o4ZAVUCuMZrdUYYw9DuxlB8y2cjdNoRLT1NgummNZpA=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvSYlJCJVKGUY2qNAK1BKVTAkNqfJ8I4FtvL
 fnJG366QSCJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0gAKCRBgAj/E00kg
 cvybD/91gLHsDIpSIINqmijN77CU6BiiQRtFPdH5vJhWjFkKUorhsiuEPbOY6CSIjLBL8DpUlF/
 PBCNGY59PZCWtfcOR5Z+NAMbNLN+He1OrcyBaEOx9kTFJ6pvPo07qHyGS90glYyW21gGd/Gi2LA
 gwHoRHwXISX/4BRwH3phIChgTBW4g5+unxrjqP1c/NGiuiMynJzr/ouWbc2P/wZoVI5oE+eEG+U
 SLoPzubZ4Fc8i62ygdSwVQmB25g3HbWECeLfDFwrSc1FHbad3zzGgNOoFx//Y6ejbFEmeffPTRr
 sNOXaTkLuY5ewLr1Gq8KT19uvzC11mTCis+p2wllHtyFO5DA6QXzzyPXotXhA3rQy2RPZFhoEiy
 CXi4MiSHDeMmp4i7gueGnubrOMTdUsVmr5Kxp8Jb/2yhRS5/psPCJxZkse4/1BhbdS2j+Ii0c+k
 Cc4PU9fwh2/u5WDWLhF8wEv8ZeYFtlOgPmCfeYusmFhYyhtPkKptlg0XY3B3DamPfCfy1x3S4X7
 1298hZKsF6xiPrka4c+Sq69O3JZdrsyz/Q07gtwmKiPAx5zIFNoS4qcHEC/EglNSWYSRPmFb4w6
 Xc/7+gOs+PNxkX7x+2YpvJNvT3GY//6E/o8cGxT5cGHb5HnYMieuqmWAC+9o+IzbO5w6Jv9moiz
 hTE/WyAkUre9RVQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the PM660 fuel gauge on Google Pixel 3a (sargo) and Pixel 3a XL
(bonito) with their NTC thermistor coefficients, BATFET current-sensing
configuration, per-board charge termination currents, and JEITA
temperature ranges.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm670-google-bonito-tianma.dts |  1 +
 arch/arm64/boot/dts/qcom/sdm670-google-common.dtsi       | 11 +++++++++++
 arch/arm64/boot/dts/qcom/sdm670-google-sargo.dts         |  1 +
 3 files changed, 13 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm670-google-bonito-tianma.dts b/arch/arm64/boot/dts/qcom/sdm670-google-bonito-tianma.dts
index 42ddaf53d1503..dbc6e7e545d15 100644
--- a/arch/arm64/boot/dts/qcom/sdm670-google-bonito-tianma.dts
+++ b/arch/arm64/boot/dts/qcom/sdm670-google-bonito-tianma.dts
@@ -11,16 +11,17 @@
 
 / {
 	model = "Google Pixel 3a XL (with Tianma panel)";
 	compatible = "google,bonito-tianma", "google,bonito", "qcom,sdm670";
 };
 
 &battery {
 	charge-full-design-microamp-hours = <3700000>;
+	charge-term-current-microamp = <185000>;
 };
 
 &framebuffer {
 	height = <2160>;
 };
 
 &panel {
 	compatible = "novatek,nt37700f";
diff --git a/arch/arm64/boot/dts/qcom/sdm670-google-common.dtsi b/arch/arm64/boot/dts/qcom/sdm670-google-common.dtsi
index 46853c94d5f6e..593539a505ed1 100644
--- a/arch/arm64/boot/dts/qcom/sdm670-google-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm670-google-common.dtsi
@@ -34,16 +34,18 @@ aliases {
 		serial0 = &uart12;
 	};
 
 	battery: battery {
 		compatible = "simple-battery";
 
 		voltage-min-design-microvolt = <3312000>;
 		voltage-max-design-microvolt = <4400000>;
+		operating-range-celsius = <0 55>;
+		alert-celsius = <0 55>;
 	};
 
 	chosen {
 		stdout-path = "serial0:115200n8";
 
 		#address-cells = <2>;
 		#size-cells = <2>;
 		ranges;
@@ -684,16 +686,25 @@ &mdss_mdp {
 	status = "okay";
 };
 
 &pm660_charger {
 	monitored-battery = <&battery>;
 	status = "okay";
 };
 
+&pm660_fg {
+	monitored-battery = <&battery>;
+	power-supplies = <&pm660_charger>;
+	qcom,battery-thermal-coefficients = [d8 50 ff];
+	qcom,ibatt-sensing-source = "batfet";
+
+	status = "okay";
+};
+
 &pm660_gpios {
 	cam_vio_pin: cam-vio-state {
 		pins = "gpio13";
 		function = "normal";
 		power-source = <0>;
 	};
 };
 
diff --git a/arch/arm64/boot/dts/qcom/sdm670-google-sargo.dts b/arch/arm64/boot/dts/qcom/sdm670-google-sargo.dts
index c67a0396436b6..d57bf0a24e2d5 100644
--- a/arch/arm64/boot/dts/qcom/sdm670-google-sargo.dts
+++ b/arch/arm64/boot/dts/qcom/sdm670-google-sargo.dts
@@ -11,16 +11,17 @@
 
 / {
 	model = "Google Pixel 3a";
 	compatible = "google,sargo", "qcom,sdm670";
 };
 
 &battery {
 	charge-full-design-microamp-hours = <3000000>;
+	charge-term-current-microamp = <150000>;
 };
 
 &framebuffer {
 	height = <2220>;
 };
 
 &panel {
 	compatible = "samsung,s6e3fa7-ams559nk06";

-- 
2.55.0

