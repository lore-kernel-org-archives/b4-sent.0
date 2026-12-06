From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Date: Sun, 06 Dec 2026 21:24:14 +0100
Subject: [PATCH v4 2/3] dt-bindings: arm: qcom: add the Xiaomi Mi Pad 5 Pro
 5G
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261206-sm8250-xiaomi-enuma-v4-2-1128494edd0e@dawidwrobel.com>
References: <20261206-sm8250-xiaomi-enuma-v4-0-1128494edd0e@dawidwrobel.com>
In-Reply-To: <20261206-sm8250-xiaomi-enuma-v4-0-1128494edd0e@dawidwrobel.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=967; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=C8nOzdktGc+QOV6KIjH5WmD+j+KJrT916aV86bNGbe8=;
 b=kA0DAAoWynV8R6nV7u0ByyZiAGsVxITIPu3gkrS4SqAt+JX0HRYBEhvcSpybZqZXU62R3FV4B
 4h1BAAWCgAdFiEELmZSvDpT6ffu6PtXynV8R6nV7u0FAmsVxIQACgkQynV8R6nV7u3rdgEAxR8E
 0T3yGZXL7LP1RuvxFWN7YMCgpwpkMK6i8ZoxQVoBAPuAAVEjq/2jiDevcCxHkXOqMSOpHwq75Zq
 CuIRF+pEJ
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
 Documentation/devicetree/bindings/arm/qcom.yaml | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/qcom.yaml b/Documentation/devicetree/bindings/arm/qcom.yaml
index 23d12e07e20f..872c5b49816f 100644
--- a/Documentation/devicetree/bindings/arm/qcom.yaml
+++ b/Documentation/devicetree/bindings/arm/qcom.yaml
@@ -1200,6 +1200,11 @@ properties:
           - const: xiaomi,elish
           - const: qcom,sm8250
 
+      - items:
+          - const: xiaomi,enuma
+          - const: xiaomi,elish
+          - const: qcom,sm8250
+
       - items:
           - enum:
               - microsoft,surface-duo2

-- 
2.56.1

