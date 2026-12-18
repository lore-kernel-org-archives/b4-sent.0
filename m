From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:34 +0200
Subject: [PATCH v16 68/70] arm64: dts: qcom: sdm630/660: enable CPU
 frequency scaling
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-68-34de6f321794@oss.qualcomm.com>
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
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=22760;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=DW2P7AUBiulgvmkC252Fw8yTPNJ2TajCjMhxVd8QMho=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb3I31uW9I3dgcPedmNxZzDwntmIV7qEz852L
 VAm6taELZqJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9yAAKCRCLPIo+Aiko
 1bibB/4srQsntQhq1GDYqZLLDFX9SZgmQl1hX/2lq3DAXQ554KJ7iaqAH961QkOEePGlpy99QfE
 n9umc3JB0e3Qi2O81CMYmJWQhamdWoppSO5x50RCT8ifOcPB9yFg1IWDRIXON1ubOY5t6IBeKYS
 Bk5qkBmO273Ha2Jtkbvc0aHSI0WxtqmDBhbWGz4ujTCMjquN5uR8yIraFsqLqM849tpjXNvXx12
 Oc66SQbJmOZ3897m7pi6XcSPLH2or5A4omlbetgh2Z5k0NX7VsL624yfOdtIUV/TRRp/Ey5VbCZ
 2DEHEavAEKXsIe6bSvKYWSomfQTC1U6STjbwKFolh+NWUo93
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

SDM630 and SDM660 run both CPU clusters at the frequency the bootloader
left, with no voltage scaling.

Describe the CPRh with its fuse cells and corner table, the CPU OPP
tables for each speed bin, and the OSM, and make the CPUs use them.

SDM660 has five fuse corners on both clusters, other frequencies and
speed bins, and its own CPRh and OSM compatibles. So far it deletes the
CPU OPP tables; replace them and the CPRh corner table with its own and
pass the CPRh the fuses of all five power cluster corners.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/sdm630.dtsi | 514 +++++++++++++++++++++++++++++++++++
 arch/arm64/boot/dts/qcom/sdm660.dtsi | 254 ++++++++++++++++-
 2 files changed, 760 insertions(+), 8 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm630.dtsi b/arch/arm64/boot/dts/qcom/sdm630.dtsi
index b16316b5cdf9..d40231565fb7 100644
--- a/arch/arm64/boot/dts/qcom/sdm630.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm630.dtsi
@@ -63,6 +63,10 @@ &perf_cluster_sleep_1
 			capacity-dmips-mhz = <1126>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_1>;
+			operating-points-v2 = <&cpu0_opp_table>;
+			power-domains = <&apc_cprh 0>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 			l2_1: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
@@ -83,6 +87,10 @@ &perf_cluster_sleep_1
 			capacity-dmips-mhz = <1126>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_1>;
+			operating-points-v2 = <&cpu0_opp_table>;
+			power-domains = <&apc_cprh 0>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 		};
 
 		cpu2: cpu@102 {
@@ -98,6 +106,10 @@ &perf_cluster_sleep_1
 			capacity-dmips-mhz = <1126>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_1>;
+			operating-points-v2 = <&cpu0_opp_table>;
+			power-domains = <&apc_cprh 0>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 		};
 
 		cpu3: cpu@103 {
@@ -113,6 +125,10 @@ &perf_cluster_sleep_1
 			capacity-dmips-mhz = <1126>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_1>;
+			operating-points-v2 = <&cpu0_opp_table>;
+			power-domains = <&apc_cprh 0>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 1>;
 		};
 
 		cpu4: cpu@0 {
@@ -128,6 +144,10 @@ &pwr_cluster_sleep_1
 			capacity-dmips-mhz = <1024>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_0>;
+			operating-points-v2 = <&cpu4_opp_table>;
+			power-domains = <&apc_cprh 1>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 			l2_0: l2-cache {
 				compatible = "cache";
 				cache-level = <2>;
@@ -148,6 +168,10 @@ &pwr_cluster_sleep_1
 			capacity-dmips-mhz = <1024>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_0>;
+			operating-points-v2 = <&cpu4_opp_table>;
+			power-domains = <&apc_cprh 1>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 		};
 
 		cpu6: cpu@2 {
@@ -163,6 +187,10 @@ &pwr_cluster_sleep_1
 			capacity-dmips-mhz = <1024>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_0>;
+			operating-points-v2 = <&cpu4_opp_table>;
+			power-domains = <&apc_cprh 1>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 		};
 
 		cpu7: cpu@3 {
@@ -178,6 +206,10 @@ &pwr_cluster_sleep_1
 			capacity-dmips-mhz = <1024>;
 			#cooling-cells = <2>;
 			next-level-cache = <&l2_0>;
+			operating-points-v2 = <&cpu4_opp_table>;
+			power-domains = <&apc_cprh 1>;
+			power-domain-names = "perf";
+			qcom,freq-domain = <&cpufreq_hw 0>;
 		};
 
 		cpu-map {
@@ -333,6 +365,185 @@ memory@80000000 {
 		reg = <0x0 0x80000000 0x0 0x0>;
 	};
 
+	cprh_opp_table: opp-table-cprh {
+		compatible = "operating-points-v2";
+		opp-shared;
+
+		cprh_opp1: opp-1 {
+			opp-level = <1>;
+		};
+
+		cprh_opp2: opp-2 {
+			opp-level = <2>;
+		};
+
+		cprh_opp3: opp-3 {
+			opp-level = <3>;
+		};
+
+		cprh_opp4: opp-4 {
+			opp-level = <4>;
+		};
+
+		cprh_opp5: opp-5 {
+			opp-level = <5>;
+		};
+
+		cprh_opp6: opp-6 {
+			opp-level = <6>;
+		};
+
+		cprh_opp7: opp-7 {
+			opp-level = <7>;
+		};
+
+		cprh_opp8: opp-8 {
+			opp-level = <8>;
+		};
+
+		cprh_opp9: opp-9 {
+			opp-level = <9>;
+		};
+
+		cprh_opp10: opp-10 {
+			opp-level = <10>;
+		};
+
+		cprh_opp11: opp-11 {
+			opp-level = <11>;
+		};
+	};
+
+	cpu0_opp_table: opp-table-cpu0 {
+		compatible = "operating-points-v2";
+		opp-shared;
+
+		opp-2515200000 {
+			opp-hz = /bits/ 64 <2515200000>;
+			required-opps = <&cprh_opp11>;
+			opp-supported-hw = <0x4>;
+		};
+
+		opp-2380800000 {
+			opp-hz = /bits/ 64 <2380800000>;
+			required-opps = <&cprh_opp10>;
+			opp-supported-hw = <0x5>;
+		};
+
+		opp-2208000000 {
+			opp-hz = /bits/ 64 <2208000000>;
+			required-opps = <&cprh_opp10>;
+			opp-supported-hw = <0x2>;
+		};
+
+		opp-2150400000 {
+			opp-hz = /bits/ 64 <2150400000>;
+			required-opps = <&cprh_opp9>;
+			opp-supported-hw = <0x7>;
+		};
+
+		opp-2016000000 {
+			opp-hz = /bits/ 64 <2016000000>;
+			required-opps = <&cprh_opp8>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1881600000 {
+			opp-hz = /bits/ 64 <1881600000>;
+			required-opps = <&cprh_opp7>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1670400000 {
+			opp-hz = /bits/ 64 <1670400000>;
+			required-opps = <&cprh_opp6>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1516800000 {
+			opp-hz = /bits/ 64 <1516800000>;
+			required-opps = <&cprh_opp5>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1344000000 {
+			opp-hz = /bits/ 64 <1344000000>;
+			required-opps = <&cprh_opp4>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1113600000 {
+			opp-hz = /bits/ 64 <1113600000>;
+			required-opps = <&cprh_opp3>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-787200000 {
+			opp-hz = /bits/ 64 <787200000>;
+			required-opps = <&cprh_opp2>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-300000000 {
+			opp-hz = /bits/ 64 <300000000>;
+			required-opps = <&cprh_opp1>;
+			opp-supported-hw = <0xf>;
+		};
+	};
+
+	cpu4_opp_table: opp-table-cpu4 {
+		compatible = "operating-points-v2";
+		opp-shared;
+
+		opp-1843200000 {
+			opp-hz = /bits/ 64 <1843200000>;
+			required-opps = <&cprh_opp8>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1728000000 {
+			opp-hz = /bits/ 64 <1728000000>;
+			required-opps = <&cprh_opp7>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1536000000 {
+			opp-hz = /bits/ 64 <1536000000>;
+			required-opps = <&cprh_opp6>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1382400000 {
+			opp-hz = /bits/ 64 <1382400000>;
+			required-opps = <&cprh_opp5>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-1094400000 {
+			opp-hz = /bits/ 64 <1094400000>;
+			required-opps = <&cprh_opp4>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-883200000 {
+			opp-hz = /bits/ 64 <883200000>;
+			required-opps = <&cprh_opp3>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-614400000 {
+			opp-hz = /bits/ 64 <614400000>;
+			required-opps = <&cprh_opp2>;
+			opp-supported-hw = <0xf>;
+		};
+
+		opp-300000000 {
+			opp-hz = /bits/ 64 <300000000>;
+			required-opps = <&cprh_opp1>;
+			opp-supported-hw = <0xf>;
+		};
+	};
+
 	dsi_opp_table: opp-table-dsi {
 		compatible = "operating-points-v2";
 
@@ -600,10 +811,210 @@ qusb2_hstx_trim: hstx-trim@240 {
 				bits = <1 3>;
 			};
 
+			cpr_efuse_speedbin: cpr-speed-bin@4133 {
+				reg = <0x4133 0x1>;
+				bits = <5 3>;
+			};
+
 			gpu_speed_bin: gpu-speed-bin@41a0 {
 				reg = <0x41a2 0x2>;
 				bits = <5 8>;
 			};
+
+			cpr_ro_sel2_pwrcl: rosel2-pwrcl@420f {
+				reg = <0x420f 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_ro_sel4_perfcl: rosel4-perfcl@4211 {
+				reg = <0x4211 0x2>;
+				bits = <6 4>;
+			};
+
+			cpr_ro_sel3_pwrcl: rosel3-pwrcl@4218 {
+				reg = <0x4218 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_ro_sel4_pwrcl: rosel4-pwrcl@4218 {
+				reg = <0x4218 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_ro_sel0_pwrcl: rosel0-pwrcl@4219 {
+				reg = <0x4219 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_ro_sel1_pwrcl: rosel1-pwrcl@4219 {
+				reg = <0x4219 0x1>;
+				bits = <0 4>;
+			};
+
+			cpr_init_voltage3_pwrcl: ivolt3-pwrcl@421a {
+				reg = <0x421a 0x2>;
+				bits = <6 6>;
+			};
+
+			cpr_init_voltage4_pwrcl: ivolt4-pwrcl@421a {
+				reg = <0x421a 0x1>;
+				bits = <0 6>;
+			};
+
+			cpr_init_voltage1_pwrcl: ivolt1-pwrcl@421b {
+				reg = <0x421b 0x2>;
+				bits = <4 6>;
+			};
+
+			cpr_init_voltage0_pwrcl: ivolt0-pwrcl@421c {
+				reg = <0x421c 0x1>;
+				bits = <2 6>;
+			};
+
+			cpr_quot4_pwrcl: quot4-pwrcl@421d {
+				reg = <0x421d 0x2>;
+				bits = <0 12>;
+			};
+
+			cpr_quot3_pwrcl: quot3-pwrcl@421e {
+				reg = <0x421e 0x2>;
+				bits = <4 12>;
+			};
+
+			cpr_quot1_pwrcl: quot1-pwrcl@4220 {
+				reg = <0x4220 0x2>;
+				bits = <0 12>;
+			};
+
+			cpr_quot0_pwrcl: quot0-pwrcl@4221 {
+				reg = <0x4221 0x2>;
+				bits = <4 12>;
+			};
+
+			cpr_quot_offset3_pwrcl: qoff3-pwrcl@4223 {
+				reg = <0x4223 0x2>;
+				bits = <7 7>;
+			};
+
+			cpr_quot_offset4_pwrcl: qoff4-pwrcl@4223 {
+				reg = <0x4223 0x1>;
+				bits = <0 7>;
+			};
+
+			cpr_quot_offset1_pwrcl: qoff1-pwrcl@4224 {
+				reg = <0x4224 0x2>;
+				bits = <6 7>;
+			};
+
+			cpr_ro_sel3_perfcl: rosel3-perfcl@4226 {
+				reg = <0x4226 0x2>;
+				bits = <5 4>;
+			};
+
+			cpr_ro_sel0_perfcl: rosel0-perfcl@4227 {
+				reg = <0x4227 0x2>;
+				bits = <5 4>;
+			};
+
+			cpr_ro_sel2_perfcl: rosel2-perfcl@4227 {
+				reg = <0x4227 0x1>;
+				bits = <1 4>;
+			};
+
+			cpr_init_voltage3_perfcl: ivolt3-perfcl@4228 {
+				reg = <0x4228 0x2>;
+				bits = <5 6>;
+			};
+
+			cpr_ro_sel1_perfcl: rosel1-perfcl@4228 {
+				reg = <0x4228 0x1>;
+				bits = <1 4>;
+			};
+
+			cpr_init_voltage2_perfcl: ivolt2-perfcl@4229 {
+				reg = <0x4229 0x2>;
+				bits = <3 6>;
+			};
+
+			cpr_init_voltage0_perfcl: ivolt0-perfcl@422a {
+				reg = <0x422a 0x1>;
+				bits = <1 6>;
+			};
+
+			cpr_init_voltage1_perfcl: ivolt1-perfcl@422a {
+				reg = <0x422a 0x2>;
+				bits = <7 6>;
+			};
+
+			cpr_quot3_perfcl: quot3-perfcl@422b {
+				reg = <0x422b 0x3>;
+				bits = <5 12>;
+			};
+
+			cpr_quot2_perfcl: quot2-perfcl@422d {
+				reg = <0x422d 0x2>;
+				bits = <1 12>;
+			};
+
+			cpr_quot0_perfcl: quot0-perfcl@422e {
+				reg = <0x422e 0x3>;
+				bits = <5 12>;
+			};
+
+			cpr_quot1_perfcl: quot1-perfcl@4230 {
+				reg = <0x4230 0x2>;
+				bits = <1 12>;
+			};
+
+			cpr_quot_offset3_perfcl: qoff3-perfcl@4231 {
+				reg = <0x4231 0x2>;
+				bits = <5 7>;
+			};
+
+			cpr_quot_offset2_perfcl: qoff2-perfcl@4232 {
+				reg = <0x4232 0x2>;
+				bits = <4 7>;
+			};
+
+			cpr_quot_offset1_perfcl: qoff1-perfcl@4233 {
+				reg = <0x4233 0x2>;
+				bits = <3 7>;
+			};
+
+			cpr_init_voltage4_perfcl: ivolt4-perfcl@4235 {
+				reg = <0x4235 0x1>;
+				bits = <2 6>;
+			};
+
+			cpr_quot4_perfcl: quot4-perfcl@4236 {
+				reg = <0x4236 0x2>;
+				bits = <0 12>;
+			};
+
+			cpr_quot_offset4_perfcl: qoff4-perfcl@4237 {
+				reg = <0x4237 0x2>;
+				bits = <4 7>;
+			};
+
+			cpr_init_voltage2_pwrcl: ivolt2-pwrcl@4238 {
+				reg = <0x4238 0x2>;
+				bits = <3 6>;
+			};
+
+			cpr_quot2_pwrcl: quot2-pwrcl@4239 {
+				reg = <0x4239 0x2>;
+				bits = <1 12>;
+			};
+
+			cpr_quot_offset2_pwrcl: qoff2-pwrcl@423a {
+				reg = <0x423a 0x2>;
+				bits = <5 7>;
+			};
+
+			cpr_fuse_revision: cpr-fusing-rev@423b {
+				reg = <0x423b 0x1>;
+				bits = <4 3>;
+			};
 		};
 
 		rng: rng@793000 {
@@ -2592,6 +3003,109 @@ frame@17928000 {
 			};
 		};
 
+		cpufreq_hw: cpufreq@179c1000 {
+			compatible = "qcom,sdm630-cpufreq-hw";
+			reg = <0x179c1000 0x1000>, <0x179c3000 0x1000>,
+			      <0x179c0000 0x1000>, <0x179c2000 0x1000>,
+			      <0x179d112c 0x8>;
+			reg-names = "freq-domain0", "freq-domain1",
+				    "osm-domain0", "osm-domain1", "osm-rcg";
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
+		apc_cprh: power-controller@179c4000 {
+			compatible = "qcom,sdm630-cprh";
+			reg = <0x179c4000 0x4000>,
+			      <0x179c8000 0x4000>;
+
+			clocks = <&gcc GCC_HMSS_RBCPR_CLK>;
+
+			/* Set the CPR clock here, it needs to match XO */
+			assigned-clocks = <&gcc GCC_HMSS_RBCPR_CLK>;
+			assigned-clock-rates = <19200000>;
+
+			operating-points-v2 = <&cprh_opp_table>;
+			power-domains = <&rpmpd RPMPD_VDDCX_AO>;
+			#power-domain-cells = <1>;
+
+			nvmem-cells = <&cpr_efuse_speedbin>,
+				      <&cpr_fuse_revision>,
+				      <&cpr_quot0_perfcl>,
+				      <&cpr_quot1_perfcl>,
+				      <&cpr_quot2_perfcl>,
+				      <&cpr_quot3_perfcl>,
+				      <&cpr_quot4_perfcl>,
+				      <&cpr_quot_offset1_perfcl>,
+				      <&cpr_quot_offset2_perfcl>,
+				      <&cpr_quot_offset3_perfcl>,
+				      <&cpr_quot_offset4_perfcl>,
+				      <&cpr_init_voltage0_perfcl>,
+				      <&cpr_init_voltage1_perfcl>,
+				      <&cpr_init_voltage2_perfcl>,
+				      <&cpr_init_voltage3_perfcl>,
+				      <&cpr_init_voltage4_perfcl>,
+				      <&cpr_ro_sel0_perfcl>,
+				      <&cpr_ro_sel1_perfcl>,
+				      <&cpr_ro_sel2_perfcl>,
+				      <&cpr_ro_sel3_perfcl>,
+				      <&cpr_ro_sel4_perfcl>,
+				      <&cpr_quot0_pwrcl>,
+				      <&cpr_quot2_pwrcl>,
+				      <&cpr_quot4_pwrcl>,
+				      <&cpr_quot_offset2_pwrcl>,
+				      <&cpr_quot_offset4_pwrcl>,
+				      <&cpr_init_voltage0_pwrcl>,
+				      <&cpr_init_voltage2_pwrcl>,
+				      <&cpr_init_voltage4_pwrcl>,
+				      <&cpr_ro_sel0_pwrcl>,
+				      <&cpr_ro_sel2_pwrcl>,
+				      <&cpr_ro_sel4_pwrcl>;
+			nvmem-cell-names = "cpr_speed_bin",
+					   "cpr_fuse_revision",
+					   "cpr0_quotient1",
+					   "cpr0_quotient2",
+					   "cpr0_quotient3",
+					   "cpr0_quotient4",
+					   "cpr0_quotient5",
+					   "cpr0_quotient_offset2",
+					   "cpr0_quotient_offset3",
+					   "cpr0_quotient_offset4",
+					   "cpr0_quotient_offset5",
+					   "cpr0_init_voltage1",
+					   "cpr0_init_voltage2",
+					   "cpr0_init_voltage3",
+					   "cpr0_init_voltage4",
+					   "cpr0_init_voltage5",
+					   "cpr0_ring_osc1",
+					   "cpr0_ring_osc2",
+					   "cpr0_ring_osc3",
+					   "cpr0_ring_osc4",
+					   "cpr0_ring_osc5",
+					   "cpr1_quotient1",
+					   "cpr1_quotient2",
+					   "cpr1_quotient3",
+					   "cpr1_quotient_offset2",
+					   "cpr1_quotient_offset3",
+					   "cpr1_init_voltage1",
+					   "cpr1_init_voltage2",
+					   "cpr1_init_voltage3",
+					   "cpr1_ring_osc1",
+					   "cpr1_ring_osc2",
+					   "cpr1_ring_osc3";
+		};
+
 		intc: interrupt-controller@17a00000 {
 			compatible = "arm,gic-v3";
 			reg = <0x17a00000 0x10000>,	   /* GICD */
diff --git a/arch/arm64/boot/dts/qcom/sdm660.dtsi b/arch/arm64/boot/dts/qcom/sdm660.dtsi
index 42e6495fbc60..8054469135e5 100644
--- a/arch/arm64/boot/dts/qcom/sdm660.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm660.dtsi
@@ -11,8 +11,166 @@
 
 /delete-node/ &buffer_mem;
 /delete-node/ &gpu_sdm630_opp_table;
+/delete-node/ &cprh_opp_table;
+/delete-node/ &cpu0_opp_table;
+/delete-node/ &cpu4_opp_table;
 
 / {
+	cprh_opp_table: opp-table-cprh {
+		compatible = "operating-points-v2";
+		opp-shared;
+
+		cprh_opp1: opp-1 {
+			opp-level = <1>;
+		};
+
+		cprh_opp2: opp-2 {
+			opp-level = <2>;
+		};
+
+		cprh_opp3: opp-3 {
+			opp-level = <3>;
+		};
+
+		cprh_opp4: opp-4 {
+			opp-level = <4>;
+		};
+
+		cprh_opp5: opp-5 {
+			opp-level = <5>;
+		};
+
+		cprh_opp6: opp-6 {
+			opp-level = <6>;
+		};
+
+		cprh_opp7: opp-7 {
+			opp-level = <7>;
+		};
+
+		cprh_opp8: opp-8 {
+			opp-level = <8>;
+		};
+	};
+
+	cpu0_opp_table: opp-table-cpu0 {
+		compatible = "operating-points-v2";
+		opp-shared;
+
+		opp-2457600000 {
+			opp-hz = /bits/ 64 <2457600000>;
+			required-opps = <&cprh_opp7>;
+			opp-supported-hw = <0x1>;
+		};
+
+		opp-2208000000 {
+			opp-hz = /bits/ 64 <2208000000>;
+			required-opps = <&cprh_opp7>;
+			opp-supported-hw = <0x2>;
+		};
+
+		opp-2150400000 {
+			opp-hz = /bits/ 64 <2150400000>;
+			required-opps = <&cprh_opp6>;
+			opp-supported-hw = <0x3>;
+		};
+
+		opp-1958400000 {
+			opp-hz = /bits/ 64 <1958400000>;
+			required-opps = <&cprh_opp5>;
+			opp-supported-hw = <0x13>;
+		};
+
+		opp-1804800000 {
+			opp-hz = /bits/ 64 <1804800000>;
+			required-opps = <&cprh_opp5>;
+			opp-supported-hw = <0x8>;
+		};
+
+		opp-1747200000 {
+			opp-hz = /bits/ 64 <1747200000>;
+			required-opps = <&cprh_opp4>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-1401600000 {
+			opp-hz = /bits/ 64 <1401600000>;
+			required-opps = <&cprh_opp3>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-1113600000 {
+			opp-hz = /bits/ 64 <1113600000>;
+			required-opps = <&cprh_opp2>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-300000000 {
+			opp-hz = /bits/ 64 <300000000>;
+			required-opps = <&cprh_opp1>;
+			opp-supported-hw = <0x1b>;
+		};
+	};
+
+	cpu4_opp_table: opp-table-cpu4 {
+		compatible = "operating-points-v2";
+		opp-shared;
+
+		opp-1843200000 {
+			opp-hz = /bits/ 64 <1843200000>;
+			required-opps = <&cprh_opp8>;
+			opp-supported-hw = <0x13>;
+		};
+
+		opp-1747200000 {
+			opp-hz = /bits/ 64 <1747200000>;
+			required-opps = <&cprh_opp7>;
+			opp-supported-hw = <0x13>;
+		};
+
+		opp-1612800000 {
+			opp-hz = /bits/ 64 <1612800000>;
+			required-opps = <&cprh_opp7>;
+			opp-supported-hw = <0x8>;
+		};
+
+		opp-1536000000 {
+			opp-hz = /bits/ 64 <1536000000>;
+			required-opps = <&cprh_opp6>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-1401600000 {
+			opp-hz = /bits/ 64 <1401600000>;
+			required-opps = <&cprh_opp5>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-1113600000 {
+			opp-hz = /bits/ 64 <1113600000>;
+			required-opps = <&cprh_opp4>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-902400000 {
+			opp-hz = /bits/ 64 <902400000>;
+			required-opps = <&cprh_opp3>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-633600000 {
+			opp-hz = /bits/ 64 <633600000>;
+			required-opps = <&cprh_opp2>;
+			opp-supported-hw = <0x1b>;
+		};
+
+		opp-300000000 {
+			opp-hz = /bits/ 64 <300000000>;
+			required-opps = <&cprh_opp1>;
+			opp-supported-hw = <0x1b>;
+		};
+	};
+
 	smp2p-cdsp {
 		compatible = "qcom,smp2p";
 		qcom,smem = <94>, <432>;
@@ -117,52 +275,132 @@ opp-160000000 {
 	};
 };
 
+&apc_cprh {
+	compatible = "qcom,sdm660-cprh";
+	nvmem-cells = <&cpr_efuse_speedbin>,
+		      <&cpr_fuse_revision>,
+		      <&cpr_quot0_perfcl>,
+		      <&cpr_quot1_perfcl>,
+		      <&cpr_quot2_perfcl>,
+		      <&cpr_quot3_perfcl>,
+		      <&cpr_quot4_perfcl>,
+		      <&cpr_quot_offset1_perfcl>,
+		      <&cpr_quot_offset2_perfcl>,
+		      <&cpr_quot_offset3_perfcl>,
+		      <&cpr_quot_offset4_perfcl>,
+		      <&cpr_init_voltage0_perfcl>,
+		      <&cpr_init_voltage1_perfcl>,
+		      <&cpr_init_voltage2_perfcl>,
+		      <&cpr_init_voltage3_perfcl>,
+		      <&cpr_init_voltage4_perfcl>,
+		      <&cpr_ro_sel0_perfcl>,
+		      <&cpr_ro_sel1_perfcl>,
+		      <&cpr_ro_sel2_perfcl>,
+		      <&cpr_ro_sel3_perfcl>,
+		      <&cpr_ro_sel4_perfcl>,
+		      <&cpr_quot0_pwrcl>,
+		      <&cpr_quot1_pwrcl>,
+		      <&cpr_quot2_pwrcl>,
+		      <&cpr_quot3_pwrcl>,
+		      <&cpr_quot4_pwrcl>,
+		      <&cpr_quot_offset1_pwrcl>,
+		      <&cpr_quot_offset2_pwrcl>,
+		      <&cpr_quot_offset3_pwrcl>,
+		      <&cpr_quot_offset4_pwrcl>,
+		      <&cpr_init_voltage0_pwrcl>,
+		      <&cpr_init_voltage1_pwrcl>,
+		      <&cpr_init_voltage2_pwrcl>,
+		      <&cpr_init_voltage3_pwrcl>,
+		      <&cpr_init_voltage4_pwrcl>,
+		      <&cpr_ro_sel0_pwrcl>,
+		      <&cpr_ro_sel1_pwrcl>,
+		      <&cpr_ro_sel2_pwrcl>,
+		      <&cpr_ro_sel3_pwrcl>,
+		      <&cpr_ro_sel4_pwrcl>;
+	nvmem-cell-names = "cpr_speed_bin",
+			   "cpr_fuse_revision",
+			   "cpr0_quotient1",
+			   "cpr0_quotient2",
+			   "cpr0_quotient3",
+			   "cpr0_quotient4",
+			   "cpr0_quotient5",
+			   "cpr0_quotient_offset2",
+			   "cpr0_quotient_offset3",
+			   "cpr0_quotient_offset4",
+			   "cpr0_quotient_offset5",
+			   "cpr0_init_voltage1",
+			   "cpr0_init_voltage2",
+			   "cpr0_init_voltage3",
+			   "cpr0_init_voltage4",
+			   "cpr0_init_voltage5",
+			   "cpr0_ring_osc1",
+			   "cpr0_ring_osc2",
+			   "cpr0_ring_osc3",
+			   "cpr0_ring_osc4",
+			   "cpr0_ring_osc5",
+			   "cpr1_quotient1",
+			   "cpr1_quotient2",
+			   "cpr1_quotient3",
+			   "cpr1_quotient4",
+			   "cpr1_quotient5",
+			   "cpr1_quotient_offset2",
+			   "cpr1_quotient_offset3",
+			   "cpr1_quotient_offset4",
+			   "cpr1_quotient_offset5",
+			   "cpr1_init_voltage1",
+			   "cpr1_init_voltage2",
+			   "cpr1_init_voltage3",
+			   "cpr1_init_voltage4",
+			   "cpr1_init_voltage5",
+			   "cpr1_ring_osc1",
+			   "cpr1_ring_osc2",
+			   "cpr1_ring_osc3",
+			   "cpr1_ring_osc4",
+			   "cpr1_ring_osc5";
+};
+
 &cpu0 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <1024>;
-	/delete-property/ operating-points-v2;
 };
 
 &cpu1 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <1024>;
-	/delete-property/ operating-points-v2;
 };
 
 &cpu2 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <1024>;
-	/delete-property/ operating-points-v2;
 };
 
 &cpu3 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <1024>;
-	/delete-property/ operating-points-v2;
 };
 
 &cpu4 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <640>;
-	/delete-property/ operating-points-v2;
 };
 
 &cpu5 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <640>;
-	/delete-property/ operating-points-v2;
 };
 
 &cpu6 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <640>;
-	/delete-property/ operating-points-v2;
 };
 
 &cpu7 {
 	compatible = "qcom,kryo260";
 	capacity-dmips-mhz = <640>;
-	/delete-property/ operating-points-v2;
+};
+
+&cpufreq_hw {
+	compatible = "qcom,sdm660-cpufreq-hw";
 };
 
 &gcc {

-- 
2.47.3

