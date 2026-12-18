From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:36 +0200
Subject: [PATCH v16 70/70] arm64: dts: qcom: sdm630: scale the GPU rail
 through the GFX CPR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-70-34de6f321794@oss.qualcomm.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=13369;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=T/sTDT9KhhV6fowIPxqnRSae3MMacsHHdZUv0KuAc3M=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb3J5CgH5Bf3UQGBmVyIQpDBazPtHljsacUOD
 HoGZ7HrFSOJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9yQAKCRCLPIo+Aiko
 1XvHCACJSRPet3A6cI2O3AArBsYj4/kgk15uIQo8h+Td0+sQYxhivwPZwz4PIOJ4HgOFQug+2CQ
 NAAsNNcAvopCRiwItlvMdJlhJ6MSDjENzaUSyV5DkuyQeBS7rRQxfqNsMehBYBT/Hm9YfJTUxw+
 ekZtnBmC4Ia3U7m12L03HMpWDZqxvXdn4MZdlny3tzhV/puVP3TgLg22fc4WynILAcm+Wimi2wG
 oT1jR7Yzr55MhYEIJzVKYVArJyavWiIjIYoY6MD5Ma16Dmlyi4smFzTJTfxoIWgowYAj5LCDIWr
 VN9/57glqqzGdJqXZIEYIwBh/TUzGuiKA5ie3MV6JMbX+vJu
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GPU votes for MX only, so CX, which supplies the GPU through a head
switch, stays at whatever level other devices leave it, and the GFX
memory accelerator is never switched. The MX levels it votes are higher
than the vendor ones too: the vendor kernel holds MX at SVS_L1 for the
GPU PLL whatever the frequency. With the rail unmanaged, the SDM660
OPPs above 266 MHz have been commented out to keep the GPU from hanging
under load.

Add the GFX CPR4 controller with its fuses, the TCSR holding the
accelerator selector, and a corner table requiring the vendor CX level of
each corner. Make the GPU vote GX, the CPR corner and MX, with the vendor
corner of each frequency and MX at SVS_L1, on SDM630 and SDM660, which
SDM636 inherits.

Bring back the SDM660 OPPs and mask every OPP with the GPU speed bins
that support it, following the vendor frequency plan: 775 and 750 MHz
only on the top bin, the new SDM630 700 MHz on the top two, and the
585 and 430 MHz tops of the slower SDM660 bins. Where a bin votes a
different bandwidth at the same frequency, give it its own OPP: the
647 MHz SDM660 bin votes 7.2 GB/s there, and the 430 and 370 MHz bins
vote 5.4 GB/s at 370 MHz. The SDM660 masks use the A509/A512 bin bits
of the driver, 2 to 4 for the fast bins and 8 to 10 for the slow ones.
Bin 0, an unknown fuse, only gets the OPPs every bin runs.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 arch/arm64/boot/dts/qcom/sdm630.dtsi | 221 ++++++++++++++++++++++++++++++++---
 arch/arm64/boot/dts/qcom/sdm660.dtsi |  87 +++++++++-----
 2 files changed, 266 insertions(+), 42 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm630.dtsi b/arch/arm64/boot/dts/qcom/sdm630.dtsi
index 90ff3753b6f0..a1cddff7c218 100644
--- a/arch/arm64/boot/dts/qcom/sdm630.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm630.dtsi
@@ -821,6 +821,41 @@ gpu_speed_bin: gpu-speed-bin@41a0 {
 				bits = <5 8>;
 			};
 
+			cpr_gfx_init_voltage5: ivolt5-gfx@420b {
+				reg = <0x420b 0x2>;
+				bits = <5 5>;
+			};
+
+			cpr_gfx_init_voltage6: ivolt6-gfx@420b {
+				reg = <0x420b 0x1>;
+				bits = <0 5>;
+			};
+
+			cpr_gfx_init_voltage1: ivolt1-gfx@420c {
+				reg = <0x420c 0x2>;
+				bits = <7 5>;
+			};
+
+			cpr_gfx_init_voltage3: ivolt3-gfx@420c {
+				reg = <0x420c 0x1>;
+				bits = <2 5>;
+			};
+
+			cpr_gfx_offset_voltage6: voff6-gfx@420d {
+				reg = <0x420d 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_gfx_offset_voltage4: voff4-gfx@420e {
+				reg = <0x420e 0x1>;
+				bits = <4 4>;
+			};
+
+			cpr_gfx_offset_voltage5: voff5-gfx@420e {
+				reg = <0x420e 0x1>;
+				bits = <0 4>;
+			};
+
 			cpr_ro_sel2_pwrcl: rosel2-pwrcl@420f {
 				reg = <0x420f 0x1>;
 				bits = <0 4>;
@@ -1015,6 +1050,46 @@ cpr_fuse_revision: cpr-fusing-rev@423b {
 				reg = <0x423b 0x1>;
 				bits = <4 3>;
 			};
+
+			cpr_gfx_fuse_revision: fusing-rev-gfx@423c {
+				reg = <0x423c 0x1>;
+				bits = <2 3>;
+			};
+
+			cpr_gfx_ldo_cl_enable: ldo-cl-gfx@423c {
+				reg = <0x423c 0x1>;
+				bits = <6 1>;
+			};
+
+			cpr_gfx_ldo_enable1: ldo-en1-gfx@424f {
+				reg = <0x424f 0x1>;
+				bits = <6 1>;
+			};
+
+			cpr_gfx_ldo_enable2: ldo-en2-gfx@424f {
+				reg = <0x424f 0x1>;
+				bits = <5 1>;
+			};
+
+			cpr_gfx_ldo_enable3: ldo-en3-gfx@424f {
+				reg = <0x424f 0x1>;
+				bits = <4 1>;
+			};
+
+			cpr_gfx_ldo_enable4: ldo-en4-gfx@424f {
+				reg = <0x424f 0x1>;
+				bits = <3 1>;
+			};
+
+			cpr_gfx_ldo_enable5: ldo-en5-gfx@424f {
+				reg = <0x424f 0x1>;
+				bits = <2 1>;
+			};
+
+			cpr_gfx_ldo_enable6: ldo-en6-gfx@424f {
+				reg = <0x424f 0x1>;
+				bits = <1 1>;
+			};
 		};
 
 		rng: rng@793000 {
@@ -1134,6 +1209,11 @@ tcsr_regs_1: syscon@1f60000 {
 			reg = <0x01f60000 0x20000>;
 		};
 
+		tcsr_regs_2: syscon@1fc0000 {
+			compatible = "qcom,sdm630-tcsr", "syscon";
+			reg = <0x01fc0000 0x26000>;
+		};
+
 		tlmm: pinctrl@3100000 {
 			compatible = "qcom,sdm630-pinctrl";
 			reg = <0x03100000 0x400000>,
@@ -1524,7 +1604,9 @@ adreno_gpu: gpu@5000000 {
 				"rbcpr",
 				"core";
 
-			power-domains = <&rpmpd RPMPD_VDDMX>;
+			power-domains = <&gpucc GPU_GX_GDSC>, <&gfx_cpr>,
+					<&rpmpd RPMPD_VDDMX>;
+			power-domain-names = "gx", "cpr", "mx";
 			iommus = <&kgsl_smmu 0>;
 
 			nvmem-cells = <&gpu_speed_bin>;
@@ -1540,47 +1622,69 @@ adreno_gpu: gpu@5000000 {
 
 			gpu_sdm630_opp_table: opp-table {
 				compatible = "operating-points-v2";
+
 				opp-775000000 {
 					opp-hz = /bits/ 64 <775000000>;
-					opp-level = <RPM_SMD_LEVEL_TURBO>;
+					required-opps = <&gfx_cpr_opp7>,
+							<&rpmpd_opp_svs_plus>;
+					opp-peak-kBps = <5412000>;
+					opp-supported-hw = <0x2>;
+				};
+
+				opp-700000000 {
+					opp-hz = /bits/ 64 <700000000>;
+					required-opps = <&gfx_cpr_opp7>,
+							<&rpmpd_opp_svs_plus>;
 					opp-peak-kBps = <5412000>;
-					opp-supported-hw = <0xa2>;
+					opp-supported-hw = <0x6>;
 				};
+
 				opp-647000000 {
 					opp-hz = /bits/ 64 <647000000>;
-					opp-level = <RPM_SMD_LEVEL_NOM_PLUS>;
+					required-opps = <&gfx_cpr_opp6>,
+							<&rpmpd_opp_svs_plus>;
 					opp-peak-kBps = <4068000>;
-					opp-supported-hw = <0xff>;
+					opp-supported-hw = <0xf>;
 				};
+
 				opp-588000000 {
 					opp-hz = /bits/ 64 <588000000>;
-					opp-level = <RPM_SMD_LEVEL_NOM>;
+					required-opps = <&gfx_cpr_opp5>,
+							<&rpmpd_opp_svs_plus>;
 					opp-peak-kBps = <3072000>;
-					opp-supported-hw = <0xff>;
+					opp-supported-hw = <0xf>;
 				};
+
 				opp-465000000 {
 					opp-hz = /bits/ 64 <465000000>;
-					opp-level = <RPM_SMD_LEVEL_SVS_PLUS>;
+					required-opps = <&gfx_cpr_opp4>,
+							<&rpmpd_opp_svs_plus>;
 					opp-peak-kBps = <2724000>;
-					opp-supported-hw = <0xff>;
+					opp-supported-hw = <0xf>;
 				};
+
 				opp-370000000 {
 					opp-hz = /bits/ 64 <370000000>;
-					opp-level = <RPM_SMD_LEVEL_SVS>;
+					required-opps = <&gfx_cpr_opp3>,
+							<&rpmpd_opp_svs_plus>;
 					opp-peak-kBps = <2188000>;
-					opp-supported-hw = <0xff>;
+					opp-supported-hw = <0xf>;
 				};
+
 				opp-240000000 {
 					opp-hz = /bits/ 64 <240000000>;
-					opp-level = <RPM_SMD_LEVEL_LOW_SVS>;
+					required-opps = <&gfx_cpr_opp2>,
+							<&rpmpd_opp_svs_plus>;
 					opp-peak-kBps = <1648000>;
-					opp-supported-hw = <0xff>;
+					opp-supported-hw = <0xf>;
 				};
+
 				opp-160000000 {
 					opp-hz = /bits/ 64 <160000000>;
-					opp-level = <RPM_SMD_LEVEL_MIN_SVS>;
+					required-opps = <&gfx_cpr_opp1>,
+							<&rpmpd_opp_svs_plus>;
 					opp-peak-kBps = <1200000>;
-					opp-supported-hw = <0xff>;
+					opp-supported-hw = <0xf>;
 				};
 			};
 
@@ -1625,6 +1729,93 @@ kgsl_smmu: iommu@5040000 {
 				<GIC_SPI 350 IRQ_TYPE_LEVEL_HIGH>;
 		};
 
+		gfx_cpr: power-controller@5061000 {
+			compatible = "qcom,sdm630-cpr4-gfx";
+			reg = <0x05061000 0x4000>;
+			interrupts = <GIC_SPI 285 IRQ_TYPE_EDGE_RISING>;
+			clocks = <&gpucc GPUCC_RBCPR_CLK>;
+			clock-names = "core";
+			power-domains = <&rpmpd RPMPD_VDDCX>;
+			#power-domain-cells = <0>;
+			operating-points-v2 = <&gfx_cpr_opp_table>;
+
+			acc-syscon = <&tcsr_regs_2>;
+
+			nvmem-cells = <&cpr_gfx_fuse_revision>,
+				      <&cpr_gfx_ldo_cl_enable>,
+				      <&cpr_gfx_init_voltage1>,
+				      <&cpr_gfx_init_voltage1>,
+				      <&cpr_gfx_init_voltage3>,
+				      <&cpr_gfx_init_voltage3>,
+				      <&cpr_gfx_init_voltage5>,
+				      <&cpr_gfx_init_voltage6>,
+				      <&cpr_gfx_offset_voltage4>,
+				      <&cpr_gfx_offset_voltage5>,
+				      <&cpr_gfx_offset_voltage6>,
+				      <&cpr_gfx_ldo_enable1>,
+				      <&cpr_gfx_ldo_enable2>,
+				      <&cpr_gfx_ldo_enable3>,
+				      <&cpr_gfx_ldo_enable4>,
+				      <&cpr_gfx_ldo_enable5>,
+				      <&cpr_gfx_ldo_enable6>;
+			nvmem-cell-names = "cpr_fuse_revision",
+					   "cpr_ldo_closed_loop_enable",
+					   "cpr_init_voltage1",
+					   "cpr_init_voltage2",
+					   "cpr_init_voltage3",
+					   "cpr_init_voltage4",
+					   "cpr_init_voltage5",
+					   "cpr_init_voltage6",
+					   "cpr_offset_voltage4",
+					   "cpr_offset_voltage5",
+					   "cpr_offset_voltage6",
+					   "cpr_ldo_enable1",
+					   "cpr_ldo_enable2",
+					   "cpr_ldo_enable3",
+					   "cpr_ldo_enable4",
+					   "cpr_ldo_enable5",
+					   "cpr_ldo_enable6";
+
+			gfx_cpr_opp_table: opp-table-cpr {
+				compatible = "operating-points-v2";
+
+				gfx_cpr_opp1: opp1 {
+					opp-level = <1>;
+					required-opps = <&rpmpd_opp_low_svs>;
+				};
+
+				gfx_cpr_opp2: opp2 {
+					opp-level = <2>;
+					required-opps = <&rpmpd_opp_low_svs>;
+				};
+
+				gfx_cpr_opp3: opp3 {
+					opp-level = <3>;
+					required-opps = <&rpmpd_opp_svs>;
+				};
+
+				gfx_cpr_opp4: opp4 {
+					opp-level = <4>;
+					required-opps = <&rpmpd_opp_svs_plus>;
+				};
+
+				gfx_cpr_opp5: opp5 {
+					opp-level = <5>;
+					required-opps = <&rpmpd_opp_nom>;
+				};
+
+				gfx_cpr_opp6: opp6 {
+					opp-level = <6>;
+					required-opps = <&rpmpd_opp_nom_plus>;
+				};
+
+				gfx_cpr_opp7: opp7 {
+					opp-level = <7>;
+					required-opps = <&rpmpd_opp_turbo>;
+				};
+			};
+		};
+
 		gpucc: clock-controller@5065000 {
 			compatible = "qcom,gpucc-sdm630";
 			#clock-cells = <1>;
diff --git a/arch/arm64/boot/dts/qcom/sdm660.dtsi b/arch/arm64/boot/dts/qcom/sdm660.dtsi
index 8054469135e5..c4e03dda75db 100644
--- a/arch/arm64/boot/dts/qcom/sdm660.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm660.dtsi
@@ -206,71 +206,100 @@ &adreno_gpu {
 	gpu_sdm660_opp_table: opp-table {
 		compatible = "operating-points-v2";
 
-		/*
-		 * 775MHz is only available on the highest speed bin
-		 * Though it cannot be used for now due to interconnect
-		 * framework not supporting multiple frequencies
-		 * at the same opp-level
-
 		opp-750000000 {
 			opp-hz = /bits/ 64 <750000000>;
-			opp-level = <RPM_SMD_LEVEL_TURBO>;
+			required-opps = <&gfx_cpr_opp7>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <7216000>;
-			opp-supported-hw = <0xCHECKME>;
+			opp-supported-hw = <0x4>;
 		};
 
-		* These OPPs are correct, but we are lacking support for the
-		* GPU regulator. Hence, disable them for now to prevent the
-		* platform from hanging on high graphics loads.
-
 		opp-700000000 {
 			opp-hz = /bits/ 64 <700000000>;
-			opp-level = <RPM_SMD_LEVEL_TURBO>;
+			required-opps = <&gfx_cpr_opp7>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <7216000>;
-			opp-supported-hw = <0xff>;
+			opp-supported-hw = <0xc>;
 		};
 
 		opp-647000000 {
 			opp-hz = /bits/ 64 <647000000>;
-			opp-level = <RPM_SMD_LEVEL_NOM_PLUS>;
+			required-opps = <&gfx_cpr_opp6>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <6220000>;
-			opp-supported-hw = <0xff>;
+			opp-supported-hw = <0xc>;
+		};
+
+		opp-647000000-1 {
+			opp-hz = /bits/ 64 <647000000>;
+			required-opps = <&gfx_cpr_opp6>,
+					<&rpmpd_opp_svs_plus>;
+			opp-peak-kBps = <7216000>;
+			opp-supported-hw = <0x10>;
 		};
 
 		opp-588000000 {
 			opp-hz = /bits/ 64 <588000000>;
-			opp-level = <RPM_SMD_LEVEL_NOM>;
+			required-opps = <&gfx_cpr_opp5>,
+					<&rpmpd_opp_svs_plus>;
+			opp-peak-kBps = <6220000>;
+			opp-supported-hw = <0x1c>;
+		};
+
+		opp-585000000 {
+			opp-hz = /bits/ 64 <585000000>;
+			required-opps = <&gfx_cpr_opp5>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <6220000>;
-			opp-supported-hw = <0xff>;
+			opp-supported-hw = <0x100>;
 		};
 
 		opp-465000000 {
 			opp-hz = /bits/ 64 <465000000>;
-			opp-level = <RPM_SMD_LEVEL_SVS_PLUS>;
+			required-opps = <&gfx_cpr_opp4>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <5412000>;
-			opp-supported-hw = <0xff>;
+			opp-supported-hw = <0x11c>;
+		};
+
+		opp-430000000 {
+			opp-hz = /bits/ 64 <430000000>;
+			required-opps = <&gfx_cpr_opp4>,
+					<&rpmpd_opp_svs_plus>;
+			opp-peak-kBps = <5412000>;
+			opp-supported-hw = <0x200>;
 		};
 
 		opp-370000000 {
 			opp-hz = /bits/ 64 <370000000>;
-			opp-level = <RPM_SMD_LEVEL_SVS>;
+			required-opps = <&gfx_cpr_opp3>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <4068000>;
-			opp-supported-hw = <0xff>;
+			opp-supported-hw = <0x11c>;
+		};
+
+		opp-370000000-1 {
+			opp-hz = /bits/ 64 <370000000>;
+			required-opps = <&gfx_cpr_opp3>,
+					<&rpmpd_opp_svs_plus>;
+			opp-peak-kBps = <5412000>;
+			opp-supported-hw = <0x600>;
 		};
-		*/
 
 		opp-266000000 {
 			opp-hz = /bits/ 64 <266000000>;
-			opp-level = <RPM_SMD_LEVEL_LOW_SVS>;
+			required-opps = <&gfx_cpr_opp2>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <2188000>;
-			opp-supported-hw = <0xff>;
+			opp-supported-hw = <0x71d>;
 		};
 
 		opp-160000000 {
 			opp-hz = /bits/ 64 <160000000>;
-			opp-level = <RPM_SMD_LEVEL_MIN_SVS>;
+			required-opps = <&gfx_cpr_opp1>,
+					<&rpmpd_opp_svs_plus>;
 			opp-peak-kBps = <1648000>;
-			opp-supported-hw = <0xff>;
+			opp-supported-hw = <0x71d>;
 		};
 	};
 };
@@ -407,6 +436,10 @@ &gcc {
 	compatible = "qcom,gcc-sdm660";
 };
 
+&gfx_cpr {
+	compatible = "qcom,sdm660-cpr4-gfx", "qcom,sdm630-cpr4-gfx";
+};
+
 &gpucc {
 	compatible = "qcom,gpucc-sdm660";
 };

-- 
2.47.3

