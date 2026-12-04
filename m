From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 03 Dec 2026 23:01:12 -0300
Subject: [PATCH 2/2] arm64: dts: qcom: sdm630: Add the SLIMbus controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-sdm630-slimbus-v1-2-deea19192b3e@gmail.com>
References: <20261203-sdm630-slimbus-v1-0-deea19192b3e@gmail.com>
In-Reply-To: <20261203-sdm630-slimbus-v1-0-deea19192b3e@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Dmitry Baryshkov <lumag@kernel.org>, 
 Martin Botka <martin.botka@somainline.org>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, 
 Krzysztof Kozlowski <krzk@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796349672; l=1389;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=F1aVs3BvxqGstVAfkv2xGb+qHynkQ3sf7V1SdutJCjQ=;
 b=am8UBdhYI+YNRq2fwVAuWRneKWEfRSzqoK2Jen40+udT/YPdI9ZfqnMfwpiiRp2wfOVTVkbD7
 rFMgtjmsAxSADU8rIAGPgN6bTaxkPI17ZHc651aCVxznJcV0vDH05iR
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the SLIMbus controller of the audio subsystem, managed by the
ADSP, and the BAM that carries its messages, both disabled.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
 arch/arm64/boot/dts/qcom/sdm630.dtsi | 26 ++++++++++++++++++++++++++
 1 file changed, 26 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm630.dtsi b/arch/arm64/boot/dts/qcom/sdm630.dtsi
index 20225732e4a8..14b1e63ec667 100644
--- a/arch/arm64/boot/dts/qcom/sdm630.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm630.dtsi
@@ -2397,6 +2397,32 @@ dmic2-data-pins {
 			};
 		};
 
+		slimbam: dma-controller@15184000 {
+			compatible = "qcom,bam-v1.7.0";
+			reg = <0x15184000 0x2a000>;
+			interrupts = <GIC_SPI 164 IRQ_TYPE_LEVEL_HIGH>;
+			#dma-cells = <1>;
+			num-channels = <23>;
+			qcom,controlled-remotely;
+			qcom,ee = <1>;
+			qcom,num-ees = <4>;
+
+			status = "disabled";
+		};
+
+		slim_ngd: slim-ngd@151c0000 {
+			compatible = "qcom,slim-ngd-v2.0.0",
+				     "qcom,slim-ngd-v2.1.0";
+			reg = <0x151c0000 0x2c000>;
+			interrupts = <GIC_SPI 163 IRQ_TYPE_LEVEL_HIGH>;
+			dmas = <&slimbam 3>, <&slimbam 4>;
+			dma-names = "rx", "tx";
+			#address-cells = <1>;
+			#size-cells = <0>;
+
+			status = "disabled";
+		};
+
 		adsp_pil: remoteproc@15700000 {
 			compatible = "qcom,sdm660-adsp-pas";
 			reg = <0x15700000 0x4040>;

-- 
2.56.1

