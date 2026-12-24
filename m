From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 02:07:23 -0600
Subject: [PATCH] arm64: dts: qcom: qcs8550-ayntec-common: Enable macro keys
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-qcs8550-ayn-macro-keys-v1-1-675775c75940@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MUQqDMAwA0KuEfBuowTrXqww/si7OMFa3BkQR7
 z7YO8A70LWaOiY4sOpqbkvBBG0DmGcpTyV7YALkwH3L3NE3+xBjINkLvSXXhV66O+U4XTq5h/4
 qjA3gp+pk2z++jef5A2L2pqJoAAAA
X-Change-ID: 20261224-qcs8550-ayn-macro-keys-c5f74ab069a2
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798099648; l=3287;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=ivJjk2vKyU4UGxt9crN4Li4/j04Ieqzbhs8KGq+heB4=;
 b=tNtG4O2RJzo0t8LSxcU7mfesxmaIwhO+TxrR50xtnQF4H/E1Oc8PUhwdBTRa7pujAEMaCoWZl
 YBFm/l/b40mA70ygu4GjP7pxPZeMTdgj70UVJH9qxCwFK/EqoYTwZDm
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

There are two macro keys, M1 and M2, on all known variants except the
Odin 2 Mini and Thor. On the official os, these are intended to be
remapped in userspace to gamepad buttons. As these are gpio-keys at the
hardware level, assign them to normally unused function keys, similar
to what the Thor AYN key does.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 .../arm64/boot/dts/qcom/qcs8550-ayntec-common.dtsi | 32 +++++++++++++++++++++-
 .../boot/dts/qcom/qcs8550-ayntec-odin2mini.dts     |  8 ++++++
 arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts   |  4 +++
 3 files changed, 43 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-common.dtsi b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-common.dtsi
index e84a7154c688c..b1978f84d9ead 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-common.dtsi
@@ -40,9 +40,25 @@ qcom_tzlog: chosen {
 	gpio_keys: gpio-keys {
 		compatible = "gpio-keys";
 
-		pinctrl-0 = <&volume_up_n>;
+		pinctrl-0 = <&volume_up_n>, <&key_m1_n>, <&key_m2_n>;
 		pinctrl-names = "default";
 
+		key-m1 {
+			label = "M1 Key";
+			debounce-interval = <15>;
+			gpios = <&tlmm 57 GPIO_ACTIVE_LOW>;
+			linux,code = <KEY_F22>;
+			linux,can-disable;
+		};
+
+		key-m2 {
+			label = "M2 Key";
+			debounce-interval = <15>;
+			gpios = <&tlmm 58 GPIO_ACTIVE_LOW>;
+			linux,code = <KEY_F23>;
+			linux,can-disable;
+		};
+
 		key-volume-up {
 			label = "Volume Up";
 			debounce-interval = <15>;
@@ -1596,6 +1612,20 @@ ts_p_int_sleep: ts-p-int-sleep-state {
 		drive-strength = <2>;
 	};
 
+	key_m1_n: key-m1-n-state {
+		pins = "gpio57";
+		function = "gpio";
+		bias-pull-up;
+		output-disable;
+	};
+
+	key_m2_n: key-m2-n-state {
+		pins = "gpio58";
+		function = "gpio";
+		bias-pull-up;
+		output-disable;
+	};
+
 	wlan_en: wlan-en-state {
 		pins = "gpio80";
 		function = "gpio";
diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-odin2mini.dts b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-odin2mini.dts
index cc894bdd0c902..a9a94e372b2dd 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-odin2mini.dts
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-odin2mini.dts
@@ -25,6 +25,14 @@ vdd_disp_2v8: vdd-disp-2v8-regulator {
 	};
 };
 
+/* No macro keys on this device */
+&gpio_keys {
+	pinctrl-0 = <&volume_up_n>;
+
+	/delete-node/ key-m1;
+	/delete-node/ key-m2;
+};
+
 /* There is an hdmi bridge on i2c_hub_0@48, but it is not currently supported */
 
 &remoteproc_adsp {
diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts
index 7683911914be3..07aa7d5e46219 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts
@@ -102,6 +102,10 @@ &display_panel {
 &gpio_keys {
 	pinctrl-0 = <&volume_up_n &key_ayn_n>;
 
+	/* No macro keys on this device */
+	/delete-node/ key-m1;
+	/delete-node/ key-m2;
+
 	key-ayn {
 		label = "AYN Key";
 		debounce-interval = <15>;

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261224-qcs8550-ayn-macro-keys-c5f74ab069a2

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

