From: David Heidelberg <david@ixit.cz>
Date: Sun, 13 Dec 2026 14:23:38 +0100
Subject: [PATCH v2 3/3] arm64: dts: qcom: sdm845-oneplus: Link fuel gauge
 to charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-oneplus-link-bq-fg-v2-3-971328fc8f8e@ixit.cz>
References: <20261213-oneplus-link-bq-fg-v2-0-971328fc8f8e@ixit.cz>
In-Reply-To: <20261213-oneplus-link-bq-fg-v2-0-971328fc8f8e@ixit.cz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=915; i=david@ixit.cz;
 h=from:subject:message-id; bh=FdAdFo7PbExqN9ShAxD6WP4769EfxNBWQnMQOpcvhk4=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHpxchEWVBB0R7NWlSuXGPSC3kFspkiBDjY1H5
 Z/Y3k7JA4WJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax6cXAAKCRBgAj/E00kg
 csiBD/sGQLgXItWevQl9rBhxA74gks4vSeDmRWn4T18RNFh1RupKIPILmPKckLjbELy9OaVNypk
 YQzbm0hjSSh7pa07hfEi9NB63AQ52kCPBG99nhKYNxx4aD8nvM2fpeGoQpCFxzbCQSOjJl+QGFj
 DzGiY7rIGSwbp+Nq2vpsYzzdBZWBygo5NGKo4kOufpraEAEY4f7BWs2rUcAEqaFiotVvDgX+ljd
 lIP6LVJw8g4zkkyAEUCgJU3/xeJwMiEv7rRvVrfL2G45xUG8Pc3Nw7BtDMTLy+7561ZkGdE+AVs
 dq8pdNoOG5bTpqSe3d+tWwiLMezEWKx9QFjm8KYwYejxnI2w3EaQWvWPiOlOK+s8+mHTXedKqNq
 GlDorpJ3f/Z1RCm/1Bg0zmAe4hyE74QvRGBZuX9J2kbSm1K9ntFF6lS2nBHYsujYFfinq15fG/2
 9n1fkVrNHuQtaH1aR98HrDGcTrg1EOPaz7ddWyCp+4DaWSUaGFUL25qnQxfLjKcJLSlRfiM9OI4
 Ttrwp1CpBSYrQERdu1+HXDArjJGAiN6iyR1C+M8ADue31smvB3UskGePzHZ8oLRva7/QvedqwZM
 kIUnRexR+H4F+Bj/bQfhmQCdqJvkrBPtJ6KeJESQ+5yFQmf59rDvpuRYax88j8+WPsaaOi5hzfl
 5e/gz2by6L52WDA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reference charger on the bq27441 fuel gauge node so OnePlus 6 / 6T
receive external power change notifications from the charger.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
index 4996ce24fee36..a42beda065703 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi
@@ -506,16 +506,18 @@ nfc@28 {
 
 &i2c10 {
 	status = "okay";
 	clock-frequency = <100000>;
 
 	bq27441_fg: bq27441-battery@55 {
 		compatible = "ti,bq27411";
 		reg = <0x55>;
+
+		power-supplies = <&pmi8998_charger>;
 	};
 };
 
 &i2c12 {
 	status = "okay";
 	clock-frequency = <400000>;
 
 	synaptics-rmi4-i2c@20 {

-- 
2.55.0

