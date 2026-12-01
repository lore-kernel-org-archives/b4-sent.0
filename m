From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 12:36:44 +0100
Subject: [PATCH 1/2] dt-bindings: arm: qcom: Add the ASUS ProArt PZ14
 (HT7407NA)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-qcom-asus-proart-pz14-v1-1-84d98e88d8d2@pm.me>
References: <20261201-qcom-asus-proart-pz14-v1-0-84d98e88d8d2@pm.me>
In-Reply-To: <20261201-qcom-asus-proart-pz14-v1-0-84d98e88d8d2@pm.me>
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796125004; l=863;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=Su3W4hrlsM1VyvzGyae1ZCfaYi5g5EQli4NtXUsR6+A=;
 b=7D+lahaQSMd4GaJ/1Xr/yws1yChRR8TgtXCuCDmO9AbI8HEuNT5a5TVYtR6cLFxKM8U5Mchgw
 xCCnRpiCNYRCXcA1fkDph3g3SYWTGhecEnjnLVs7+RsriUyzsRym/Z8
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ASUS ProArt PZ14 (HT7407NA) is a 14 inch tablet with a detachable
keyboard cover, built on the Snapdragon X2 Elite X2E-88-100. Add its
compatible to the Glymur boards.

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index a71577958..caf6db480 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -97,6 +97,7 @@ properties:
       - items:
           - enum:
               - asus,ascent-qn10
+              - asus,proart-pz14-ht7407na
               - asus,zenbook-a14-ux3407na
               - asus,zenbook-a16-ux3607oa
               - hp,elitebook-x-g2q

-- 
2.56.0

