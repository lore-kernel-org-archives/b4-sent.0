From: David Heidelberg <david@ixit.cz>
Date: Fri, 25 Dec 2026 06:07:10 +0100
Subject: [PATCH 3/3] arm64: dts: qcom: pmi8998: Add DCIN plugin interrupt
 to the charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-smbx-dcin-v1-3-c20bc0c253cd@ixit.cz>
References: <20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz>
In-Reply-To: <20261225-smbx-dcin-v1-0-c20bc0c253cd@ixit.cz>
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1367; i=david@ixit.cz;
 h=from:subject:message-id; bh=DYRzzNODB46rAK/Cw5BUHZnjMBd5GIhehrvvpEp7DT0=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLfn+x7LAVprmXBm+Nmporel8eKzR0HAtlWmXv
 kxsRUTgT9KJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay35/gAKCRBgAj/E00kg
 co+5EAClseuh5gaSnvbRWgSNUWnFCPnZn0sBw5hMsdLOGHgjZWfS2vTHt9o5jkHU36Q5ZqoXzBs
 h1i//An23yR2WN2vygttMJjmiUJCQFQdbpJ/c1D1nL6FEWXTeVE0K3FSUh8+++6zw0IznOVF6Rh
 eV/Bz+Dew9VpxRKrPEgHzw9q9mIliUXifH2703bTcnv2mElPPoSGeq/7ENdSzuOGP2h506RYlhb
 5ytiJfDe13U9hfARKANtUihBkj7Xdu/SAZM/3jA+EV4i0SI2jth15lKnLg+oKhAFu615o32Dq4G
 PKBEiZhc8LAdsmI6UBQo5rMR2opH6ge8TcvSwbxEC/CNf1uhRZhGgE8lRoONiqoREHu0NBGe3nQ
 yM6fR3U4IrhqDBjxbU/HHre9yWFu703olecqOe9Psa27uF5/U9xeHb+/GmHFxnH8jkggv367dkd
 PZNOf55kqVshHAtivP+MUA2NidAkWR14Peaq6v/FOlHrHfHR2I7+9OFZHX3+o/Ux5GTJt5LlAX0
 FbBjCzJqd3uQ4anuTE+z0Do8JhDYaAyMf3zswHGH+9TxVUCO/Tx//ZW0a35ky1FxVFGHj3GM2/G
 oPypjupUcgFY6bmrVokElu6tjVbOAeoQby+JMgQNom8FB7ClvnaITxp9NRxMIzd5zK8W+w2v4Jg
 LQJr6ZTFdlEZy2w==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the DCIN plug-in interrupt so the charger driver can react to
supplies on the DCIN input, such as a wireless power receiver.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/pmi8998.dtsi | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/arch/arm64/boot/dts/qcom/pmi8998.dtsi b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
index c2e09179b1770..c08568af0e30d 100644
--- a/arch/arm64/boot/dts/qcom/pmi8998.dtsi
+++ b/arch/arm64/boot/dts/qcom/pmi8998.dtsi
@@ -12,22 +12,24 @@ pmi8998_lsid0: pmic@2 {
 		pmi8998_charger: charger@1000 {
 			compatible = "qcom,pmi8998-charger";
 			reg = <0x1000>;
 
 			interrupts = <0x2 0x13 0x4 IRQ_TYPE_EDGE_BOTH>,
 				     <0x2 0x12 0x2 IRQ_TYPE_EDGE_BOTH>,
 				     <0x2 0x16 0x1 IRQ_TYPE_EDGE_RISING>,
 				     <0x2 0x13 0x6 IRQ_TYPE_EDGE_RISING>,
-				     <0x2 0x10 0x1 IRQ_TYPE_EDGE_RISING>;
+				     <0x2 0x10 0x1 IRQ_TYPE_EDGE_RISING>,
+				     <0x2 0x14 0x4 IRQ_TYPE_EDGE_BOTH>;
 			interrupt-names = "usb-plugin",
 					  "bat-ov",
 					  "wdog-bark",
 					  "usbin-icl-change",
-					  "chg-state-change";
+					  "chg-state-change",
+					  "dcin-plugin";
 
 			io-channels = <&pmi8998_rradc 3>,
 				      <&pmi8998_rradc 4>;
 			io-channel-names = "usbin_i", "usbin_v";
 
 			status = "disabled";
 		};
 

-- 
2.55.0

