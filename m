From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Sat, 12 Dec 2026 19:23:21 +0100
Subject: [PATCH v2 5/5] arm64: dts: qcom: sdm845-google-crosshatch: Add
 touchscreen support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-crosshatch_touchscreen-v2-5-fddfb2c4ab62@runbox.com>
References: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
In-Reply-To: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1246;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=IMubtfzlEBNOSh105k0HdzxS7Wdj9cb1km99tTFMfL0=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrHZEhxAUpMNJ9bLb6r9jSz56Hc6Fj6Bni6/SZA
 pIIVKURnnaJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCax2RIQAKCRBzj5cqntfF
 x8+5EACNXrgWNA2jwcycIR6eKeboF6PRq0dAw93UWgSNwjNwsJ54w4axk0CQDH671yQE63Q4Ble
 PMNn8DztQ/O1Mx3LqCTPXfa/9Uz1jIvClb54050GVppHT/6M1hU0OJd1N7ci53t7cpZxFE5NOjG
 jJGKNaOglUiuyWUrfxbQsAug2OVfBWiZ2cAX+XYSKdHgAC2xYefNDoSl1UrgHm3tdtndfhwdF+I
 StTLdAIYaesYSYuhdLnrMghU/lQOcirFOPHHjusgEdHlhEqbHvfxmAI97Jr3A1faZxmX3fAA2IE
 eOhz97e3d6VPqoGUSmTGls51/TI2MkVcgQXx5779AUuPpnQk70rz2SwyKWWjA41x2nazXei/CzL
 PajBavOyvIGmPv4FMRT1YAZ6oNl7r7HHH/594UxnleXwU5B1omVo3Yu8iGZyXqtHlarBMrYxqHj
 qcM1t1LmSI4r97rcPdk53FdQGZb9iBv3DlYiWHVr+qfaEYkKTcpZSutCbFb6FrLOfLSlhd74Vk1
 LZObMKCwROjIUpF+Idjgr5RboRHIo6Snpre+z84vG5iztoSh4Qv9HrLG0DX/1SbzY+W2UbDY5om
 n6oym7699XnfUekT++aaqx23vd5ZucDOReyRIRYz0bU971gIUEUQR4Mtm9a5R+Gw6wPlGERzjEK
 nIlQiSoV89S7B8g==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for the Samsung S6SY761X touchscreen controller connected
on I2C bus.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
 .../boot/dts/qcom/sdm845-google-crosshatch.dts     | 22 ++++++++++++++++++++++
 1 file changed, 22 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
index 3b788757b7303..17b09df49998d 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
@@ -21,6 +21,28 @@ &framebuffer0 {
 	stride = <(1440 * 4)>;
 };
 
+&i2c2 {
+	clock-frequency = <400000>;
+
+	status = "okay";
+
+	touchscreen@48 {
+		compatible = "samsung,s6sy761";
+		reg = <0x48>;
+
+		interrupts-extended = <&tlmm 125 IRQ_TYPE_LEVEL_LOW>;
+
+		pinctrl-0 = <&touchscreen_default>;
+		pinctrl-names = "default";
+
+		reset-gpios = <&tlmm 99 GPIO_ACTIVE_LOW>;
+		mode-switch-gpios = <&tlmm 136 GPIO_ACTIVE_HIGH>;
+
+		avdd-supply = <&vreg_l19a_3p3>;
+		vdd-supply = <&vreg_l14a_1p8>;
+	};
+};
+
 &ibb {
 	regulator-min-microvolt = <4600000>;
 	regulator-max-microvolt = <6000000>;

-- 
2.53.0

