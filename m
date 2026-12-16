From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Date: Wed, 16 Dec 2026 12:37:04 +0100
Subject: [PATCH 3/3] arm64: dts: qcom: x1p42100-asus-zenbook-a14: Add the
 embedded controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-b4-asus-hamoa-ec-v1-3-54a0ac6944de@yahoo.com>
References: <20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com>
In-Reply-To: <20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: platform-driver-x86@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797421021; l=976;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=57KCuGZoGu3foa3Fkkr3yPCYOfDlii7GTOgdXb8H7QE=;
 b=wPhS72m76yX2lYLooeGlFlOjgyDTlQASpzM+eHYmvIf+GW9k6QpRBlCDpSbJG1qIurFpA8A78
 kuo4PQlGNNSAAekWrnSN41dwxVS4jRUbGSpGbn4uOz9OQpP0pqL2G76
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the embedded controller at 0x5b on i2c5. It is added only for
the X1P42100 variant (UX3407QA), the one it was tested on.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
 arch/arm64/boot/dts/qcom/x1p42100-asus-zenbook-a14.dtsi | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/x1p42100-asus-zenbook-a14.dtsi b/arch/arm64/boot/dts/qcom/x1p42100-asus-zenbook-a14.dtsi
index b5226c1ae370a1278c476941d0d037b3e1318f90..8f55fd2a5fe27e16c6557ca70d6342c67bddc17f 100644
--- a/arch/arm64/boot/dts/qcom/x1p42100-asus-zenbook-a14.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1p42100-asus-zenbook-a14.dtsi
@@ -86,6 +86,13 @@ &gpu_zap_shader {
 	firmware-name = "qcom/x1p42100/ASUSTeK/zenbook-a14/qcdxkmsucpurwa.mbn";
 };
 
+&i2c5 {
+	embedded-controller@5b {
+		compatible = "asus,zenbook-a14-ux3407qa-ec";
+		reg = <0x5b>;
+	};
+};
+
 &pcie4_port0 {
 	wifi@0 {
 		compatible = "pci17cb,1103";

-- 
2.51.0

