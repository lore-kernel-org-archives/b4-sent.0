From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:56 +0100
Subject: [PATCH 07/10] arm64: dts: qcom: sdm845-shift-axolotl: Enable fuel
 gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-7-44e9c345ec53@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1767; i=david@ixit.cz;
 h=from:subject:message-id; bh=5l+rNZU1gxeH6UEdHke3EbAWjjlo8VaFujndrPFBSlo=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvSX4F1KPnzen6W6lGBcL7X4WE9YbcjYORwj
 svVRB5mfgGJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0gAKCRBgAj/E00kg
 cvhOD/9uzf7cd0zAJZkJ71X3yPJ0tmxyTWhvyW9y+5g2wvCVSoNDUZaWzOJNkDkD4QF+Yhx1sO+
 wDC4XIp6TzAxvFxMfp57Mxtu3EjnSp6aktjUtod68DCr9kAwlengEegyQNAWDpGu0RtsAJ3HwAH
 AaHtrp2zlMBwBpNXZM0ebovYE2L0XTMBZfDqlnsGQoxrCR1f6gtnHIm5Ac6BkTgKYQoal6Qgosn
 lkIKAjBBezO3cJQnOQbOlNaZvJ4A3BbX/1P2HFuzRKSMCE2QysDDg1ZGh+HttZFOa+64AOHKUEN
 m72iRsLHbaAzR4Gse+mnujM4EdgzcOEzgPEipQ1M29fW2FiZZWwj848QFCuFqTUF+kPdm4hcSzN
 4nTgjwBqFxksArc0poSbRFI+7WGZStlSSIUJDpvoGrG2Iy4Sl3YMxO/BPF2eQ7IX/sqghQwxa8h
 RIBufEYam+6td7EY0z1X/juBRMld0DV/KJDYoHJul//MOU/AQNZ21yhzfg2xRNdFj8omZKdQIJb
 BqoylgXI8rp2KtTpNjgTOlhv4hXqLnsTuxg35DhRZL4VEmyonFGbspq8mBCMzc5ym2pM3IWjbVy
 F3cfuc9LvldyatswA3GkhbGE7486y32EKhRyffE5kImBhtSY9auoJ/NgAnUsC1FJRfUTwTSEYot
 Q5Ghl5pAfmdTfeA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the PMI8998 fuel gauge on SHIFT6mq (axolotl) with its battery NTC
thermistor coefficients and populate charge termination current and JEITA
temperature ranges in the simple-battery node.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts b/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
index 45f63d361ea9f..afd3b12a0f02b 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts
@@ -80,18 +80,21 @@ ramoops: ramoops@b0000000 {
 			ecc-size = <0x0>;
 		};
 	};
 
 	battery: battery {
 		compatible = "simple-battery";
 
 		charge-full-design-microamp-hours = <3850000>;
+		charge-term-current-microamp = <200000>;
 		voltage-min-design-microvolt = <3600000>;
 		voltage-max-design-microvolt = <4400000>;
+		operating-range-celsius = <0 50>;
+		alert-celsius = <5 40>;
 	};
 
 	vph_pwr: vph-pwr-regulator {
 		compatible = "regulator-fixed";
 		regulator-name = "vph_pwr";
 		regulator-min-microvolt = <3700000>;
 		regulator-max-microvolt = <3700000>;
 	};
@@ -609,16 +612,25 @@ &pmi8998_charger {
 	status = "okay";
 };
 
 &pm8998_resin {
 	linux,code = <KEY_VOLUMEDOWN>;
 	status = "okay";
 };
 
+&pmi8998_fg {
+	monitored-battery = <&battery>;
+	power-supplies = <&pmi8998_charger>;
+	qcom,battery-thermal-coefficients = [9d 50 ff];
+	qcom,ibatt-sensing-source = "batfet-smb";
+
+	status = "okay";
+};
+
 &pmi8998_lpg {
 	status = "okay";
 
 	multi-led {
 		color = <LED_COLOR_ID_RGB>;
 		function = LED_FUNCTION_STATUS;
 
 		#address-cells = <1>;

-- 
2.55.0

