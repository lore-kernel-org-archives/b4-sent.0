From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Thu, 17 Dec 2026 23:13:57 +0700
Subject: [PATCH 2/2] arm64: dts: qcom: sm8550: add CPU cache sizes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-sm8550-cache-v1-2-b658b4ce0dfa@gmail.com>
References: <20261217-sm8550-cache-v1-0-b658b4ce0dfa@gmail.com>
In-Reply-To: <20261217-sm8550-cache-v1-0-b658b4ce0dfa@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>, 
 map220v <map220v300@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524037; l=5665;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=r5bL56/MWelwjbUKXIKEGyEZ2JjtnROvSTF2AgwgjsU=;
 b=qMheCC/hj+WU74r9u417tIlg/9/8p2c3kJNtXLv7SSrO6+hev4u9PXXfLQv7HCxDpb3VLRA0+
 Y6o8i4Zg0OVDmZ7dCt2oJxluGNQrto1ef7C2D8M9lPVzrhmvaCJsNk/
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the size, line size and number of sets of the L1, L2 and L3 caches.

Suggested-by: map220v <map220v300@gmail.com>
Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
 arch/arm64/boot/dts/qcom/sm8550.dtsi | 72 ++++++++++++++++++++++++++++++++++++
 1 file changed, 72 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8550.dtsi b/arch/arm64/boot/dts/qcom/sm8550.dtsi
index db2f2a275dcf..709e9a21d854 100644
--- a/arch/arm64/boot/dts/qcom/sm8550.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8550.dtsi
@@ -72,6 +72,12 @@ cpu0: cpu@0 {
 			reg = <0 0>;
 			clocks = <&cpufreq_hw 0>;
 			enable-method = "psci";
+			d-cache-size = <0x8000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <128>;
+			i-cache-size = <0x8000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <128>;
 			next-level-cache = <&l2_0>;
 			power-domains = <&cpu_pd0>;
 			power-domain-names = "psci";
@@ -90,11 +96,17 @@ l2_0: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
 				cache-unified;
+				cache-size = <0x20000>;
+				cache-line-size = <64>;
+				cache-sets = <256>;
 				next-level-cache = <&l3_0>;
 				l3_0: l3-cache {
 					compatible = "cache";
 					cache-level = <3>;
 					cache-unified;
+					cache-size = <0x800000>;
+					cache-line-size = <64>;
+					cache-sets = <8192>;
 				};
 			};
 		};
@@ -105,6 +117,12 @@ cpu1: cpu@100 {
 			reg = <0 0x100>;
 			clocks = <&cpufreq_hw 0>;
 			enable-method = "psci";
+			d-cache-size = <0x8000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <128>;
+			i-cache-size = <0x8000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <128>;
 			next-level-cache = <&l2_100>;
 			power-domains = <&cpu_pd1>;
 			power-domain-names = "psci";
@@ -123,6 +141,9 @@ l2_100: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
 				cache-unified;
+				cache-size = <0x40000>;
+				cache-line-size = <64>;
+				cache-sets = <512>;
 				next-level-cache = <&l3_0>;
 			};
 		};
@@ -133,6 +154,12 @@ cpu2: cpu@200 {
 			reg = <0 0x200>;
 			clocks = <&cpufreq_hw 0>;
 			enable-method = "psci";
+			d-cache-size = <0x8000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <128>;
+			i-cache-size = <0x8000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <128>;
 			next-level-cache = <&l2_100>;
 			power-domains = <&cpu_pd2>;
 			power-domain-names = "psci";
@@ -155,6 +182,12 @@ cpu3: cpu@300 {
 			reg = <0 0x300>;
 			clocks = <&cpufreq_hw 1>;
 			enable-method = "psci";
+			d-cache-size = <0x8000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <128>;
+			i-cache-size = <0x8000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <128>;
 			next-level-cache = <&l2_300>;
 			power-domains = <&cpu_pd3>;
 			power-domain-names = "psci";
@@ -173,6 +206,9 @@ l2_300: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
 				cache-unified;
+				cache-size = <0x80000>;
+				cache-line-size = <64>;
+				cache-sets = <1024>;
 				next-level-cache = <&l3_0>;
 			};
 		};
@@ -183,6 +219,12 @@ cpu4: cpu@400 {
 			reg = <0 0x400>;
 			clocks = <&cpufreq_hw 1>;
 			enable-method = "psci";
+			d-cache-size = <0x8000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <128>;
+			i-cache-size = <0x8000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <128>;
 			next-level-cache = <&l2_400>;
 			power-domains = <&cpu_pd4>;
 			power-domain-names = "psci";
@@ -201,6 +243,9 @@ l2_400: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
 				cache-unified;
+				cache-size = <0x80000>;
+				cache-line-size = <64>;
+				cache-sets = <1024>;
 				next-level-cache = <&l3_0>;
 			};
 		};
@@ -211,6 +256,12 @@ cpu5: cpu@500 {
 			reg = <0 0x500>;
 			clocks = <&cpufreq_hw 1>;
 			enable-method = "psci";
+			d-cache-size = <0x8000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <128>;
+			i-cache-size = <0x8000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <128>;
 			next-level-cache = <&l2_500>;
 			power-domains = <&cpu_pd5>;
 			power-domain-names = "psci";
@@ -229,6 +280,9 @@ l2_500: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
 				cache-unified;
+				cache-size = <0x80000>;
+				cache-line-size = <64>;
+				cache-sets = <1024>;
 				next-level-cache = <&l3_0>;
 			};
 		};
@@ -239,6 +293,12 @@ cpu6: cpu@600 {
 			reg = <0 0x600>;
 			clocks = <&cpufreq_hw 1>;
 			enable-method = "psci";
+			d-cache-size = <0x8000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <128>;
+			i-cache-size = <0x8000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <128>;
 			next-level-cache = <&l2_600>;
 			power-domains = <&cpu_pd6>;
 			power-domain-names = "psci";
@@ -257,6 +317,9 @@ l2_600: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
 				cache-unified;
+				cache-size = <0x80000>;
+				cache-line-size = <64>;
+				cache-sets = <1024>;
 				next-level-cache = <&l3_0>;
 			};
 		};
@@ -267,6 +330,12 @@ cpu7: cpu@700 {
 			reg = <0 0x700>;
 			clocks = <&cpufreq_hw 2>;
 			enable-method = "psci";
+			d-cache-size = <0x10000>;
+			d-cache-line-size = <64>;
+			d-cache-sets = <256>;
+			i-cache-size = <0x10000>;
+			i-cache-line-size = <64>;
+			i-cache-sets = <256>;
 			next-level-cache = <&l2_700>;
 			power-domains = <&cpu_pd7>;
 			power-domain-names = "psci";
@@ -285,6 +354,9 @@ l2_700: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
 				cache-unified;
+				cache-size = <0x100000>;
+				cache-line-size = <64>;
+				cache-sets = <2048>;
 				next-level-cache = <&l3_0>;
 			};
 		};

-- 
2.56.1

