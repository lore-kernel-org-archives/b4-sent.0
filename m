From: Devon Openheim <devopenm@proton.me>
Date: Wed, 23 Dec 2026 12:13:26 +0100
Subject: [PATCH v2 4/4] arm64: dts: qcom: msm8937: add Venus video codec
 node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-msm8937-venus-v2-4-f29e4eb6e7ec@proton.me>
References: <20261223-b4-msm8937-venus-v2-0-f29e4eb6e7ec@proton.me>
In-Reply-To: <20261223-b4-msm8937-venus-v2-0-f29e4eb6e7ec@proton.me>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798024477; l=2866;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=SeLzZljyzUXTv9HrKatKRPSDWG9ab2QtSOzo4P/lhiE=;
 b=pYNYZTg1i3VioQzUMEGp4bo9ZUxjHADdeExUrVc8tjaB9tUTdqdI360C8IGMvjlBv15KPBpof
 EoeRKuUS3VfBtsm7tjWwmbsr0VMR+BR9uaeexk+udWOAl6EAz5y376f
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the video-codec@1d00000 node and its venus_opp_table matching
ftbl_vcodec0_clk_src_msm8937 to msm8937.dtsi, disabled by default.

Switch iommu-ctx@16000 (VENUS_NS) from qcom,msm-iommu-v1-ns to
qcom,msm-iommu-v1-sec. On MSM8937, using qcom,msm-iommu-v1-ns prevents
qcom_iommu_sec_ptbl_init() from running, causing
qcom_scm_pas_auth_and_reset(VENUS_PAS_ID=9) to fail with -EINVAL. With
qcom,msm-iommu-v1-sec, the secure page table initializes cleanly
(pgtable size 135168) and Venus boots with the default
qcom/venus-3.0/venus.mbn firmware and 4 MiB venus_mem region.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 arch/arm64/boot/dts/qcom/msm8937.dtsi | 50 ++++++++++++++++++++++++++++++++++-
 1 file changed, 49 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/msm8937.dtsi b/arch/arm64/boot/dts/qcom/msm8937.dtsi
index 7de6447de..02dbc2d00 100644
--- a/arch/arm64/boot/dts/qcom/msm8937.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8937.dtsi
@@ -1363,6 +1363,54 @@ adreno_smmu: iommu@1c40000 {
 			power-domains = <&gcc MSM8937_OXILI_CX_GDSC>;
 		};
 
+		venus: video-codec@1d00000 {
+			compatible = "qcom,msm8937-venus";
+			reg = <0x01d00000 0xff000>;
+			clocks = <&gcc GCC_VENUS0_VCODEC0_CLK>,
+				 <&gcc GCC_VENUS0_AHB_CLK>,
+				 <&gcc GCC_VENUS0_AXI_CLK>,
+				 <&gcc GCC_VENUS0_CORE0_VCODEC0_CLK>;
+			clock-names = "core", "iface", "bus", "vcodec0_core";
+			interrupts = <GIC_SPI 44 IRQ_TYPE_LEVEL_HIGH>;
+			power-domains = <&gcc VENUS_GDSC>,
+					<&gcc VENUS_CORE0_GDSC>,
+					<&rpmpd RPMPD_VDDCX>;
+			power-domain-names = "venus", "vcodec0", "cx";
+			iommus = <&apps_iommu 0x16>;
+			memory-region = <&venus_mem>;
+			operating-points-v2 = <&venus_opp_table>;
+			status = "disabled";
+
+			venus_opp_table: opp-table {
+				compatible = "operating-points-v2";
+
+				opp-166150000 {
+					opp-hz = /bits/ 64 <166150000>;
+					required-opps = <&rpmpd_opp_min_svs>;
+				};
+
+				opp-240000000 {
+					opp-hz = /bits/ 64 <240000000>;
+					required-opps = <&rpmpd_opp_low_svs>;
+				};
+
+				opp-308571428 {
+					opp-hz = /bits/ 64 <308571428>;
+					required-opps = <&rpmpd_opp_nom>;
+				};
+
+				opp-320000000 {
+					opp-hz = /bits/ 64 <320000000>;
+					required-opps = <&rpmpd_opp_nom_plus>;
+				};
+
+				opp-360000000 {
+					opp-hz = /bits/ 64 <360000000>;
+					required-opps = <&rpmpd_opp_turbo>;
+				};
+			};
+		};
+
 		apps_iommu: iommu@1e20000 {
 			compatible = "qcom,msm8937-iommu", "qcom,msm-iommu-v1";
 			ranges = <0 0x01e20000 0x20000>;
@@ -1394,7 +1442,7 @@ iommu-ctx@15000 {
 
 			/* VENUS_NS */
 			iommu-ctx@16000 {
-				compatible = "qcom,msm-iommu-v1-ns";
+				compatible = "qcom,msm-iommu-v1-sec";
 				reg = <0x16000 0x1000>;
 				interrupts = <GIC_SPI 113 IRQ_TYPE_LEVEL_HIGH>;
 			};

-- 
2.56.1

