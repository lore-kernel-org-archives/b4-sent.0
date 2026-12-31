From: David Heidelberg <david@ixit.cz>
Date: Fri, 01 Jan 2027 00:45:50 +0100
Subject: [PATCH 1/3] arm64: dts: qcom: msm8998-oneplus: Complete NFC
 compatible
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-full-compatible-v1-1-346f70ac4091@ixit.cz>
References: <20270101-full-compatible-v1-0-346f70ac4091@ixit.cz>
In-Reply-To: <20270101-full-compatible-v1-0-346f70ac4091@ixit.cz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Jami Kettunen <jami.kettunen@somainline.org>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Marijn Suijten <marijn.suijten@somainline.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1004; i=david@ixit.cz;
 h=from:subject:message-id; bh=F8ZLVUr+MxG/XlfPnN53jXjCJzcE9ebqaf2oLinC4B0=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrNuk1QL0uUDMe3VYBV129+Fpqa+hlziu4IiXdz
 OlAyA7gzHeJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCazbpNQAKCRBgAj/E00kg
 ckGGD/9wNwaTFkN3Bqa792/J6Hfu39DOrcC/H8ntjuzhBvogLcg6KjkfyOHHLRX+O6nuo5Ih0fd
 lBRL+zhLZuv3aimcb3EVDI730TfwBtJdEnzafW2ghjZUCO86EwzrRGM3igZi1BzP6FVEWzKL+n0
 m3ahzT6M/YKPipaAlHid+zixJE7BtZ4A5Sz8yW8ywbb5wpgdolh6GWk8HXaiwH2HAji26IdPTw9
 V3Ohm7DReMEq1y6937akWCXMjsZd4oPXljn0WNjce4qN1M8gPQwdCTKw+yggVaJ3yRA2S38KkI7
 XSHqa5ddRy+IOLsJvjGOqehx9Av8Ve9JLrRpzDaD6sTt5prURQxC15zR0L5Rercqzraevy3YjhM
 aaBY/jAe3ULjE2jQTIczELpimGz0p432SDQOtR5a2Fc58nmUwMdXktf9lsIohbr8sW5fqWITrYq
 vEjaWnKARMBmWcAoXaqo32vckWMtlEBITqbtv9TDnGsphzf7+bVrxBg+GjX3ehLgswryUVAXVDt
 y9Ru4aAQag7dMr0YwSupmxukayQ3tOMKdl2XnRmPXvE55au2JhzNHYAbWjEVxQhWXILPfjqUa/y
 RHspgjo18nc1L/62bKbIgWjO8UglHSoYqqloLOwV81a17rPHJXugYTluyG/8ON2wWr3Q7GUWhCx
 RbEEP11Lz0B4PCw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The device stated by initial commit is PN553, thus define it.

Fixes: 726111e68719 ("arm64: dts: qcom: msm8998-oneplus-common: Add NFC")
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi b/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi
index e6a69d942a4a4..64be1d6bbda22 100644
--- a/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/msm8998-oneplus-common.dtsi
@@ -200,17 +200,18 @@ rmi4_f12: rmi4-f12@12 {
 		};
 	};
 };
 
 &blsp1_i2c6 {
 	status = "okay";
 
 	nfc@28 {
-		compatible = "nxp,nxp-nci-i2c";
+		compatible = "nxp,pn553",
+			     "nxp,nxp-nci-i2c";
 		reg = <0x28>;
 
 		interrupt-parent = <&tlmm>;
 		interrupts = <92 IRQ_TYPE_LEVEL_HIGH>;
 
 		enable-gpios = <&tlmm 116 GPIO_ACTIVE_HIGH>;
 
 		pinctrl-names = "default";

-- 
2.55.0

