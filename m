From: David Heidelberg <david@ixit.cz>
Date: Thu, 03 Dec 2026 20:53:18 +0100
Subject: [PATCH v4 3/3] arm64: dts: qcom: sdm845-google: Require modem
 socinfo
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-modemsmem-v4-3-49279fa61909@ixit.cz>
References: <20261203-modemsmem-v4-0-49279fa61909@ixit.cz>
In-Reply-To: <20261203-modemsmem-v4-0-49279fa61909@ixit.cz>
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Sibi Sankar <sibi.sankar@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Miro Mraz <mraz.miro@seznam.cz>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Richard Acayan <mailingradian@gmail.com>, linux-arm-msm@vger.kernel.org, 
 linux-remoteproc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1124; i=david@ixit.cz;
 h=from:subject:message-id; bh=WOt1y6lqqAQq7TI9wS5enn5EOBop9czmqqq67w18ibc=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrEciuMLW+U6JrBe3GsaAT7XHw1CVe7NyqaH7Yv
 QUX3zXaTGWJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxHIrgAKCRBgAj/E00kg
 cvPSD/9D/+UV+BOU5xC3a2xizYee1h9rTL0oPQTXdNHh/jGt4T9qSeGzjtGn/fJPpwqsquYTalX
 +jeWfGoqNEYn8dHDXLJgT2tC/MJa9+oGwh2wFkcvzItouJdPDshtZljei2t3hYkblPxEAJ6TCcE
 kg5/4qCCxrVRDJ6ZJvMdbx+LgY3mMk1+fX5V0qHXBFlQLpghkSlwWKHPe5US6iqknyNwD6IIGhV
 lYjm2nAS8yveJ6Ly7JHM5mi8/UBzWNYm6kD5iu5s94iQvcUeADP2dW2bWi2OczrUT5CRixYLm5R
 c8ur/U3bpKKWSeSCCWzeGgt0y5nq914utepHUpDA/dhaUloZ/nw62XF7pwZnwl1de+PpJHITfV5
 dhaFirj29rAJrORM3Jw4Fp+b9k9h2bGSXzs0FBom+JnfXway7KO3nd7T9TBq1fIITvu8JrjeKfj
 RwFsvEyyun5KLNCqIXnPFOgK4WMYvbjZxdiIkJxmMt3bfYvdFJGLhb52zHVfcEM3MBgedVvGOcP
 xwBkylC61D4nB1ccA3cSqxWlrUlhGGUgixlOD1IVxxQfHdUKQkST0cTc3LdQJkUCErw2yTILu3C
 V7ch35N/O9lw3EP5UWRc8yVajP7pq8filoKk6UNNJC649oOv9fDYlY9QJyMNifsggNoPnURWUna
 9XltAzJ4VHxCaAw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The modem firmware on the Google Pixel 3 and Pixel 3 XL reads the SoC
platform information from the first vendor-reserved SMEM item before
booting. Add the google,require-socinfo property to the MSS remoteproc
node so the MSS driver publishes it.

Reviewed-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
index 3c9656b88b696..0a18d9a124566 100644
--- a/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
+++ b/arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi
@@ -426,16 +426,18 @@ &ipa {
 &mdss {
 	status = "okay";
 };
 
 &mss_pil {
 	firmware-name = "qcom/sdm845/Google/blueline/mba.mbn",
 			"qcom/sdm845/Google/blueline/modem.mbn";
 
+	google,require-socinfo;
+
 	status = "okay";
 };
 
 &pm8998_gpios {
 	volume_up_gpio: vol-up-active-state {
 		pins = "gpio6";
 		function = "normal";
 		input-enable;

-- 
2.55.0

