From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 14:18:49 +0100
Subject: [PATCH v2 1/2] arm64: dts: qcom: sc8180x: add SLIMbus controller
 and BAM DMA nodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-sc8180x-audio-dts-v2-1-76fa3de4de5c@gmail.com>
References: <20261207-sc8180x-audio-dts-v2-0-76fa3de4de5c@gmail.com>
In-Reply-To: <20261207-sc8180x-audio-dts-v2-0-76fa3de4de5c@gmail.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-sound@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>, 
 Srinivas Kandagatla <srini@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796649530; l=2012;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=XV1aWroweFCp2xillGmzfYxIqPBzSP3s1f7VcjWQ8Jk=;
 b=fG2jmzfoXJRQITMMJtqecC1heH/hIGvXpopX9L09J0S+Y/7CNor1ChhLHjy9YmuF1qjGDixzF
 EU7HT+GgPy1ACMY1mI8zMeoqkGBFYmvIIt3JtudLdau0jHBxyZSlNis
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the LPASS SLIMbus NGD v2.1.0 controller (slim at 0x171c0000) and its
companion remotely controlled BAM DMA controller (slimbam at 0x17184000)
to sc8180x.dtsi, disabled by default for board-level opt-in.

The 23 BAM channels (0x2a000 MMIO window) and 4 execution environments
match the SC8180X ADSP bam_sec_config pipe allocation (0x0003ffe7 for
ADSP EE0 and 0x007c0018 for APSS EE1) and are required in DT because the
LPASS BAM clock is managed remotely by the ADSP.

On SC8180X boards such as the Microsoft Surface Pro X, SLIMbus connects
the WCD934x audio codec (and downstream SoundWire WSA881x speaker
amplifiers) to the ADSP.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 arch/arm64/boot/dts/qcom/sc8180x.dtsi | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sc8180x.dtsi b/arch/arm64/boot/dts/qcom/sc8180x.dtsi
index a85e3211958d..64ae10254477 100644
--- a/arch/arm64/boot/dts/qcom/sc8180x.dtsi
+++ b/arch/arm64/boot/dts/qcom/sc8180x.dtsi
@@ -3730,6 +3730,31 @@ apps_smmu: iommu@15000000 {
 			dma-coherent;
 		};
 
+		slimbam: dma-controller@17184000 {
+			compatible = "qcom,bam-v1.7.4", "qcom,bam-v1.7.0";
+			reg = <0x0 0x17184000 0x0 0x2a000>;
+			interrupts = <GIC_SPI 164 IRQ_TYPE_LEVEL_HIGH>;
+			#dma-cells = <1>;
+			qcom,controlled-remotely;
+			num-channels = <23>;
+			qcom,ee = <1>;
+			qcom,num-ees = <4>;
+			iommus = <&apps_smmu 0x1b46 0x8>;
+			status = "disabled";
+		};
+
+		slim: slim-ngd@171c0000 {
+			compatible = "qcom,slim-ngd-v2.1.0";
+			reg = <0x0 0x171c0000 0x0 0x2c000>;
+			interrupts = <GIC_SPI 163 IRQ_TYPE_LEVEL_HIGH>;
+			dmas = <&slimbam 3>, <&slimbam 4>;
+			dma-names = "rx", "tx";
+			iommus = <&apps_smmu 0x1b46 0x8>;
+			#address-cells = <1>;
+			#size-cells = <0>;
+			status = "disabled";
+		};
+
 		remoteproc_adsp: remoteproc@17300000 {
 			compatible = "qcom,sc8180x-adsp-pas";
 			reg = <0x0 0x17300000 0x0 0x4040>;

-- 
2.56.1

