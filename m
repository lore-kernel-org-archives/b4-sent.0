From: David Heidelberg <david@ixit.cz>
Date: Thu, 10 Dec 2026 00:07:23 +0100
Subject: [PATCH v10 1/2] arm64: dts: qcom: sdm845-google: Group touchscreen
 pins, add mode-switch pin
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-stmfts5-v10-1-e3b112c55617@ixit.cz>
References: <20261210-stmfts5-v10-0-e3b112c55617@ixit.cz>
In-Reply-To: <20261210-stmfts5-v10-0-e3b112c55617@ixit.cz>
To: Abel Vesa <abelvesa@kernel.org>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Bjorn Andersson <andersson@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Henrik Rydberg <rydberg@bitmath.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, Rob Herring <robh@kernel.org>
Cc: Petr Hodina <petr.hodina@protonmail.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-stm32@st-md-mailman.stormreply.com, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@hotmail.it>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1905; i=david@ixit.cz;
 h=from:subject:message-id; bh=CHmiKsc3WT1MP3L8hh4ewze42NWey31LhaccXhjGdTg=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGd8s3AABz/pIjD/ITUK99aZ+0ZbHc5IhYxVYW
 SGQfLOt6ImJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxnfLAAKCRBgAj/E00kg
 ctHkEACQvWFtQmDzkTudeo+SB6lLtlfJOJOhXIgb0el6qPenMnK1PPrgiZb2G2weMn0pLvBSEvD
 3OCR+ETg1cngdoKBuyUPrNzjhKSzj7Zq0jKKShAkWXl2yg/KoYQbNuFpKkZkxdZalpEfBwjzRVk
 fEV9XcB3jRdEcrF5ivt23iOmFwha/STkOowo3sHQ3ipw7fz4r+4gV3+zY4yFeoliqFcvOBnugY9
 CUZ8Kp+D3n4N1wJv6uZhgYxa5n0tEgEwGmH0XB2UHRMXWcI6OqkKGFn19FwtLOmwZGG5vmnLUQB
 J7mn3/164E3ebXaa8AX6n6Nw14jztP4OgQO9mBM/L9+bsHK83vN+xzhnoVgSdJoslmwn1nc9gXJ
 +DcWkW4o0tB6fodY5GmQ00+9ijK6pK0ge6c2kbfopTfhXjPRugbqTDf20TNTzoMcvJW1OSYAiQ1
 PsPt5Icfiag62LZfa78KdgAtg1XV6eQMb8genH746cmanMcSYQjeVhAqnRFTsRJgBVCXCWMqx5c
 gUJ1enQvAOoYJnj7QMhjFm3NhzqIr6rvL9T9HOf9A3Ebao8x751h8WBXO9olIcOvnxJzgd0lAOn
 00CI1lO3WGLhzYyjk0iOw9w3CDsVfzDluz2L12GtL9GP9x869RMgLbau9+Tt1AbE6XJn5a1Uwto
 4bawCePEnRP94FQ==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Marco Mattiolo <marco.mattiolo@hotmail.it>

Pixel 3 and Pixel 3 XL use different touchscreen controllers on the same
pins: reset on gpio99, interrupt on gpio125, and the AP/SLPI I2C bus
switch on gpio136. Move the reset and interrupt pin configuration into a
single touchscreen-default-state, add the switch pin to it, and use the
grouped state on blueline.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@hotmail.it>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 31 ++++++++++++++--------
 1 file changed, 20 insertions(+), 11 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
index d811f7cf35e48..9a5ff3babc6e4 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
@@ -722,28 +722,37 @@ cam_front_aux_avdd_default: cam-avdd-aux-default-state {
 
 	cam_front_reset_default: cam-front-reset-default-state {
 		pins = "gpio21";
 		function = "gpio";
 		drive-strength = <2>;
 		bias-disable;
 	};
 
-	touchscreen_reset: ts-reset-state {
-		pins = "gpio99";
-		function = "gpio";
-		drive-strength = <8>;
-		bias-pull-up;
-	};
+	touchscreen_default: touchscreen-default-state {
+		reset-pins {
+			pins = "gpio99";
+			function = "gpio";
+			drive-strength = <8>;
+			bias-pull-up;
+		};
 
-	touchscreen_pins: ts-pins-gpio-state {
-		pins = "gpio125";
-		function = "gpio";
-		drive-strength = <2>;
-		bias-disable;
+		irq-pins {
+			pins = "gpio125";
+			function = "gpio";
+			drive-strength = <2>;
+			bias-disable;
+		};
+
+		switch-pins {
+			pins = "gpio136";
+			function = "gpio";
+			drive-strength = <2>;
+			bias-disable;
+		};
 	};
 };
 
 &uart6 {
 	pinctrl-0 = <&qup_uart6_4pin>;
 
 	status = "okay";
 

-- 
2.55.0

