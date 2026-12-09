From: David Heidelberg <david@ixit.cz>
Date: Wed, 09 Dec 2026 22:40:53 +0100
Subject: [PATCH] arm64: dts: qcom: sdm845: DP output must have
 sound-dai-cells property
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-sdm845-sound-dai-cells-v1-1-10b05e531979@ixit.cz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrm0yUwR/rmJYjNOqNTiYKRATw
 t0ddPkt3lvAJKsYnKsFssxqOqQCv6sgPkK6CyoXAzlqPbkTGr+O+wZtmBIjB8UofW/Y1uzFUZR
 AByjxO8tNP7/xpfvbputT4rjdYF2/Ncy9x3oAAAA=
X-Change-ID: 20261209-sdm845-sound-dai-cells-63d1e02cea27
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Dmitry Baryshkov <lumag@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, stable@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1317; i=david@ixit.cz;
 h=from:subject:message-id; bh=W/DMymWmErmJ2FFImVbZjX1Q5Whh4Wf9doT6Msw3Mrw=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGcr24pw7eHtK/RarfIRRUUF/94YPrcwoMwkn0
 N9vNbEX5TuJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxnK9gAKCRBgAj/E00kg
 cldSD/9xmfJhhBMmgtTN8mv7TDOX7dSALF6xtpJqPYAIZJCYlnnRoaHF3OulFzlSxP4virsjdt1
 dCDvSKF0ahdqTqHgvmx8eRaQX6lLgnHQ2WoEBZ0Mgy6wApT/GXFEmAI5I7RBjDTnl2dZToXfNv9
 iCD1JYhDB9hj5A3NYy+nCdnRqAyOub+3wPONxeBa9jMgAcMSd2uoMXGFQwKmUgx2/oPf9f01+7m
 M0nsGIjX3g52IL7GfFhw6c5OIJ2px64ODCInpL9IqgLdPLAgtVuHwtVUypOOjWufAV3KHp1B7iN
 3/2VGO7e0Wau8hMFqMx8ofjYn4/+1UiLOB5QVldAezmw7eguGqtKs5jmpNIdKQas3n3RSrHNB0C
 Io1m4gpjTH2lCecAEGdzSmSJk0Nq0N5MTzwfuVawVTxHyUeGOXWOxOeVozAeNRWdqIRbfnqxQIJ
 1517Bic2Uyrwol6sazQzlmIh41R2yo2QGFJj4s18g0g4e3wZTqFsI4cxxH0tl7Rs7wOQxg7ZSJm
 0ml7rg3z908sd/R/DrBCpDZyAFCeXvrYm4u9w8glLc8tqKFVb8Xa6TDhoD54se1+Bl8JIOqs2eF
 tOw5B+h0rmxl3SCJABiXYn3rt4haXCVEPlP3TvEuulCwz7+loXzipU6AP0r/yCAhVHvwUjY1q0l
 3ljtPDfD9l9isjg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

As documentation says, every DP output (excluding eDP) has audio output,
thus must have #sound-dai-cells property

Cc: stable@vger.kernel.org
Fixes: eaac4e55a6f4 ("arm64: dts: qcom: sdm845: add displayport node")
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845.dtsi | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845.dtsi b/arch/arm64/boot/dts/qcom/sdm845.dtsi
index 97897dd1ecf8b..c69fe753fabe2 100644
--- a/arch/arm64/boot/dts/qcom/sdm845.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845.dtsi
@@ -4744,16 +4744,18 @@ mdss_dp: displayport-controller@ae90000 {
 							 <&usb_1_qmpphy QMP_USB43DP_DP_VCO_DIV_CLK>,
 							 <&usb_1_qmpphy QMP_USB43DP_DP_VCO_DIV_CLK>;
 				phys = <&usb_1_qmpphy QMP_USB43DP_DP_PHY>;
 				phy-names = "dp";
 
 				operating-points-v2 = <&dp_opp_table>;
 				power-domains = <&rpmhpd SDM845_CX>;
 
+				#sound-dai-cells = <0>;
+
 				ports {
 					#address-cells = <1>;
 					#size-cells = <0>;
 					port@0 {
 						reg = <0>;
 						mdss_dp_in: endpoint {
 							remote-endpoint = <&dpu_intf0_out>;
 						};

---
base-commit: 9506959bd8b31926e29de94eb4edadf4ff2b1653
change-id: 20261209-sdm845-sound-dai-cells-63d1e02cea27

Best regards,
--  
David Heidelberg <david@ixit.cz>

