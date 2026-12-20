From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 14:54:22 +0000
Subject: [PATCH v2 1/2] dt-bindings: mfd: maxim,max77843: Describe the
 charger child
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-power-supply-max77843-charger-v2-1-d84ae3806cad@gmail.com>
References: <20261220-power-supply-max77843-charger-v2-0-d84ae3806cad@gmail.com>
In-Reply-To: <20261220-power-supply-max77843-charger-v2-0-d84ae3806cad@gmail.com>
To: cw00.choi@samsung.com, sre@kernel.org, krzk@kernel.org, lee@kernel.org, 
 robh@kernel.org, conor+dt@kernel.org
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778461; l=1391;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Ha00IH0mQY62h16OW8amV8NlZ2wrnk3QIs9qsLciMzs=;
 b=ZpKfibxzk5Or/Oljflsjc4DOwACLlxz/V5G9JnddatErqme7GKc2dYqfanT4XM6FLrjAYR45A
 jKoGnyDL87lBA8M5MF3/LQi/KeI3MAzwYVqLI0Yxw+8ZrM4Z5v6hyDh
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the optional wired charger node separately from the CHARGER
current regulator. Use the existing MFD cell compatible and common power
supply binding.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 .../devicetree/bindings/mfd/maxim,max77843.yaml        | 18 ++++++++++++++++++
 1 file changed, 18 insertions(+)

diff --git a/Documentation/devicetree/bindings/mfd/maxim,max77843.yaml b/Documentation/devicetree/bindings/mfd/maxim,max77843.yaml
index 2e2a2a8..d38a5f0 100644
--- a/Documentation/devicetree/bindings/mfd/maxim,max77843.yaml
+++ b/Documentation/devicetree/bindings/mfd/maxim,max77843.yaml
@@ -27,6 +27,20 @@ properties:
   reg:
     maxItems: 1
 
+  charger:
+    type: object
+    $ref: /schemas/power/supply/power-supply.yaml#
+    unevaluatedProperties: false
+    description:
+      Wired charger sub-device of the MAX77843 PMIC.
+
+    properties:
+      compatible:
+        const: maxim,max77843-charger
+
+    required:
+      - compatible
+
   extcon:
     $ref: /schemas/extcon/maxim,max77843.yaml
 
@@ -72,6 +86,10 @@ examples:
             interrupts = <5 IRQ_TYPE_EDGE_FALLING>;
             reg = <0x66>;
 
+            charger {
+                compatible = "maxim,max77843-charger";
+            };
+
             extcon {
                 compatible = "maxim,max77843-muic";
 

-- 
2.56.1

