From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 02:15:55 +0100
Subject: [PATCH 06/10] arm64: dts: qcom: sdm845-xiaomi-beryllium: Enable
 fuel gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-6-44e9c345ec53@ixit.cz>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1814; i=david@ixit.cz;
 h=from:subject:message-id; bh=Gpo6X10SXxPnH4wdDj0tYE1rMtxy7kxpZe0SMx+Z3cQ=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvSmnkoW1ISu6P1qm0LBqmuXlDwxx2CPqGp4
 hE9qhsKOwWJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0gAKCRBgAj/E00kg
 cta1D/9KSryDTROy6rJhZBT9O/dOWjLsxo9sh0skXgL2hHvguODqR/Kn45eQMOAl6yf5h//MxH/
 Zxi9KBI8ZrmItVwemwOVNCyf3YSIDvfuu6Fd7t5iSWgMD8aX7GkRAsxbskHv6T6xvkIqgY6J0I2
 tIlrE8tbW0/PCj1eAipQ+qM8ZUYO+cWzQ2mKCVe55LYsPVGaVOYalAXRzKUTeo9+y/+3q8j7CKa
 9R2GDp7bI6myHrrupOXZ5v+nnoJ3pI5d3gWXQ8ofoVwQGCYvkJ1KwnkhJxZ4NYjPA83v5KptL8c
 jlQD2Vbkcd28OBlzRlGnc1Om6nvGAMDmwjCy13FMqGJ7H+SKxHqr6apk15Og5jXQDdPvSk9fZi7
 AG7BTD/d4H/nvcFr7tgDpfioy3KOFS7qsUtG542M9V1RcNlbUZCinLB8fenB+FnN6DJe0ZdY/sE
 aR7OhKXq/a7X8oaFY4SL005cSDMQxgv93g30vZGkUjinxdDnxEDhH/4a/D7Ukk36GuQDXiPGAIo
 ivEXr6gVg2o7NiUsNqmFEkUKyiemQXqRSfPCW9q4efU+AwSTKLC+sNrOPKh4+oISLBOScxBWN9k
 oNF9VvQ6Qh/kQnJadwUV4RCpAyn9w39vzO26q0bkK2WqQj4hsndAJBWLb3MzQRb/6zLSQzOgSm0
 1MA2NMERV2hZhXA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the PMI8998 fuel gauge on Xiaomi Pocophone F1 (beryllium),
configure parallel SMB current sensing, and populate charge termination
current and JEITA temperature ranges in the simple-battery node.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi
index 98763608d5310..eb9d5b92bea53 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-xiaomi-beryllium-common.dtsi
@@ -137,18 +137,21 @@ rmtfs_mem: memory@f6301000 {
 			qcom,vmid = <QCOM_SCM_VMID_MSS_MSA>;
 		};
 	};
 
 	battery: battery {
 		compatible = "simple-battery";
 
 		charge-full-design-microamp-hours = <4000000>;
+		charge-term-current-microamp = <200000>;
 		voltage-min-design-microvolt = <3400000>;
 		voltage-max-design-microvolt = <4400000>;
+		operating-range-celsius = <0 60>;
+		alert-celsius = <15 45>;
 	};
 
 	vreg_s4a_1p8: vreg-s4a-1p8 {
 		compatible = "regulator-fixed";
 		regulator-name = "vreg_s4a_1p8";
 
 		regulator-min-microvolt = <1800000>;
 		regulator-max-microvolt = <1800000>;
@@ -391,16 +394,24 @@ &pmi8998_wled {
 };
 
 &pmi8998_charger {
 	monitored-battery = <&battery>;
 
 	status = "okay";
 };
 
+&pmi8998_fg {
+	monitored-battery = <&battery>;
+	power-supplies = <&pmi8998_charger>;
+	qcom,ibatt-sensing-source = "batfet-smb";
+
+	status = "okay";
+};
+
 &pmi8998_flash {
 	status = "okay";
 
 	led-0 {
 		function = LED_FUNCTION_FLASH;
 		color = <LED_COLOR_ID_WHITE>;
 		led-sources = <1>;
 		led-max-microamp = <500000>;

-- 
2.55.0

