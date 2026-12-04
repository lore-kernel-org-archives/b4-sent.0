From: Fabricio Akio <fabricioakio@gmail.com>
Date: Thu, 03 Dec 2026 23:01:11 -0300
Subject: [PATCH 1/2] dt-bindings: slimbus: qcom,slim-ngd: Add the SDM630's
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-sdm630-slimbus-v1-1-deea19192b3e@gmail.com>
References: <20261203-sdm630-slimbus-v1-0-deea19192b3e@gmail.com>
In-Reply-To: <20261203-sdm630-slimbus-v1-0-deea19192b3e@gmail.com>
To: Srinivas Kandagatla <srini@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Dmitry Baryshkov <lumag@kernel.org>, 
 Martin Botka <martin.botka@somainline.org>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, 
 Krzysztof Kozlowski <krzk@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 Fabricio Akio <fabricioakio@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796349672; l=1167;
 i=fabricioakio@gmail.com; s=20260928; h=from:subject:message-id;
 bh=kiQv7BxmsQU+3/H7COhy3m6bKoDO3iBKU5r3AgoNU8k=;
 b=jg9YvLu1gPPsXIzYfNPxgHbl8QtqAQJJtecFh8MmF716+bt0zTJn1y3tNyPkHHuVPJEH+kPdx
 x4BWQEne0NhDRNhBoRTkwlwXrWq8kKmHGEgoES/E4/ejcW4Xo3FQWnP
X-Developer-Key: i=fabricioakio@gmail.com; a=ed25519;
 pk=TlMUT8bPI/ZQzp2q24BIQTb2qSx/jdUTBlGEXIRCm54=
X-Endpoint-Received: by B4 Relay for fabricioakio@gmail.com/20260928 with auth_id=1076
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SLIMbus controller of the SDM630 reports version 2.0.0 in its
version register. Add a compatible for it, with v2.1.0, the nearest
version the binding has, as the fallback.

Signed-off-by: Fabricio Akio <fabricioakio@gmail.com>
---
 Documentation/devicetree/bindings/slimbus/qcom,slim-ngd.yaml | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/slimbus/qcom,slim-ngd.yaml b/Documentation/devicetree/bindings/slimbus/qcom,slim-ngd.yaml
index 27a92b79c724..4dd479bd762d 100644
--- a/Documentation/devicetree/bindings/slimbus/qcom,slim-ngd.yaml
+++ b/Documentation/devicetree/bindings/slimbus/qcom,slim-ngd.yaml
@@ -18,9 +18,13 @@ description:
 
 properties:
   compatible:
-    enum:
-      - qcom,slim-ngd-v1.5.0        # for MSM8996
-      - qcom,slim-ngd-v2.1.0        # for SDM845
+    oneOf:
+      - enum:
+          - qcom,slim-ngd-v1.5.0        # for MSM8996
+          - qcom,slim-ngd-v2.1.0        # for SDM845
+      - items:
+          - const: qcom,slim-ngd-v2.0.0 # for SDM630
+          - const: qcom,slim-ngd-v2.1.0
 
   reg:
     maxItems: 1

-- 
2.56.1

