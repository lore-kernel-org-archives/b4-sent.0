From: Marco Mattiolo <marco.mattiolo@runbox.com>
Date: Fri, 04 Dec 2026 23:13:16 +0100
Subject: [PATCH 5/5] arm64: dts: qcom: sdm845-google-crosshatch: Add
 touchscreen support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-crosshatch_touchscreen-v1-5-9f76ff10eab1@runbox.com>
References: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
In-Reply-To: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1280;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=A/mIpOH6q3GZRayGPmGnL6X94IaX0oV37B7faMDObrI=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrEzsAfAWGorP1zG28xCcOKEsjJ0hfLSNbWHsMp
 isHLhr86WWJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCaxM7AAAKCRBzj5cqntfF
 x77PD/9bhbbjv5WbLWxcpW9QKiikuVP0SMaohOZy/5JFsf5et5O+ef/kial0y9Y5JPBCZv/YV1K
 zGWGTR64kdYF0lmWoaDk8nQ21B+RvXpWeEIJ5HY1E16Cz/7kxk8GiPFaQnldjk3oiInwfbBsVZI
 btVjpndW1tZWK1dUp64MGmrkRHAdlzbh0XXENwgPl5KHJILU/mDAfvJ2dRdptZa3d6qmuZvoTYu
 2FfsUo8nBYhRoH6xZel8WepVt3Hx6l7QmXPOQAwv69mYSh5cqmyooMBAnu+NBEUt0hHGqQwAOQv
 W3BTrD+IP1whEBdtaz5f1wke5OEcDK9zh9h7VriFoS8sYQPQiIZWCsGXZ9v1NK1U+N5Unwq7BVn
 YJMQMyENVvGDkzhx2l8N47SwYxcyrMlvmwGLtxuHnvKKWECp5H8Yyxwpdz3JrYGUDHBJ3Ca2BoR
 5j/Hzw4V5Btnk8IiyRl04L59htfKCmar2kmUKZPuA0rZcKLhPWq88pGYSZ6bnGqcutYJFiQHRic
 GDKcO7ETHpCWHVbkTB+u7yp4bxB822Qh9woP+al7yCR7Dymf+E0aY3UIZs535xnxp0Qx9e/ffQc
 3n7z2+UdowDu4QC2luu+EjDaQ+5qzDPMJEWpSNh4Mmbh6tMEnyKhAIqkzPg9y94pRQ5P+fhNN/q
 3NUhLdWQqF2ZgOQ==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add support for the Samsung S6SY761X touchscreen controller connected
on I2C bus.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
 .../boot/dts/qcom/sdm845-google-crosshatch.dts     | 23 +++++++++++++++++++---
 1 file changed, 20 insertions(+), 3 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
index 2a81ca1d00b1..7550a0b1041d 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-crosshatch.dts
@@ -26,9 +26,26 @@ &framebuffer0 {
 	stride = <(1440 * 4)>;
 };
 
-&mdss {
-	/* Disable for now so simple-framebuffer continues working */
-	status = "disabled";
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
 };
 
 &wifi {

-- 
2.53.0

