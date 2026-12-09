From: David Heidelberg <david@ixit.cz>
Date: Thu, 10 Dec 2026 00:07:24 +0100
Subject: [PATCH v10 2/2] arm64: dts: qcom: sdm845-google: Add STM FTS
 touchscreen support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-stmfts5-v10-2-e3b112c55617@ixit.cz>
References: <20261210-stmfts5-v10-0-e3b112c55617@ixit.cz>
In-Reply-To: <20261210-stmfts5-v10-0-e3b112c55617@ixit.cz>
To: Abel Vesa <abelvesa@kernel.org>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Bjorn Andersson <andersson@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Henrik Rydberg <rydberg@bitmath.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, Rob Herring <robh@kernel.org>
Cc: Petr Hodina <petr.hodina@protonmail.com>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-stm32@st-md-mailman.stormreply.com, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Abel Vesa <abel.vesa@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1538; i=david@ixit.cz;
 h=from:subject:message-id; bh=iLexes94jJXY9Bw/IcpnO7xmoSV1xp3MtkpIOeZlDOc=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGd8sl7XZ145ASQr29/JGbMyCMrf+2Faksmon7
 xuRCD5SXsqJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxnfLAAKCRBgAj/E00kg
 cgjIEACQQ2Rm4OFd9zEUhZkuS2WNWEYIWS+/6NquTeVjzTs7BHalUCGPsEAQwVT8lagpHnztRbn
 NYeAPvC06cggdtBlvHInLg7bi4sKZypHQfcT9pgy5YGgEC5Ls9Q5KsTw1yLXNLOZoVTKYrMHcsK
 B80+GBrRvg5k2D1S8+WowpVx6kYuz5kISd14yJ7sLOQ5s4h1oKLrPeRCwmmvgxKVTzjV3An/50e
 6vFiKiAewc1uk4R6hXIywr5oNQQuRBQhHRIXqUg4AKMfc4NePNen08tFtqyBaX7J0dLeytMyz/3
 mzKVvjZjdf+bd1aWf1uNscIox568sJackYgKrn4Rcbf+BJc5K6nIP9OU0aHAeuEOTbjbsc7GtRD
 mz1gVv9Wr64PDLGCaH+eoONJTE11znBJ3BlaCzmX5ypAa5COK1PqTD+qOwD2e09spMq5TRczN8b
 yvK/hoYzjscF5H5k6GYG6OcqIfkBHay3GMKw/UGlggs3ppU+Cqv+g08OXru/DWJAHhJhSOkG+f/
 R61R42yb+9CtCqJd+4IcMjltjodmvDE6ZNY+P7RH96L0fccFiGnGXIcqFDFGpyftQ0t7UVrWsaX
 esnVmG+u5DisqOBMNhFm8clhUFTfEgdf9cxMXLCbuMLe4IWjtJFKr0IzaxxyTLOzCl55Y5Einth
 FYTdCN2oxg/HS4Q==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Petr Hodina <petr.hodina@protonmail.com>

Basic touchscreen connected to second i2c bus.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
Reviewed-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Reviewed-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Reviewed-by: Abel Vesa <abel.vesa@oss.qualcomm.com>
Co-developed-by: David Heidelberg <david@ixit.cz>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts | 19 ++++++++++++++++++-
 1 file changed, 18 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
index a000c75494f1c..a412d2e93850a 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-blueline.dts
@@ -21,17 +21,34 @@ &framebuffer0 {
 	stride = <(1080 * 4)>;
 };
 
 &i2c2 {
 	clock-frequency = <1000000>;
 
 	status = "okay";
 
-	/* ST,FTS @ 49 */
+	touchscreen@49 {
+		compatible = "st,stmfts5";
+		reg = <0x49>;
+
+		pinctrl-0 = <&touchscreen_default>;
+		pinctrl-names = "default";
+
+		interrupts-extended = <&tlmm 125 IRQ_TYPE_LEVEL_LOW>;
+
+		mode-switch-gpios = <&tlmm 136 GPIO_ACTIVE_HIGH>;
+		reset-gpios = <&tlmm 99 GPIO_ACTIVE_LOW>;
+
+		avdd-supply = <&vreg_l19a_3p3>;
+		vdd-supply = <&vreg_l14a_1p8>;
+
+		touchscreen-size-x = <1080>;
+		touchscreen-size-y = <2160>;
+	};
 };
 
 &mdss_dsi0 {
 	vdda-supply = <&vdda_mipi_dsi0_1p2>;
 
 	status = "okay";
 
 	panel@0 {

-- 
2.55.0

