From: David Heidelberg <david@ixit.cz>
Date: Sat, 12 Dec 2026 23:43:16 +0100
Subject: [PATCH] arm64: dts: qcom: sdm845-oneplus: Link fuel gauge to
 charger
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-oneplus-link-bq-fg-v1-1-e76962a874f0@ixit.cz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTuJ7QKCVzEubPsDo6RgxxoSw
 t2psPwW762kSAKlW7VSwk9UplhgLhX54Rl7sIRisldbG2ssTxHzmJVHiW92H+56BtrG+TY0IYB
 KOCd0shzT++O0ZveC//5PtG07GPWR23YAAAA=
X-Change-ID: 20261212-oneplus-link-bq-fg-ee97bc9d7dde
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1072; i=david@ixit.cz;
 h=from:subject:message-id; bh=cAv+Y05vKrjue6HGQnN2sIOoIOhOUmuT37rirMLqs9U=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHc4Fw6WPRsP+DZTBwfV2nLk9J/W9c858pxIg+
 clICpArE06JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax3OBQAKCRBgAj/E00kg
 cksFD/4oVcaxiJ9K2miIpl4i7mx3nrIDARB64/vNE7nQjYImK5jiDGxLZq8Wm3ShKqJ+UmaCO6Q
 z/7K3jEBlgKC9QMrdhgYzdl/vfqY4nkTAGXWni657SD7cNp9DTjBcy/k5uCPDzpCvJoKGZIPByG
 KI8oXoHUhUDwxtmT8/jcM4t7rO4AjVeysb79ZtilBVmApj15AM21RZGGAkezriO+C8wQmzJ2fmj
 ahEY9nqAUZxXEfHQpq8+2kLjQM4t8Hs1y/dWe/tZXImYQApsss3WIVwFu5BYoa0n+8nZNlvI410
 n0lq1bxdloDFmIb8Jv3RaNjaZDl7krsrBMVO+YiNTktxHcnURObdEYYe+VmvePJGKDOzyXOjqYs
 P5PS42+ZemOjsrdFTLAtKydQyi+FZZvwoWeGpN1at0DZIXCVrUZBlpPtZPs4d49zV6LJP5k31Us
 Q9Y6vH6hijzJcGSLxOwfPbbJISi0AihtKPOoJ/XNm4n4bRcbRM8FUgf4kPqhfeZCMj6JZsLfEKx
 s8wmlUOEbGJiey8JBc5BKmQkYKiFainGdxvMvnAbqQbezYuOjp074qMpCkXEA1gpKgjZFxIa+nJ
 pD6qKbqcjL3DlXPkjqMw6UQuvY6U3K8BPFjxb5ClQkG/nlvgSwyztp7/SjOnQK5LyiUmp2EXzY/
 gjuY5sxYfqXW63w==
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

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261212-oneplus-link-bq-fg-ee97bc9d7dde

Best regards,
--  
David Heidelberg <david@ixit.cz>

