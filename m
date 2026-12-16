From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Wed, 16 Dec 2026 12:23:51 +0100
Subject: [PATCH v2 6/7] arm64: dts: qcom: ideacentre-mini: Set the VA macro
 DMIC sample rate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-x1-ideacentre-mini-prettify-v2-6-83980f537640@oldschoolsolutions.biz>
References: <20261216-x1-ideacentre-mini-prettify-v2-0-83980f537640@oldschoolsolutions.biz>
In-Reply-To: <20261216-x1-ideacentre-mini-prettify-v2-0-83980f537640@oldschoolsolutions.biz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mostafa Saleh <smostafa@google.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797420251; l=902;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=KrB4hG9fRdRpcPjwOatFA04mX0X6lB18TmBDUd59/Cg=;
 b=LKDulQXUxAfnr4Hf3Q5PPN1l44Lfw+r/vwgbezpY4bN2le4UTQ1RFgS8BdslhHZ4q5Ol+PmXB
 Ll9+7cRXMx6Dnl6qxJwYUqbjosZL2iPmTjDgGxcKAMNhBvn1moAL6ZL
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Set qcom,dmic-sample-rate on the LPASS VA macro. This chassis has no
onboard DMICs, but the macro still provides the fsgen clock to tx_macro
and rx_macro.

Tested on an IdeaCentre Mini 01Q8X10, Purwa (X1-26-100).

Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi b/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
index 38ab540d6e74b..84aba32e99fdb 100644
--- a/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
+++ b/arch/arm64/boot/dts/qcom/x1-lenovo-ideacentre-mini-01q8x10.dtsi
@@ -649,6 +649,10 @@ &gpu {
 	status = "okay";
 };
 
+&lpass_vamacro {
+	qcom,dmic-sample-rate = <2400000>;
+};
+
 &mdss {
 	status = "okay";
 };

-- 
2.53.0

