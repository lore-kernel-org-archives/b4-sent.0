From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Fri, 11 Dec 2026 02:51:18 +0100
Subject: [PATCH RFC 7/7] arm64: dts: qcom: sm8250-xiaomi-enuma: add the
 SDX55M modem
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-work-sdx55m-rfc-b4-v1-7-760486466777@dawidwrobel.com>
References: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
In-Reply-To: <20261211-work-sdx55m-rfc-b4-v1-0-760486466777@dawidwrobel.com>
To: Manivannan Sadhasivam <mani@kernel.org>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, Bjorn Helgaas <bhelgaas@google.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Abel Vesa <abelvesa@kernel.org>, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Kishore Batta <kishore.batta@oss.qualcomm.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Johan Hovold <johan@kernel.org>, 
 Chris Lew <christopher.lew@oss.qualcomm.com>, 
 Daniel J Blueman <daniel@quora.org>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, mhi@lists.linux.dev, 
 linux-arm-msm@vger.kernel.org, linux-pci@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2212; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=5dGgXIkJl83EHBH7ULcRAPHnX0tTAvur2gJpJfUr3e8=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWRLh4u51rYKWE443vvvpHZzXXncreqXQhnl01wi//BPr
 vV3O/Ooo5SFQYyLQVZMkUUvLWiPVfDL7+9e/A6HmcPKBDKEgYtTACay7STDb/ZvLxbfeq9VZ2n7
 Mca8+GRt7D7G47fLGf1ysvYtir49bQXD/9CorI+N3AJNEkK3RDfwsrX2++llye2TuzL3+4JslRh
 ZDgA=
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Xiaomi Pad 5 Pro 5G carries a flashless SDX55M modem on PCIe2.

- Enable PCIe2 and its PHY, and describe the modem on the root port as
  flashless.
- Route the controller's MSIs through the GIC, because the modem's
  writes to the DesignWare iMSI-RX address are not terminated in the
  controller: they reach the SMMU, which faults them, so every MHI
  event is lost.
- Drive AP2MDM_STATUS (gpio56) high, as downstream does; the modem
  stays in SBL unless AP2MDM_STATUS is high.
- Drive AP2MDM_ERRFATAL (gpio57) low, as downstream does.
- Configure the MDM2AP lines (gpio1, gpio3) as inputs.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 arch/arm64/boot/dts/qcom/sm8250-xiaomi-enuma.dts | 49 ++++++++++++++++++++++++
 1 file changed, 49 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8250-xiaomi-enuma.dts b/arch/arm64/boot/dts/qcom/sm8250-xiaomi-enuma.dts
index 45bcc0438138..a91988cf6d8b 100644
--- a/arch/arm64/boot/dts/qcom/sm8250-xiaomi-enuma.dts
+++ b/arch/arm64/boot/dts/qcom/sm8250-xiaomi-enuma.dts
@@ -22,6 +22,55 @@ &display_panel {
 	status = "okay";
 };
 
+&pcie2 {
+	msi-map = <0x0 &intc 0x0 0x1000>;
+	pinctrl-0 = <&pcie2_default_state>, <&mdm2ap_default>,
+		    <&mdm_ap2mdm_status_active>, <&mdm_ap2mdm_errfatal_active>;
+	pinctrl-names = "default";
+
+	status = "okay";
+
+	pcie@0 {
+		wwan@0 {
+			compatible = "pci17cb,0306";
+			reg = <0x10000 0x0 0x0 0x0 0x0>;
+			qcom,flashless;
+		};
+	};
+};
+
+&pcie2_phy {
+	vdda-phy-supply = <&vreg_l5a_0p88>;
+	vdda-pll-supply = <&vreg_l9a_1p2>;
+
+	status = "okay";
+};
+
+&tlmm {
+	mdm2ap_default: mdm2ap-default-state {
+		pins = "gpio1", "gpio3";
+		function = "gpio";
+		drive-strength = <8>;
+		bias-disable;
+	};
+
+	mdm_ap2mdm_status_active: mdm-ap2mdm-status-active-state {
+		pins = "gpio56";
+		function = "gpio";
+		drive-strength = <16>;
+		bias-disable;
+		output-high;
+	};
+
+	mdm_ap2mdm_errfatal_active: mdm-ap2mdm-errfatal-active-state {
+		pins = "gpio57";
+		function = "gpio";
+		drive-strength = <16>;
+		bias-disable;
+		output-low;
+	};
+};
+
 &wifi_0 {
 	qcom,calibration-variant = "Xiaomi_Pad_5Pro_5G";
 };

-- 
2.56.1

