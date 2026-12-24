From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 01:49:54 -0600
Subject: [PATCH] arm64: dts: qcom: qcs8550-ayntec-thor: Swap speaker
 channels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-thor-swap-speakers-v1-1-5c452a028868@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQrCQAwF0KuEv26gM40W5yriYqipDUI7JKJC6
 d0F3wHejlA3DRTa4fq2sG1FodQRpqWuD2W7oxByn88pZ+HXsjnHpzaOpvWpHiyDzCJjP15OCR2
 huc72/afX23H8ADy9m1tkAAAA
X-Change-ID: 20261224-thor-swap-speakers-434f44707951
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Teguh Sobirin <teguh@sobir.in>, 
 Aaron Kling <webgeek1234@gmail.com>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798098601; l=1380;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=/iipPZFl95QmCDCLJXt42ONCM3WXlnsytMIZuQvJowc=;
 b=ygoNYZ/e8ZxbjlqF07UUtA2hwrI4uU1PsgKuMx6FYhzIDu7nIbihNkCMXeja8LiTizv6m/C9O
 nGu8XuPHaaWByivRBTF/tB7QKLWqjSIYBAaPfbuHq1dm7HfwIZvPgbH
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Thor has speakers wired backwards compared to the other related
devices.

Fixes: ac99695769ba ("arm64: dts: qcom: Add AYN Thor")
Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
This was not noticed during testing for the initial submission. But once
speaker tests were done, it was observed that the speakers were mapped
backwards. This is the case only on the AYN Thor. The other relevant AYN
and Retroid Pocket devices are all correct as-is.
---
 arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts
index 7683911914be3..facced565e48d 100644
--- a/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts
+++ b/arch/arm64/boot/dts/qcom/qcs8550-ayntec-thor.dts
@@ -234,10 +234,16 @@ &remoteproc_adsp {
 
 &spk_amp_l {
 	firmware-name = "qcom/sm8550/ayntec/thor/aw883xx_acf.bin";
+	sound-name-prefix = "Amplifier R";
+
+	awinic,audio-channel = <1>;
 };
 
 &spk_amp_r {
 	firmware-name = "qcom/sm8550/ayntec/thor/aw883xx_acf.bin";
+	sound-name-prefix = "Amplifier L";
+
+	awinic,audio-channel = <0>;
 };
 
 &tlmm {

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261224-thor-swap-speakers-434f44707951

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

