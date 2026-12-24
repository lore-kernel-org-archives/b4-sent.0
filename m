From: Xianwei Zhao <xianwei.zhao@amlogic.com>
Date: Thu, 24 Dec 2026 06:53:26 +0000
Subject: [PATCH v9 1/2] dt-bindings: thermal: amlogic: Add A9 thermal
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-a9-thermal-v9-1-6b13e99ebd10@amlogic.com>
References: <20261224-a9-thermal-v9-0-6b13e99ebd10@amlogic.com>
In-Reply-To: <20261224-a9-thermal-v9-0-6b13e99ebd10@amlogic.com>
To: Guillaume La Roque <glaroque@baylibre.com>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-pm@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xianwei Zhao <xianwei.zhao@amlogic.com>, 
 Conor Dooley <conor.dooley@microchip.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798095208; l=1125;
 i=xianwei.zhao@amlogic.com; s=20251216; h=from:subject:message-id;
 bh=GjrKob31FA8QVoReKyvXs6DrTJSlzRoquIYpPrA3DFs=;
 b=Mv8rPTRBqvHN4fQjmfPBlGZsQ873il5fFrQKK4hsFUEqIlSUovQ6vk2DrA0sZth5nGZ6l4WRo
 zfM3534LtX8Ae6nR8gTIaalzfbkLE4I3O3XG6/TGGXBaSpQw9xOxuaK
X-Developer-Key: i=xianwei.zhao@amlogic.com; a=ed25519;
 pk=dWwxtWCxC6FHRurOmxEtr34SuBYU+WJowV/ZmRJ7H+k=
X-Endpoint-Received: by B4 Relay for xianwei.zhao@amlogic.com/20251216 with auth_id=578
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the thermal controller compatibles for the Amlogic A9 SoC.

Acked-by: Conor Dooley <conor.dooley@microchip.com>
Signed-off-by: Xianwei Zhao <xianwei.zhao@amlogic.com>
---
 Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml b/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml
index d125e92742a0..5d443e5ce6dd 100644
--- a/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml
+++ b/Documentation/devicetree/bindings/thermal/amlogic,thermal.yaml
@@ -27,6 +27,7 @@ properties:
           - const: amlogic,t7-thermal
       - enum:
           - amlogic,a1-cpu-thermal
+          - amlogic,a9-thermal
           - amlogic,t7-thermal
 
   reg:
@@ -88,7 +89,9 @@ allOf:
       properties:
         compatible:
           contains:
-            const: amlogic,t7-thermal
+            enum:
+              - amlogic,a9-thermal
+              - amlogic,t7-thermal
     then:
       properties:
         clocks:

-- 
2.52.0

