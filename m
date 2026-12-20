From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sun, 20 Dec 2026 09:10:56 +0000
Subject: [PATCH 1/2] dt-bindings: mfd: maxim,max77843: Describe the charger
 child
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-power-supply-max77843-charger-v1-1-693fe7c64583@gmail.com>
References: <20261220-power-supply-max77843-charger-v1-0-693fe7c64583@gmail.com>
In-Reply-To: <20261220-power-supply-max77843-charger-v1-0-693fe7c64583@gmail.com>
To: lee@kernel.org, sre@kernel.org, conor+dt@kernel.org, 
 cw00.choi@samsung.com, robh@kernel.org, krzk@kernel.org
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757855; l=1391;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Ha00IH0mQY62h16OW8amV8NlZ2wrnk3QIs9qsLciMzs=;
 b=rLGC+pR6dzoSfmZwzdgvRU5hbCAuH2VgMASdgG+r2pqR5kYwRG3w3knPagpU9Uzp5UaNh2Fqe
 1Va29aRtRXxDmsvqqceYmUk7DttLe493MeQunMNfrYgE+YT4Il4IogL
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

