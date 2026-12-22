From: Anuj Tripathi <anuj.tripathi@oss.qualcomm.com>
Date: Tue, 22 Dec 2026 17:36:55 +0530
Subject: [PATCH 1/2] arm64: dts: qcom: mahua: Fix GPUSS 2-4 thermal zones
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-mahua_kalambo_dt_changes-v1-1-021a4fa31b3b@oss.qualcomm.com>
References: <20261222-mahua_kalambo_dt_changes-v1-0-021a4fa31b3b@oss.qualcomm.com>
In-Reply-To: <20261222-mahua_kalambo_dt_changes-v1-0-021a4fa31b3b@oss.qualcomm.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, anuj.tripathi@oss.qualcomm.com, 
 manaf.pallikunhi@oss.qualcomm.com, gaurav.kohli@oss.qualcomm.com
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797941218; l=2246;
 i=anuj.tripathi@oss.qualcomm.com; s=20261222; h=from:subject:message-id;
 bh=V3/1iwrCHq/vFnHT3hivBLqLaqwqc3dGgXLkeQJWArk=;
 b=333CTl4TUKB/gxS8BBoeIiF2Nj9h6RZR/nllkJGxt3PvR2m2vDVted39N8X4itic98OA5rbqT
 d19e73Aaz2FA/KYdVhs9xR8SSgXmTUsj/A2tPamVn9HCgyQB6uKe5SA
X-Developer-Key: i=anuj.tripathi@oss.qualcomm.com; a=ed25519;
 pk=1JuZ92kX+aAIZW1F95wqhbVN5B1IIE+XmkGFlma26bw=
X-Endpoint-Received: by B4 Relay for anuj.tripathi@oss.qualcomm.com/20261222 with auth_id=1961
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The gpuss-2/3/4 thermal zones are specific to Mahua and are not
inherited from Glymur, so they were never wired up for GPU throttling.

Add GPU cooling bindings to these thermal zones, similar to the other
GPU thermal zones.

Signed-off-by: Anuj Tripathi <anuj.tripathi@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/mahua.dtsi | 45 +++++++++++++++++++++++++++++--------
 1 file changed, 36 insertions(+), 9 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/mahua.dtsi b/arch/arm64/boot/dts/qcom/mahua.dtsi
index e7141f8c9e0d..a3cbb7e3aa98 100644
--- a/arch/arm64/boot/dts/qcom/mahua.dtsi
+++ b/arch/arm64/boot/dts/qcom/mahua.dtsi
@@ -349,13 +349,22 @@ &thermal_video_0 {
 
 &thermal_zones {
 	gpuss-2-thermal {
+		polling-delay-passive = <100>;
+
 		thermal-sensors = <&tsens5 12>;
 
+		cooling-maps {
+			map0 {
+				trip = <&gpuss2_alert0>;
+				cooling-device = <&gpu THERMAL_NO_LIMIT THERMAL_NO_LIMIT>;
+			};
+		};
+
 		trips {
-			trip-point0 {
-				temperature = <90000>;
+			gpuss2_alert0: trip-point0 {
+				temperature = <95000>;
 				hysteresis = <5000>;
-				type = "hot";
+				type = "passive";
 			};
 
 			gpuss-2-critical {
@@ -367,13 +376,22 @@ gpuss-2-critical {
 	};
 
 	gpuss-3-thermal {
+		polling-delay-passive = <100>;
+
 		thermal-sensors = <&tsens5 13>;
 
+		cooling-maps {
+			map0 {
+				trip = <&gpuss3_alert0>;
+				cooling-device = <&gpu THERMAL_NO_LIMIT THERMAL_NO_LIMIT>;
+			};
+		};
+
 		trips {
-			trip-point0 {
-				temperature = <90000>;
+			gpuss3_alert0: trip-point0 {
+				temperature = <95000>;
 				hysteresis = <5000>;
-				type = "hot";
+				type = "passive";
 			};
 
 			gpuss-3-critical {
@@ -385,13 +403,22 @@ gpuss-3-critical {
 	};
 
 	gpuss-4-thermal {
+		polling-delay-passive = <100>;
+
 		thermal-sensors = <&tsens5 14>;
 
+		cooling-maps {
+			map0 {
+				trip = <&gpuss4_alert0>;
+				cooling-device = <&gpu THERMAL_NO_LIMIT THERMAL_NO_LIMIT>;
+			};
+		};
+
 		trips {
-			trip-point0 {
-				temperature = <90000>;
+			gpuss4_alert0: trip-point0 {
+				temperature = <95000>;
 				hysteresis = <5000>;
-				type = "hot";
+				type = "passive";
 			};
 
 			gpuss-4-critical {

-- 
2.43.0

