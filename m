From: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
Date: Mon, 07 Dec 2026 20:08:21 +0530
Subject: [PATCH 1/2] arm64: dts: qcom: x1e78100-lenovo-thinkpad-t14s:
 Describe the PCIe M.2 Key M connector
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-pci-m2-glymur-dts-v1-1-adf125da736d@oss.qualcomm.com>
References: <20261207-pci-m2-glymur-dts-v1-0-adf125da736d@oss.qualcomm.com>
In-Reply-To: <20261207-pci-m2-glymur-dts-v1-0-adf125da736d@oss.qualcomm.com>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Hans de Goede <johannes.goede@oss.qualcomm.com>, 
 Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1718;
 i=manivannan.sadhasivam@oss.qualcomm.com; h=from:subject:message-id;
 bh=dbbfkzrdtMa28vBcLte2TrVS3hAlpRPgU5kvIZ9PYsQ=;
 b=owEBbQGS/pANAwAKAVWfEeb+kc71AcsmYgBrFsTfJcbT4xY7Na0n1BMaMOlQPnyUCoS7F4K5Q
 PQmEhL8qBKJATMEAAEKAB0WIQRnpUMqgUjL2KRYJ5dVnxHm/pHO9QUCaxbE3wAKCRBVnxHm/pHO
 9QYpB/0Xl4hnXQBfOj4iYjgDSP0eC/oVZqaLbj43OMmynfOzD5hEfbSZCDS2BO89cMqBLFBHCYa
 9IGfqW9E/BZyhZoNRlEcJD55rixTAh5rjBRQWCrK5fwaZGdZBUjyWjrUio7rWk3Ge0oI+42B1QG
 eOWBa0CT/g9zbOs4hMwz5GdrjfmhEtcGL7B0DoVlmrPzqS3YCCVJkoYIauzCG8/Xt1REenbej9V
 w4AMy1yBfeDbplXOK9hxAIqfNa43SoLeuSA/N+2xV6IgXJ1lstJt8peWRDOcc3H8LvEFb0BOKtR
 s/Jbvuhz6KCZqfXnoLlmwfKrFWKs0bfPPG5nblEl0XRgCdp+
X-Developer-Key: i=manivannan.sadhasivam@oss.qualcomm.com; a=openpgp;
 fpr=C668AEC3C3188E4C611465E7488550E901166008
X-Endpoint-Received: by B4 Relay for manivannan.sadhasivam@oss.qualcomm.com/default with auth_id=461
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This platform has the PCIe M.2 Mechanical Key M connector to connect the
SSDs over the PCIe interface. Hence, describe the connector node and link
it with the PCIe 6 Root Port node.

Signed-off-by: Manivannan Sadhasivam <manivannan.sadhasivam@oss.qualcomm.com>
---
 .../dts/qcom/x1e78100-lenovo-thinkpad-t14s.dtsi    | 32 ++++++++++++++++++++--
 1 file changed, 30 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/x1e78100-lenovo-thinkpad-t14s.dtsi b/arch/arm64/boot/dts/qcom/x1e78100-lenovo-thinkpad-t14s.dtsi
index 9964b377f7e3..00b69124f35b 100644
--- a/arch/arm64/boot/dts/qcom/x1e78100-lenovo-thinkpad-t14s.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1e78100-lenovo-thinkpad-t14s.dtsi
@@ -503,6 +503,28 @@ platform {
 		};
 	};
 
+	nvme-connector {
+		compatible = "pcie-m2-m-connector";
+		vpcie3v3-supply = <&vreg_nvme>;
+
+		ports {
+			#address-cells = <1>;
+			#size-cells = <0>;
+
+			port@0 {
+				#address-cells = <1>;
+				#size-cells = <0>;
+
+				reg = <0>;
+
+				m2_pcie_ep: endpoint@0 {
+					reg = <0>;
+					remote-endpoint = <&pcie6a_port0_ep>;
+				};
+			};
+		};
+	};
+
 	thermal-zones {
 		/* Sensor in the charger area. */
 		charger-thermal {
@@ -1283,8 +1305,6 @@ &pcie5_port0 {
 };
 
 &pcie6a {
-	vddpe-3v3-supply = <&vreg_nvme>;
-
 	pinctrl-0 = <&pcie6a_default>;
 	pinctrl-names = "default";
 
@@ -1299,8 +1319,16 @@ &pcie6a_phy {
 };
 
 &pcie6a_port0 {
+	compatible = "pciclass,0604";
+
 	reset-gpios = <&tlmm 152 GPIO_ACTIVE_LOW>;
 	wake-gpios = <&tlmm 154 GPIO_ACTIVE_LOW>;
+
+	port {
+		pcie6a_port0_ep: endpoint {
+			remote-endpoint = <&m2_pcie_ep>;
+		};
+	};
 };
 
 &pm8550_gpios {

-- 
2.53.0

