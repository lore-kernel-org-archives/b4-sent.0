From: David Heidelberg <david@ixit.cz>
Date: Tue, 08 Dec 2026 17:44:33 +0100
Subject: [PATCH 1/2] arm64: dts: qcom: sdm845-google: Add MAX17201 fuel
 gauge
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-pixel3-max1720x-v1-1-827edcc51ca5@ixit.cz>
References: <20261208-pixel3-max1720x-v1-0-827edcc51ca5@ixit.cz>
In-Reply-To: <20261208-pixel3-max1720x-v1-0-827edcc51ca5@ixit.cz>
To: Sebastian Reichel <sre@kernel.org>, 
 Dimitri Fedrau <dimitri.fedrau@liebherr.com>, 
 Dimitri Fedrau <dima.fedrau@gmail.com>, 
 Thomas Antoine <t.antoine@uclouvain.be>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Sebastian Reichel <sebastian.reichel@collabora.com>, 
 linux-pm@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2208; i=david@ixit.cz;
 h=from:subject:message-id; bh=LquefT7qnzArWySkHdzsR0ankYZpRv07oFZ8lxVgbnc=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGDP1+PjTBIloflcQISVIlfFTec0k+VVgB4hV+
 +KLYIMY9HeJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxgz9QAKCRBgAj/E00kg
 clSLD/wPtk2hCNWzWFZDaOxihnTHKT0MkOPa526yfy4lEmCxAXHHCdow0eHaYHTT/avHUqI+72t
 B08fdKTBZfDkPJX2iVCD4ohqy3h+Ye5ZLBGT9m3iAXQflFs5EtT4Terg6MFnIMOBeODedLUBUeV
 Yyptqwq/Mk48F5hzwvb9a5tT/oYTsqRT4Ff4/TFTx8PWbS38tA9WEHwPHv5wONmmz0ceL0VUudu
 h8G8S6jwfvWQgDBxnKnObCU/2X5eHmAAKqGgfZMpCFkUDT1A/WObIgdjz/QAf39KrWVrh+NyDe9
 OQ6kvPAE2QPd111W+jxTHC6A8QjuvaIr8lIWAcgriVEbLzrFVkkj2+cjAOUDBrGBlFT+hGIO0u/
 JZPly3M3d14Pq/7H68LJcgtiJ3It8528ltx1N7dmCO80s5BVAcqUeNFJoUul0fBjykAk+cdJH9M
 TqmtWyWBF3oalFVA70yTHPylGkR9AIKfS8J1G2khYErJ9O2Vdh9R5urXXxYlD5q8Ykby1G+zS9o
 XH1EOZdszlifALr+Wcz7FoPJez8q9FCo+RRvP+rSvARrhzJfgQMVSao9i1l1hWH91XV7zyLT/OJ
 32604kLgP/HQObFbQQc7OotXDB8QGqXcCssfIIGPfCPUxxZzcb5D+2P62uWJ/8/+wmXgFWL03Tu
 m9mi+/xmvBoPnXw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Both the Pixel 3 and 3 XL have a Maxim MAX17201 fuel gauge.

Enable i2c and configure the fg interrupt pins, and describe the
MAX17201 node linked to the battery and PMI8998 charger.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 30 ++++++++++++++++++++++
 1 file changed, 30 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
index d811f7cf35e48..a85e783437e9f 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
@@ -549,16 +549,34 @@ nfc@28 {
 		firmware-gpios = <&tlmm 79 GPIO_ACTIVE_HIGH>;
 
 		pinctrl-0 = <&nfc_default>;
 		pinctrl-names = "default";
 	};
 };
 
 &i2c12 {
+	clock-frequency = <400000>;
+
+	status = "okay";
+
+	fuel-gauge@36 {
+		compatible = "maxim,max17201";
+		reg = <0x36>, <0x0b>;
+		reg-names = "m5", "nvmem";
+
+		interrupts-extended = <&tlmm 62 IRQ_TYPE_LEVEL_LOW>;
+
+		pinctrl-0 = <&fg_int_default>;
+		pinctrl-names = "default";
+
+		monitored-battery = <&battery>;
+		power-supplies = <&pmi8998_charger>;
+	};
+
 	/* Bottom spkr (right) CS35L36 @ 40 */
 
 	/* Top spkr (left) CS35L36 @ 41 */
 };
 
 &ipa {
 	firmware-name = "qcom/sdm845/Google/blueline/ipa_fws.mbn";
 	memory-region = <&ipa_fw_mem>;
@@ -640,30 +658,42 @@ &qupv3_id_1 {
 	status = "okay";
 };
 
 &qup_i2c2_default {
 	drive-strength = <2>;
 	bias-disable;
 };
 
+&qup_i2c12_default {
+	drive-strength = <2>;
+	bias-disable;
+};
+
 &qup_uart9_rx {
 	drive-strength = <2>;
 	bias-pull-up;
 };
 
 &qup_uart9_tx {
 	drive-strength = <2>;
 	bias-disable;
 };
 
 &tlmm {
 	gpio-reserved-ranges = < 0 4>, /* SPI (Intel MNH Pixel Visual Core) */
 			       <81 4>; /* SPI (most likely Fingerprint Cards FPC1075) */
 
+	fg_int_default: fg-int-default-state {
+		pins = "gpio62";
+		function = "gpio";
+		drive-strength = <2>;
+		bias-pull-up;
+	};
+
 	panel_default: panel-default-state {
 		reset-pins {
 			pins = "gpio6";
 			function = "gpio";
 			drive-strength = <8>;
 			bias-disable;
 		};
 

-- 
2.55.0

