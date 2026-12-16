From: Devon Openheim <devopenm@proton.me>
Date: Wed, 16 Dec 2026 14:30:29 +0100
Subject: [PATCH v3] arm64: dts: qcom: msm8937: Add MPSS remoteproc node
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-msm8937-mpss-v3-1-b3210fd5bf1b@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0ND3dziXAtLY3Pd3ILiYl0zIzODpBRj05RkcwsloJaCotS0zAqwcdG
 xEH5xaVJWanIJyAyl2loAXf99wnAAAAA=
X-Change-ID: 20261211-msm8937-mpss-6260bd35dc78
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797427835; l=4097;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=2v4/zcwSN5NrIts7cyJW9CJDp/mtyMMdDxJHicq/y4g=;
 b=ziYVwjv2q409T7YOSqv2CX0zMofKbPR6X3zSSi0uO+eoD9RU78dhKlnQMFlCM/gHzmEH9YoGx
 leOz8QF9tfKDhr3VFxwaZlIGgrezfUxxuPyRndXMsQNgvU8AHOWOCKc
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MPSS remoteproc node with its BAM-DMUX child, SMD edge, and
reserved-memory placeholder to msm8937.dtsi.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Changes in v3:
- Increase qdsp6 reg size from 0x100 to 0x4040 and rmb reg size from
  0x040 to 0x10000 to match qcom_q6v5_mss driver register accesses and
  avoid out-of-bounds access (Konrad Dybcio, Sashiko)

Changes in v2:
- Put interrupt-names, clock-names, and power-domain-names one per line
  (Konrad Dybcio)
- Use RPMPD_VDDCX and RPMPD_VDDMX
- Trim commit message
- Note on supplies (Konrad Dybcio): qcom,msm8916-mss-pil.yaml and
  qcom_q6v5_mss.c already define and require both pll-supply and
  mss-supply for qcom,msm8937-mss-pil; since the PM8937 regulators are
  included at board level, boards provide mss-supply and pll-supply
  when enabling &mpss.
---
 arch/arm64/boot/dts/qcom/msm8937.dtsi | 89 +++++++++++++++++++++++++++++++++++
 1 file changed, 89 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/msm8937.dtsi b/arch/arm64/boot/dts/qcom/msm8937.dtsi
index 7de6447de..0e1f92212 100644
--- a/arch/arm64/boot/dts/qcom/msm8937.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8937.dtsi
@@ -212,6 +212,19 @@ reserved@86400000 {
 			no-map;
 		};
 
+		mpss_mem: mpss@86800000 {
+			/*
+			 * The memory region for the mpss firmware is generally
+			 * relocatable and could be allocated dynamically.
+			 * However, many firmware versions tend to fail when
+			 * loaded to some special addresses, so it is hard to
+			 * define reliable alloc-ranges.
+			 */
+			reg = <0x0 0x86800000 0x0 0>; /* size is device-specific */
+			no-map;
+			status = "disabled";
+		};
+
 		rmtfs@92100000 {
 			compatible = "qcom,rmtfs-mem";
 			reg = <0x0 0x92100000 0x0 0x180000>;
@@ -1436,6 +1449,82 @@ bam_dmux_dma: dma-controller@4044000 {
 			status = "disabled";
 		};
 
+		mpss: remoteproc@4080000 {
+			compatible = "qcom,msm8937-mss-pil";
+			reg = <0x04080000 0x4040>,
+			      <0x04020000 0x10000>;
+			reg-names = "qdsp6",
+				    "rmb";
+
+			interrupts-extended = <&intc GIC_SPI 24 IRQ_TYPE_EDGE_RISING>,
+					      <&modem_smp2p_in 0 IRQ_TYPE_EDGE_RISING>,
+					      <&modem_smp2p_in 1 IRQ_TYPE_EDGE_RISING>,
+					      <&modem_smp2p_in 2 IRQ_TYPE_EDGE_RISING>,
+					      <&modem_smp2p_in 3 IRQ_TYPE_EDGE_RISING>;
+			interrupt-names = "wdog",
+					  "fatal",
+					  "ready",
+					  "handover",
+					  "stop-ack";
+
+			clocks = <&gcc GCC_MSS_CFG_AHB_CLK>,
+				 <&gcc GCC_MSS_Q6_BIMC_AXI_CLK>,
+				 <&gcc GCC_BOOT_ROM_AHB_CLK>,
+				 <&rpmcc RPM_SMD_XO_CLK_SRC>;
+			clock-names = "iface",
+				      "bus",
+				      "mem",
+				      "xo";
+
+			power-domains = <&rpmpd RPMPD_VDDCX>,
+					<&rpmpd RPMPD_VDDMX>;
+			power-domain-names = "cx",
+					     "mx";
+
+			resets = <&gcc GCC_MSS_BCR>;
+			reset-names = "mss_restart";
+
+			qcom,halt-regs = <&tcsr 0x18000 0x19000 0x1a000>;
+
+			qcom,smem-states = <&modem_smp2p_out 0>;
+			qcom,smem-state-names = "stop";
+
+			memory-region = <&mba_mem>, <&mpss_mem>;
+
+			status = "disabled";
+
+			bam_dmux: bam-dmux {
+				compatible = "qcom,bam-dmux";
+
+				interrupt-parent = <&hexagon_smsm>;
+				interrupts = <1 IRQ_TYPE_EDGE_BOTH>,
+					     <11 IRQ_TYPE_EDGE_BOTH>;
+				interrupt-names = "pc",
+						  "pc-ack";
+
+				qcom,smem-states = <&apps_smsm 1>,
+						   <&apps_smsm 11>;
+				qcom,smem-state-names = "pc",
+							"pc-ack";
+
+				dmas = <&bam_dmux_dma 4>, <&bam_dmux_dma 5>;
+				dma-names = "tx",
+					    "rx";
+
+				status = "disabled";
+			};
+
+			smd-edge {
+				interrupts = <GIC_SPI 25 IRQ_TYPE_EDGE_RISING>;
+
+				mboxes = <&apcs1 12>;
+				qcom,smd-edge = <0>;
+				qcom,remote-pid = <1>;
+
+				label = "modem";
+			};
+		};
+
 		sdhc_1: mmc@7824900 {
 			compatible = "qcom,sdhci-msm-v4";
 			reg = <0x07824900 0x500>,

---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261211-msm8937-mpss-6260bd35dc78

Best regards,
--  
Devon Openheim <devopenm@proton.me>

