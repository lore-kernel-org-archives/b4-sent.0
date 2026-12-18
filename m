From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 18 Dec 2026 10:20:12 +0700
Subject: [PATCH] arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: add the lower
 panel 1.8V supply
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-pocketds-panel-1p8-v1-1-41a5f6e76983@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrDtgRvGnVykuNBl12hJDRktBv
 LuxXX6L93ZQjsIK92yHyB9RWXyCuWVg595PjOKSgXKqDJkGw2JfvDrF0Ht+owkNFmSprtrWjVR
 CCkPkUb6/6aP7W7fhyXa9TnAcJ7FlvSJ2AAAA
X-Change-ID: 20261218-pocketds-panel-1p8-32c27699df24
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Teguh Sobirin <teguh@sobir.in>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797564013; l=2181;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=MLiij4m8StPkapzBBZankP2dnfkwaBGUPFRKgIlVKgk=;
 b=k+yuEqVuFh0k4+tPvBMg0UGhxUpB4Ks5drOsahQnU5tybev9z+gMh80Dfmr1M1Gtkcru5jQi/
 DfKJ+iYVXM8ChsQ2UTJwLlmNEqky1mQ/ajvS/b2GDZVvoRPJa1+VIpl
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

GPIO 41 switches the 1.8V rail of the lower panel, and the TCA6408 does
not answer on I2C when it is off. The bootloader can leave it off, so
describe it and keep it always on.

Fixes: b1d387319cdf ("arm64: dts: qcom: qcs8550: add basic devicetree for Ayaneo Pocket DS gaming console")
Assisted-by: Claude:claude-fable-5-2
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Tested on the device, as a devicetree change on top of a 7.4 kernel.
---
 .../boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts     | 25 ++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
index 72c81667c085..38ce39b34ef2 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts
@@ -314,6 +314,22 @@ upd720201_vdd33_reg: upd720201-vdd33-regulator {
 		pinctrl-names = "default";
 	};
 
+	vreg_panel1_1p8: panel1-1p8-regulator {
+		compatible = "regulator-fixed";
+
+		regulator-name = "panel1_1p8";
+		regulator-min-microvolt = <1800000>;
+		regulator-max-microvolt = <1800000>;
+
+		gpios = <&tlmm 41 GPIO_ACTIVE_HIGH>;
+		enable-active-high;
+		regulator-always-on;
+		regulator-boot-on;
+
+		pinctrl-0 = <&panel1_1p8_en>;
+		pinctrl-names = "default";
+	};
+
 	vreg_panel1_iovcc: panel1-iovcc-regulator {
 		compatible = "regulator-fixed";
 
@@ -323,6 +339,8 @@ vreg_panel1_iovcc: panel1-iovcc-regulator {
 
 		gpios = <&tca6408 0 GPIO_ACTIVE_HIGH>;
 		enable-active-high;
+
+		vin-supply = <&vreg_panel1_1p8>;
 	};
 
 	vdd_fan_5v0: vdd-fan-5v0-regulator {
@@ -1555,6 +1573,13 @@ fan_int: fan-int-state {
 		bias-pull-up;
 	};
 
+	panel1_1p8_en: panel1-1p8-en-state {
+		pins = "gpio41";
+		function = "gpio";
+		drive-strength = <2>;
+		bias-disable;
+	};
+
 	upd720201_avdd33: upd720201-avdd33-state {
 		pins = "gpio10";
 		function = "gpio";

---
base-commit: 7689e5ba871e9f586cf016f475187f3a31f645bd
change-id: 20261218-pocketds-panel-1p8-32c27699df24

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

