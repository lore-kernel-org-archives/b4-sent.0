From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:49:29 +0000
Subject: [PATCH v2] ARM: dts: qcom: msm8974-hammerhead: Fix the IMU mount
 matrix
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-hammerhead-imu-mount-matrix-v2-1-36ae38048f22@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PTQ6CMBCFr2K6dtQW+dGV9zAspjDYMWkxbSEYw
 t2l6AFcfpOX772ZRSDPFMR1NwtPIwfu3QpqvxONQfcg4HZloU6qkFIp0GcwaC15Q9gC2wFsP7g
 IFqPnCTKNWKmsLPMcxSp5eep42gru9ZfDoJ/UxGRNCY2BQHt0jUmnhEdHU4Rf5SmFDIfY+/c2c
 5RJ9veiUYKEDrMqL2RLlwZv5NanD9yLelmWD4K5adYCAQAA
X-Change-ID: 20261122-b4-hammerhead-imu-mount-matrix-3baa8237755a
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Luca Weiss <luca@lucaweiss.eu>, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839372; l=2627;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=hOmBDpp+C8M7wx9L/fmETpLY+agkJVS1khF5ozF1Yq0=;
 b=Q0+WZjfi83dj6vwR2E3jT7LCBYGMAh5qcl80CXj6lKfW9rVEXO9fH1m8IAkAidv9tM8NO0ty+
 QXBYmCdnv8OB/vgEPVssMfAT4tXaDDViMOyCGi5fan3TOfYXnEmgYao
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MPU6515 mount matrix is the negative of the axis mapping in LG's
hammerhead device tree:

	axis_map_x = <1>; axis_map_y = <0>; axis_map_z = <2>;
	negate_x = <0>;   negate_y = <0>;   negate_z = <1>;

that is x = y_raw, y = x_raw, z = -z_raw, while the current matrix
gives x = -y_raw, y = -x_raw, z = z_raw. With every axis inverted, a
phone lying face up reads -1 g on z, and one held upright in portrait
reads -1 g on y, so userspace rotates the screen to 180 degrees when
the phone is held normally.

The current matrix also has determinant -1, a reflection, which no
physical mounting can produce. The vendor mapping is a rotation and
gives +1 g out of the screen when lying face up, as
Documentation/devicetree/bindings/iio/mount-matrix.txt expects.

Tested on a Nexus 5 running a 6.16-based kernel with only the matrix
changed in its DTB. With the matrix applied, the accelerometer reads
+9.7 m/s^2 on y held upright, +9.7 and -9.7 on x held sideways, and
+9.4 to +10.0 on z lying face up, and the screen is rotated correctly
in each case. With the old matrix, portrait is shown upside down.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Fixes: 73c9729f0fb5 ("ARM: dts: qcom: msm8974-hammerhead: add mount matrix for IMU")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Changes in v2:
- Changelog only: the readings are with the matrix applied; no distro or daemon names
- Sent under my real name; v1 went out as EMCP333 (Bjorn, Konrad)
- Link to v1: https://lore.kernel.org/r/20261122-b4-hammerhead-imu-mount-matrix-v1-1-fa38561de9ca@enser.io
---
 arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
index e34d7b864e30..9128c6612527 100644
--- a/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
+++ b/arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts
@@ -213,9 +213,9 @@ mpu6515@68 {
 		pinctrl-names = "default";
 		pinctrl-0 = <&mpu6515_pin>;
 
-		mount-matrix = "0", "-1", "0",
-				"-1", "0", "0",
-				"0", "0", "1";
+		mount-matrix = "0", "1", "0",
+				"1", "0", "0",
+				"0", "0", "-1";
 
 		i2c-gate {
 			#address-cells = <1>;

---
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20261122-b4-hammerhead-imu-mount-matrix-3baa8237755a

Best regards,
--  
Erik Peterson <emcp@enser.io>

