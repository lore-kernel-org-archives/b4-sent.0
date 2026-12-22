From: Erik Peterson <emcp@enser.io>
Date: Tue, 22 Dec 2026 23:42:56 +0000
Subject: [PATCH v3 1/4] ARM: dts: qcom: msm8974-hammerhead: Power the IMU
 from lvs1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-hammerhead-imu-mount-matrix-v3-1-46aa9bf73c9d@enser.io>
References: <20261222-b4-hammerhead-imu-mount-matrix-v3-0-46aa9bf73c9d@enser.io>
In-Reply-To: <20261222-b4-hammerhead-imu-mount-matrix-v3-0-46aa9bf73c9d@enser.io>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Brian Masney <masneyb@onstation.org>, 
 Luca Weiss <luca@lucaweiss.eu>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797982979; l=1356;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=pNjQK7clfKsnS872ubze5piuGfI7Huo0Lt+H9G3Ge2E=;
 b=yaK4lM30o+kzIXVd3ldvq5KcfihyQK43oGr9ys2AKg573Ca4GWEZE/g/rdgSnT8+ZJ2h6KIoi
 WJyrguERavWBbEQnYjwWd2fxV1gzpUhujZ2szCEB029LlADuSbD69+1
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MPU6515 never probes: it does not acknowledge the WHO_AM_I read and
the probe fails with -ENXIO. The AK8963 and BMP280 behind its I2C gate
are missing as a result.

LG's device tree powers the MPU6515 from pm8941 lvs1 alone, but this node
only names lvs1 as vddio-supply. The driver waits 100 ms for the chip to
power up after enabling vdd, which here is a dummy regulator, and only
3 to 5 ms after enabling vddio. That is too short.

Name lvs1 as vdd-supply too, so that the 100 ms wait covers it.

Fixes: fe8d81fe7d9a ("ARM: dts: qcom: msm8974-hammerhead: add device tree bindings for mpu6515")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
 arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts | 1 +
 1 file changed, 1 insertion(+)

diff --git a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
index e34d7b864e30..f26111628c24 100644
--- a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
+++ b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
@@ -208,6 +208,7 @@ mpu6515@68 {
 		compatible = "invensense,mpu6515";
 		reg = <0x68>;
 		interrupts-extended = <&tlmm 73 IRQ_TYPE_EDGE_FALLING>;
+		vdd-supply = <&pm8941_lvs1>;
 		vddio-supply = <&pm8941_lvs1>;
 
 		pinctrl-names = "default";

-- 
2.56.1

