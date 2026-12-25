From: David Heidelberg <david@ixit.cz>
Date: Fri, 25 Dec 2026 20:28:53 +0100
Subject: [PATCH v2 1/4] dt-bindings: power: supply: qcom,pmi8998-charger:
 Add DCIN plugin interrupt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-smbx-dcin-v2-1-fc07f2c9d1ab@ixit.cz>
References: <20261225-smbx-dcin-v2-0-fc07f2c9d1ab@ixit.cz>
In-Reply-To: <20261225-smbx-dcin-v2-0-fc07f2c9d1ab@ixit.cz>
To: Casey Connolly <casey.connolly@linaro.org>, 
 Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-pm@vger.kernel.org, 
 devicetree@vger.kernel.org, phone-devel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1391; i=david@ixit.cz;
 h=from:subject:message-id; bh=FEqewDOaNvZJbbR4j/1cfI9axsDj/53PqpWIcf59rUs=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrLsP375jhZObnpgk8vdIUqv6n+YJRtPx8eHH4C
 od089ZY8HiJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCay7D9wAKCRBgAj/E00kg
 cjLXD/4lyuy4PGrWeidUqIKkEm/5xepEvBnKGIBOrfBkTAUjKesD/fLf5Bo/Ce2mXozXS8YrPG3
 svuxqNG5dcoJMU5UpI9XQqZXMDm7489t63MEb+NGIQ0+tEvVz+QwBtujH96SRo85BtRRsP7/Pd/
 OXuJbhz5UA6lWP8gajDCQOaZ+byYR0ZYDxHrZuUNL4JJglY/3FLUMG3T0jmBYXA78vI5crM3VTR
 pmLnv2vVrz/u+Pu74js1eY2oBOO61eP0u0iD0FNOBEkUZHbL26DKQHg+xfu/kv9UgbouWDqLzYK
 FhcuflICWIWvKBD8oGQCTM7ostdrOzLk7O7Uo55dN4K4UZV75aZbXJsMpeH4ub7yhp3obKdLEOV
 o9TFKsVuzAqBzBdJuktaVy2Ao/vxXSuuvafYaPkRjgMiCnuKKnq1DiKvARc/D9enLN8fOGAwGob
 FeUjSJptMGVdoeQX3vcC5wYAKZ7g1rgkdTM+fCIqzBKc9BAGe7XQhuHoc+FXD/2C2IF+k/eD2z7
 rOaENafijJ0z6Yk1eP3heVknfT9IhRMTuYya9JRRMg6hGpu3uEKeQH6yoOn3ERD+ggWr4ki02rE
 0mPW+T/e5SNvYyT/d+KB2dmpXEO3nPANrQ2aCUBkQK1vI9ZrGjnzCXNLUUMa79Kdq+KA11rZFKU
 M5mM81XSVP+PZbg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SMB2 charger has a second DCIN input, which boards with a wireless
power receiver use. Allow describing its plug-in interrupt so the
driver can react to it.

Reviewed-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 .../devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml         | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml b/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml
index 7dfb0823ccbb3..8823117dc2ec4 100644
--- a/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml
+++ b/Documentation/devicetree/bindings/power/supply/qcom,pmi8998-charger.yaml
@@ -15,26 +15,27 @@ properties:
       - qcom,pmi8998-charger
       - qcom,pm660-charger
 
   reg:
     maxItems: 1
 
   interrupts:
     minItems: 4
-    maxItems: 5
+    maxItems: 6
 
   interrupt-names:
     minItems: 4
     items:
       - const: usb-plugin
       - const: bat-ov
       - const: wdog-bark
       - const: usbin-icl-change
       - const: chg-state-change
+      - const: dcin-plugin
 
   io-channels:
     items:
       - description: USB in current in uA
       - description: USB in voltage in uV
 
   io-channel-names:
     items:

-- 
2.55.0

