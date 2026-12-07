From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Mon, 07 Dec 2026 15:16:57 +0100
Subject: [PATCH v5 2/3] dt-bindings: arm: qcom: add the Xiaomi Mi Pad 5 Pro
 5G
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-sm8250-xiaomi-enuma-v5-2-6cac04b7cb58@dawidwrobel.com>
References: <20261207-sm8250-xiaomi-enuma-v5-0-6cac04b7cb58@dawidwrobel.com>
In-Reply-To: <20261207-sm8250-xiaomi-enuma-v5-0-6cac04b7cb58@dawidwrobel.com>
To: Bjorn Andersson <andersson@kernel.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Jianhua Lu <lujianhua000@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1093; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=v3j7C+Sv9uOZP6DbSoUfT+gZFROn3RbmtH2bR4GEVUU=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWSL7b+7/Vq1C8+cmozAyedbVI/PUZtRy64q8kqa8Szn/
 eN/fzr0dJSyMIhxMciKKbLopQXtsQp++f3di9/hMHNYmUCGMHBxCsBE1roxMrT+Ub4s9HzPR05P
 3k1nnig/+H2Ed9O8YO9/Lx/I/g395PaV4X+CwMuXKwpm59VtLNrI4ewdYNTIadp22j/qkxiv7Du
 pSwwA
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Mi Pad 5 Pro 5G (enuma) is the modem-equipped variant of the Mi Pad
5 Pro (elish) and shares its board design, so it falls back to the elish
compatible.

Acked-by: Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
 Documentation/devicetree/bindings/arm/qcom.yaml | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index 23d12e07e20f..fbd0077620bc 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1192,11 +1192,12 @@ properties:
               - xiaomi,pipa
           - const: qcom,sm8250
 
-      - description: Xiaomi Mi Pad 5 Pro
+      - description: Xiaomi Mi Pad 5 Pro and Mi Pad 5 Pro 5G
         items:
           - enum:
               - xiaomi,elish-boe
               - xiaomi,elish-csot
+              - xiaomi,enuma
           - const: xiaomi,elish
           - const: qcom,sm8250
 

-- 
2.56.1

