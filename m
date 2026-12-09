From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:58 +0100
Subject: [PATCH 09/10] arm64: dts: qcom: sdm845-google: Enable 2nd fuel
 gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-9-44e9c345ec53@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2987; i=david@ixit.cz;
 h=from:subject:message-id; bh=MtE4eFaf/WZnN03OpiX0wZ2qXk6NGrhBXs/XvGKWnN0=;
 b=kA0DAAgBYAI/xNNJIHIByyZiAGsYq9Kg6AA7RZYAB89uIiNU1okFPs0qPKarpUrF9o/olZP1N
 4kCMwQAAQgAHRYhBNd6Cc/u3Cu9U6cEdGACP8TTSSByBQJrGKvSAAoJEGACP8TTSSByHmQP/RD5
 15mg919i+Op/aD3obOSG0m3XNlGrJwa+X9WGb0TVZyjA2NW0ueT05k5MovEeMI586NtzMcc9JhO
 oaY+rPmRtFozDulLfNfrV+tigNqZ8PFgBJm2O7QjoO9TtFnwedFHvrZEVU3NNRtY9ZNd5bqrvEn
 4oiVlrRqe+2797ZaFeBqJ05M6Bq8J8Ai5D/iiYOhmq8q8rLW9/oal9WEypGjJcsKnW7MV8uGZEm
 fRss0Gvd4x+yS1A14jigN0j1pR4gbs/OhDcz1IXKJ4S8S6z6D4VKqgr2kgPZ6k+ACc0IAJM73WO
 c2CweeGwgbnwOQZ3xeI9sAM0i+pil+mJBRaAPj84bsUqSfhnVlqS7eDCZmEZMlDJxNlT1EBKsgW
 MGjI42z9ewOCEHFxAtLLt7TAOAVPVUSSw+pB2wNTKthnhJv4TytwB9350X57b6BflpYjbc9EffG
 0Lbhm9+oEcSQTVXwCjJbQzJnihWQqytsNgMgjN1X3MEfYe0n2i9NDPOP3u5BWV/SXFOpCkkSG2h
 lw8kclLHY6SfAOjsL80U+09wgn0ncIZ8vkqnOpF16/Cfoy6hkyuaf0uLjOy0NLJfxOKZFss/yLC
 HhRxwOZCFqZTPYE+wW5FPibxPV+mhpYKY1nhkiABtWPBdbNjH1UPUeQGm0BTo93Qh6y859BLMpa
 Bo8pT
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the PMI8998 fuel gauge on Pixel 3 and 3 XL. On Pixel 3 is used as
a secondary fuel gauge, mostly for purposes of Qualcomm charger.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts   |  1 +
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi    | 12 ++++++++++++
 arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts |  1 +
 3 files changed, 14 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
index a000c75494f1c..dca6e365d4ff6 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
@@ -6,16 +6,17 @@
 
 / {
 	model = "Google Pixel 3";
 	compatible = "google,blueline", "qcom,sdm845";
 };
 
 &battery {
 	charge-full-design-microamp-hours = <2970000>;
+	charge-term-current-microamp = <145000>;
 	voltage-min-design-microvolt = <3600000>;
 	voltage-max-design-microvolt = <4400000>;
 };
 
 &framebuffer0 {
 	width = <1080>;
 	height = <2160>;
 	stride = <(1080 * 4)>;
diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
index d811f7cf35e48..08b6711e67d8a 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
@@ -30,16 +30,19 @@ / {
 
 	aliases {
 		serial0 = &uart9;
 		serial1 = &uart6;
 	};
 
 	battery: battery {
 		compatible = "simple-battery";
+
+		operating-range-celsius = <0 55>;
+		alert-celsius = <0 55>;
 	};
 
 	chosen {
 		#address-cells = <2>;
 		#size-cells = <2>;
 		ranges;
 
 		stdout-path = "serial0:115200n8";
@@ -594,16 +597,25 @@ &pm8998_resin {
 };
 
 &pmi8998_charger {
 	monitored-battery = <&battery>;
 
 	status = "okay";
 };
 
+&pmi8998_fg {
+	monitored-battery = <&battery>;
+	power-supplies = <&pmi8998_charger>;
+	qcom,battery-thermal-coefficients = [d8 50 ff];
+	qcom,ibatt-sensing-source = "batfet-smb";
+
+	status = "okay";
+};
+
 &pmi8998_flash {
 	status = "okay";
 
 	/* upper part of the flash module */
 	led-0 {
 		function = LED_FUNCTION_FLASH;
 		color = <LED_COLOR_ID_WHITE>;
 		led-sources = <1>;
diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
index 3b788757b7303..5d4b048b4f815 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
@@ -6,16 +6,17 @@
 
 / {
 	model = "Google Pixel 3 XL";
 	compatible = "google,crosshatch", "qcom,sdm845";
 };
 
 &battery {
 	charge-full-design-microamp-hours = <3480000>;
+	charge-term-current-microamp = <171000>;
 	voltage-min-design-microvolt = <3600000>;
 	voltage-max-design-microvolt = <4400000>;
 };
 
 &framebuffer0 {
 	width = <1440>;
 	height = <2960>;
 	stride = <(1440 * 4)>;

-- 
2.55.0

