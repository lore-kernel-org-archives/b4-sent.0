From: Anuj Tripathi <anuj.tripathi@oss.qualcomm.com>
Date: Tue, 22 Dec 2026 17:36:56 +0530
Subject: [PATCH 2/2] arm64: dts: qcom: kalambo: Drop absent thermal zones
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-mahua_kalambo_dt_changes-v1-2-021a4fa31b3b@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797941218; l=7098;
 i=anuj.tripathi@oss.qualcomm.com; s=20261222; h=from:subject:message-id;
 bh=fmXbscoRc0YzMbCS8ZWeG662wzVkdRKoJxe3bs2BJMc=;
 b=QrKRArDNkI9Yj2Em0rYvNZfQ/EsWS4gcLu+74gnyqpNH2wi7Oz5OUTCbyoH2B75GaaAHKamac
 KjialS+jxd0CQGXlcyAQENKr9+rjHFz8F7nBdEZx/Ks70uufdwO2mMQ
X-Developer-Key: i=anuj.tripathi@oss.qualcomm.com; a=ed25519;
 pk=1JuZ92kX+aAIZW1F95wqhbVN5B1IIE+XmkGFlma26bw=
X-Endpoint-Received: by B4 Relay for anuj.tripathi@oss.qualcomm.com/20261222 with auth_id=1961
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Kalambo does not have tsens2 and tsens3, so those nodes are deleted
along with the thermal zone nodes that reference them. The GPU zones
gpu-2-x and gpuss-2/3/4 added by Mahua are not present either.

Also limit tsens5 to the sensors present on Kalambo and move the
gpuss-0/1 thermal zones to their Kalambo sensor channels.

Signed-off-by: Anuj Tripathi <anuj.tripathi@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/glymur.dtsi  | 42 +++++++++++++++++------------------
 arch/arm64/boot/dts/qcom/kalambo.dtsi | 41 ++++++++++++++++++++++++++++++++++
 arch/arm64/boot/dts/qcom/mahua.dtsi   |  6 ++---
 3 files changed, 65 insertions(+), 24 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/glymur.dtsi b/arch/arm64/boot/dts/qcom/glymur.dtsi
index 2e347c7e8f43..6d438ff39f02 100644
--- a/arch/arm64/boot/dts/qcom/glymur.dtsi
+++ b/arch/arm64/boot/dts/qcom/glymur.dtsi
@@ -9144,7 +9144,7 @@ video-1-critical {
 			};
 		};
 
-		aoss-2-thermal {
+		thermal_aoss_2: aoss-2-thermal {
 			thermal-sensors = <&tsens2 0>;
 
 			trips {
@@ -9156,7 +9156,7 @@ aoss-2-critical {
 			};
 		};
 
-		cpu-1-0-0-thermal {
+		thermal_cpu_1_0_0: cpu-1-0-0-thermal {
 			thermal-sensors = <&tsens2 1>;
 
 			trips {
@@ -9168,7 +9168,7 @@ cpu-1-0-0-critical {
 			};
 		};
 
-		cpu-1-0-1-thermal {
+		thermal_cpu_1_0_1: cpu-1-0-1-thermal {
 			thermal-sensors = <&tsens2 2>;
 
 			trips {
@@ -9180,7 +9180,7 @@ cpu-1-0-1-critical {
 			};
 		};
 
-		cpu-1-1-0-thermal {
+		thermal_cpu_1_1_0: cpu-1-1-0-thermal {
 			thermal-sensors = <&tsens2 3>;
 
 			trips {
@@ -9192,7 +9192,7 @@ cpu-1-1-0-critical {
 			};
 		};
 
-		cpu-1-1-1-thermal {
+		thermal_cpu_1_1_1: cpu-1-1-1-thermal {
 			thermal-sensors = <&tsens2 4>;
 
 			trips {
@@ -9204,7 +9204,7 @@ cpu-1-1-1-critical {
 			};
 		};
 
-		cpu-1-2-0-thermal {
+		thermal_cpu_1_2_0: cpu-1-2-0-thermal {
 			thermal-sensors = <&tsens2 5>;
 
 			trips {
@@ -9216,7 +9216,7 @@ cpu-1-2-0-critical {
 			};
 		};
 
-		cpu-1-2-1-thermal {
+		thermal_cpu_1_2_1: cpu-1-2-1-thermal {
 			thermal-sensors = <&tsens2 6>;
 
 			trips {
@@ -9228,7 +9228,7 @@ cpu-1-2-1-critical {
 			};
 		};
 
-		cpu-1-3-0-thermal {
+		thermal_cpu_1_3_0: cpu-1-3-0-thermal {
 			thermal-sensors = <&tsens2 7>;
 
 			trips {
@@ -9240,7 +9240,7 @@ cpu-1-3-0-critical {
 			};
 		};
 
-		cpu-1-3-1-thermal {
+		thermal_cpu_1_3_1: cpu-1-3-1-thermal {
 			thermal-sensors = <&tsens2 8>;
 
 			trips {
@@ -9252,7 +9252,7 @@ cpu-1-3-1-critical {
 			};
 		};
 
-		cpu-1-4-0-thermal {
+		thermal_cpu_1_4_0: cpu-1-4-0-thermal {
 			thermal-sensors = <&tsens2 9>;
 
 			trips {
@@ -9264,7 +9264,7 @@ cpu-1-4-0-critical {
 			};
 		};
 
-		cpu-1-4-1-thermal {
+		thermal_cpu_1_4_1: cpu-1-4-1-thermal {
 			thermal-sensors = <&tsens2 10>;
 
 			trips {
@@ -9276,7 +9276,7 @@ cpu-1-4-1-critical {
 			};
 		};
 
-		cpu-1-5-0-thermal {
+		thermal_cpu_1_5_0: cpu-1-5-0-thermal {
 			thermal-sensors = <&tsens2 11>;
 
 			trips {
@@ -9288,7 +9288,7 @@ cpu-1-5-0-critical {
 			};
 		};
 
-		cpu-1-5-1-thermal {
+		thermal_cpu_1_5_1: cpu-1-5-1-thermal {
 			thermal-sensors = <&tsens2 12>;
 
 			trips {
@@ -9300,7 +9300,7 @@ cpu-1-5-1-critical {
 			};
 		};
 
-		aoss-3-thermal {
+		thermal_aoss_3: aoss-3-thermal {
 			thermal-sensors = <&tsens3 0>;
 
 			trips {
@@ -9312,7 +9312,7 @@ aoss-3-critical {
 			};
 		};
 
-		cpullc-1-0-thermal {
+		thermal_cpullc_1_0: cpullc-1-0-thermal {
 			thermal-sensors = <&tsens3 1>;
 
 			trips {
@@ -9324,7 +9324,7 @@ cpullc-1-0-critical {
 			};
 		};
 
-		cpullc-1-1-thermal {
+		thermal_cpullc_1_1: cpullc-1-1-thermal {
 			thermal-sensors = <&tsens3 2>;
 
 			trips {
@@ -9336,7 +9336,7 @@ cpullc-1-1-critical {
 			};
 		};
 
-		qmx-1-0-thermal {
+		thermal_qmx_1_0: qmx-1-0-thermal {
 			thermal-sensors = <&tsens3 3>;
 
 			trips {
@@ -9348,7 +9348,7 @@ qmx-1-0-critical {
 			};
 		};
 
-		qmx-1-1-thermal {
+		thermal_qmx_1_1: qmx-1-1-thermal {
 			thermal-sensors = <&tsens3 4>;
 
 			trips {
@@ -9360,7 +9360,7 @@ qmx-1-1-critical {
 			};
 		};
 
-		qmx-1-2-thermal {
+		thermal_qmx_1_2: qmx-1-2-thermal {
 			thermal-sensors = <&tsens3 5>;
 
 			trips {
@@ -9372,7 +9372,7 @@ qmx-1-2-critical {
 			};
 		};
 
-		qmx-1-3-thermal {
+		thermal_qmx_1_3: qmx-1-3-thermal {
 			thermal-sensors = <&tsens3 6>;
 
 			trips {
@@ -9384,7 +9384,7 @@ qmx-1-3-critical {
 			};
 		};
 
-		qmx-1-4-thermal {
+		thermal_qmx_1_4: qmx-1-4-thermal {
 			thermal-sensors = <&tsens3 7>;
 
 			trips {
diff --git a/arch/arm64/boot/dts/qcom/kalambo.dtsi b/arch/arm64/boot/dts/qcom/kalambo.dtsi
index 868b924c4734..ad30ee8a6bd2 100644
--- a/arch/arm64/boot/dts/qcom/kalambo.dtsi
+++ b/arch/arm64/boot/dts/qcom/kalambo.dtsi
@@ -20,6 +20,35 @@
 /delete-node/ &cpu_pd4;
 /delete-node/ &cpu_pd5;
 /delete-node/ &cpu_scp_lpri1;
+/delete-node/ &thermal_aoss_2;
+/delete-node/ &thermal_aoss_3;
+/delete-node/ &thermal_cpu_1_0_0;
+/delete-node/ &thermal_cpu_1_0_1;
+/delete-node/ &thermal_cpu_1_1_0;
+/delete-node/ &thermal_cpu_1_1_1;
+/delete-node/ &thermal_cpu_1_2_0;
+/delete-node/ &thermal_cpu_1_2_1;
+/delete-node/ &thermal_cpu_1_3_0;
+/delete-node/ &thermal_cpu_1_3_1;
+/delete-node/ &thermal_cpu_1_4_0;
+/delete-node/ &thermal_cpu_1_4_1;
+/delete-node/ &thermal_cpu_1_5_0;
+/delete-node/ &thermal_cpu_1_5_1;
+/delete-node/ &thermal_cpullc_1_0;
+/delete-node/ &thermal_cpullc_1_1;
+/delete-node/ &thermal_gpu_2_0;
+/delete-node/ &thermal_gpu_2_1;
+/delete-node/ &thermal_gpu_2_2;
+/delete-node/ &thermal_gpuss_2;
+/delete-node/ &thermal_gpuss_3;
+/delete-node/ &thermal_gpuss_4;
+/delete-node/ &thermal_qmx_1_0;
+/delete-node/ &thermal_qmx_1_1;
+/delete-node/ &thermal_qmx_1_2;
+/delete-node/ &thermal_qmx_1_3;
+/delete-node/ &thermal_qmx_1_4;
+/delete-node/ &tsens2;
+/delete-node/ &tsens3;
 
 &bwmon_cluster0 {
 	status = "disabled";
@@ -121,3 +150,15 @@ &pdp0_mbox {
 	reg = <0x0 0x17610000 0x0 0x8000>,
 	      <0x0 0x1a980000 0x0 0x8000>;
 };
+
+&thermal_gpuss_0 {
+	thermal-sensors = <&tsens5 7>;
+};
+
+&thermal_gpuss_1 {
+	thermal-sensors = <&tsens5 8>;
+};
+
+&tsens5 {
+	#qcom,sensors = <9>;
+};
diff --git a/arch/arm64/boot/dts/qcom/mahua.dtsi b/arch/arm64/boot/dts/qcom/mahua.dtsi
index a3cbb7e3aa98..fa9dcab318d3 100644
--- a/arch/arm64/boot/dts/qcom/mahua.dtsi
+++ b/arch/arm64/boot/dts/qcom/mahua.dtsi
@@ -348,7 +348,7 @@ &thermal_video_0 {
 };
 
 &thermal_zones {
-	gpuss-2-thermal {
+	thermal_gpuss_2: gpuss-2-thermal {
 		polling-delay-passive = <100>;
 
 		thermal-sensors = <&tsens5 12>;
@@ -375,7 +375,7 @@ gpuss-2-critical {
 		};
 	};
 
-	gpuss-3-thermal {
+	thermal_gpuss_3: gpuss-3-thermal {
 		polling-delay-passive = <100>;
 
 		thermal-sensors = <&tsens5 13>;
@@ -402,7 +402,7 @@ gpuss-3-critical {
 		};
 	};
 
-	gpuss-4-thermal {
+	thermal_gpuss_4: gpuss-4-thermal {
 		polling-delay-passive = <100>;
 
 		thermal-sensors = <&tsens5 14>;

-- 
2.43.0

