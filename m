From: Troels Vognbjerg <hekatombe@gmail.com>
Date: Tue, 15 Dec 2026 11:39:41 +0100
Subject: [PATCH] arm64: dts: qcom: glymur: Fix PDC extended SPI mapping
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-glymur-espi-fix-v1-1-a2681f511ba4@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0NT3fScytzSIt3U4oJM3bTMCt20xCRzSwND05Q0g2QloK6ColSgMNj
 E6FgIv7g0KSs1uQRkjFJtLQBq6nhhcwAAAA==
X-Change-ID: 20261215-glymur-espi-fix-fab79015df0c
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Thomas Gleixner <tglx@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Troels Vognbjerg <hekatombe@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1056; i=hekatombe@gmail.com;
 h=from:subject:message-id; bh=qlrZ8Lzdi930k7dLvxypLL4d595DfguAE2tVrmNwB0A=;
 b=owGbwMvMwCVmo5KxuyxHyZ/xtFoSQ7aiJENDSdHlEs/lt3TjuvoevkjS0Fikd3lzX16luNbjL
 Qu+PWLvmMjCIMbFYCmmyHIqRtdyDsv7s2+VYr/CzGFlAhkiLdLAAAQsDHy5iXmlRjpGeqbahnqG
 RjrGOkYMXJwCMNVVXgx/xbulJrPtd+k59+Sm5U/DyU07mwTfetXl3ljLt7q5P+QQHyPDnel1xU7
 FmTNXtblXi4T91Qy6JXoztHv9AYfrJRsf2jHzAwA=
X-Developer-Key: i=hekatombe@gmail.com; a=openpgp;
 fpr=CA5C2D399C04EFCDED225DF53C2468BB766C224F
X-Endpoint-Received: by B4 Relay for hekatombe@gmail.com/default with auth_id=1865
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Correct the ESPI mapping in qcom,pdc-ranges so that lid open and
close events are reported again.

Tested on the ASUS Zenbook A14 (UX3407NA) and A16 (UX3607OA).

Fixes: d793f5346645 ("irqchip/qcom-pdc: Handle ESPIs in qcom,pdc-ranges")
Signed-off-by: Troels Vognbjerg <hekatombe@gmail.com>
---
 arch/arm64/boot/dts/qcom/glymur.dtsi | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/arm64/boot/dts/qcom/glymur.dtsi b/arch/arm64/boot/dts/qcom/glymur.dtsi
index 2e347c7e8f43..6e19447ea576 100644
--- a/arch/arm64/boot/dts/qcom/glymur.dtsi
+++ b/arch/arm64/boot/dts/qcom/glymur.dtsi
@@ -6099,7 +6099,7 @@ pdc: interrupt-controller@b220000 {
 					  <130 717 12>,
 					  <142 251 5>,
 					  <147 796 16>,
-					  <171 4104 36>;
+					  <171 4136 36>;
 			#interrupt-cells = <2>;
 			interrupt-parent = <&intc>;
 			interrupt-controller;

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-glymur-espi-fix-fab79015df0c

Best regards,
--  
Troels Vognbjerg <hekatombe@gmail.com>

