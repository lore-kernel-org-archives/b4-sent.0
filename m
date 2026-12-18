From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:30 +0200
Subject: [PATCH v16 64/70] arm64: dts: qcom: msm8998: Configure SAWs and
 cpufreq_hw
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-64-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@somainline.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4489;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=3NsXrKqW1bAntl5kdHwl6SF/7DjbpYQDREPBiyt0E8c=;
 b=owGbwMvMwMXYbdNlx6SpcZXxtFoSQ7bq3qMVR8z8ExnXLJ/hLukwN3m/cZCbtJPyV1vXvllNq
 u9evAnqZDRmYWDkYpAVU2TxKWiZGrMpOezDjqn1MINYmUCmMHBxCsBEjvxn/2cxw8fE9d6zZ3NO
 z7/O0dxbdCpR+4GXhTgHa2nM2+b/ZYpbLRvi7p7kOvZQ7HTdxiS3nR0cG75y5lbKsguZOspPnqY
 0sXvN/weTuEJeXArXWTKrpccu7HzyyUiXCUe6Ovo1tI+dzJYRznhunKa8Vuz2nBD3xp/rpj9jcf
 dXK2gTevjR3OGxvWPC65DP+rLb/B+lbXR6tP/twZV1v1z5+cNzp8kE5NzS79SISUwQSS7wuF/Ex
 88h1tbW0bLp7Tpb+YnszzVL+ET+njdy9jT0YhVvYtLa9UG7NueaRFUX/wmZuD5Oa7mH68o/sOYf
 UH19Qt/ixlfVSUuOdL9VknScNiPl6/zlGQa7wv9KN6wGAA==
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: AngeloGioacchino Del Regno <angelogioacchino.delregno@somainline.org>

Add the L2 SAW nodes of both clusters and the CPUFREQ HW node, and point
the CPUs at their frequency domains, so that the OSM can be programmed
and CPU frequency scaling becomes available.

The CPUFREQ HW node also describes the RCG clocking the OSM, which the
driver has to set to 200 MHz for the OSM timers to be right, and takes
the speed bin fuse, as it selects which of the operating points the
part supports.

Signed-off-by: AngeloGioacchino Del Regno <angelogioacchino.delregno@somainline.org>
Signed-off-by: Konrad Dybcio <konrad.dybcio@linaro.org>
[db: add the speed bin nvmem cell, describe the OSM clock RCG, drop
 qcom,pll-div]
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/msm8998.dtsi | 42 +++++++++++++++++++++++++++++++++++
 1 file changed, 42 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8998.dtsi b/arch/arm64/boot/dts/qcom/msm8998.dtsi
index 42be63704f19..d6fc30182682 100644
--- a/arch/arm64/boot/dts/qcom/msm8998.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8998.dtsi
@@ -148,6 +148,7 @@ cpu0: cpu@0 {
 			operating-points-v2 = <&cpu0_opp_table>;
 			power-domains = <&apc_cprh 0>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 
 			l2_0: l2-cache {
 				compatible = "cache";
@@ -167,6 +168,7 @@ cpu1: cpu@1 {
 			operating-points-v2 = <&cpu0_opp_table>;
 			power-domains = <&apc_cprh 0>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 		};
 
 		cpu2: cpu@2 {
@@ -180,6 +182,7 @@ cpu2: cpu@2 {
 			operating-points-v2 = <&cpu0_opp_table>;
 			power-domains = <&apc_cprh 0>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 		};
 
 		cpu3: cpu@3 {
@@ -193,6 +196,7 @@ cpu3: cpu@3 {
 			operating-points-v2 = <&cpu0_opp_table>;
 			power-domains = <&apc_cprh 0>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 		};
 
 		cpu4: cpu@100 {
@@ -206,6 +210,7 @@ cpu4: cpu@100 {
 			operating-points-v2 = <&cpu4_opp_table>;
 			power-domains = <&apc_cprh 1>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 
 			l2_1: l2-cache {
 				compatible = "cache";
@@ -225,6 +230,7 @@ cpu5: cpu@101 {
 			operating-points-v2 = <&cpu4_opp_table>;
 			power-domains = <&apc_cprh 1>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 		};
 
 		cpu6: cpu@102 {
@@ -238,6 +244,7 @@ cpu6: cpu@102 {
 			operating-points-v2 = <&cpu4_opp_table>;
 			power-domains = <&apc_cprh 1>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 		};
 
 		cpu7: cpu@103 {
@@ -251,6 +258,7 @@ cpu7: cpu@103 {
 			operating-points-v2 = <&cpu4_opp_table>;
 			power-domains = <&apc_cprh 1>;
 			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 		};
 
 		cpu-map {
@@ -3979,6 +3987,11 @@ glink-edge {
 			};
 		};
 
+		power-manager@17812000 {
+			compatible = "qcom,msm8998-gold-saw2-v4.1-l2", "qcom,saw2";
+			reg = <0x17812000 0x1000>;
+		};
+
 		apcs_glb: mailbox@17911000 {
 			compatible = "qcom,msm8998-apcs-hmss-global",
 				     "qcom,msm8994-apcs-kpss-global";
@@ -3987,6 +4000,11 @@ apcs_glb: mailbox@17911000 {
 			#mbox-cells = <1>;
 		};
 
+		power-manager@17912000 {
+			compatible = "qcom,msm8998-silver-saw2-v4.1-l2", "qcom,saw2";
+			reg = <0x17912000 0x1000>;
+		};
+
 		timer@17920000 {
 			#address-cells = <1>;
 			#size-cells = <1>;
@@ -4045,6 +4063,30 @@ frame@17928000 {
 			};
 		};
 
+		cpufreq_hw: cpufreq@179c1000 {
+			compatible = "qcom,msm8998-cpufreq-hw";
+			reg = <0x179c1000 0x1000>, <0x179c3000 0x1000>,
+			      <0x179c0000 0x1000>, <0x179c2000 0x1000>,
+			      <0x179d112c 0x8>,
+			      <0x17914800 0x100>, <0x17814800 0x100>;
+			reg-names = "freq-domain0", "freq-domain1",
+				    "osm-domain0", "osm-domain1",
+				    "osm-rcg", "osm-acd0", "osm-acd1";
+
+			clocks = <&rpmcc RPM_SMD_XO_A_CLK_SRC>,
+				 <&gcc HMSS_GPLL0_CLK_SRC>;
+			clock-names = "xo", "alternate";
+
+			/* The SMUX *must* be at 300 MHz for LUT[0] entry */
+			assigned-clocks = <&gcc HMSS_GPLL0_CLK_SRC>;
+			assigned-clock-rates = <300000000>;
+
+			nvmem-cells = <&cpr_efuse_speedbin>;
+			nvmem-cell-names = "speed_bin";
+
+			#freq-domain-cells = <1>;
+		};
+
 		apc_cprh: power-controller@179c8000 {
 			compatible = "qcom,msm8998-cprh";
 			reg = <0x179c8000 0x4000>,

-- 
2.47.3

