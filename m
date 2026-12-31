From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:37 +0800
Subject: [PATCH v3 1/9] dt-bindings: iio: dac: adi,ad5758: add the supplies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-1-cdb880ce3280@analog.com>
References: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
In-Reply-To: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=2845;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=aPSlDlKCX17XslBfUYVIH2Lo21K3La+IIMzyCS3kJPo=;
 b=cWRjL31ZHdBE8JyI+iOWcuYaODFoHNQiNfXxM2M0V2hCD+s/npzvi3Rrb6S9KqDOGOr+Iy3Hk
 NYTEQFrgTaWBQWsuMznTqVvH7F85M+dq9nQiO6VFbFpJ66aqQbAK4Ly
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The AD5758 has four supply pins, AVDD1, AVDD2, AVSS and VLOGIC, but
the binding describes none of them. Add them.

AVDD1, AVDD2 and VLOGIC are needed for the device to work. AVDD2 may
share the supply of AVDD1, and VLOGIC may be driven by the VLDO
output. AVSS can be tied to AGND only for a unipolar current output;
the data sheet gives a negative maximum for a unipolar voltage output
and the bipolar ranges need a negative AVSS. Require avss-supply for
the voltage output and for the current ranges whose lower limit is not
0 or 4000 uA.

Devicetrees that do not describe the supplies now get a warning from
dtbs_check. I found no users in the tree.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 .../devicetree/bindings/iio/dac/adi,ad5758.yaml    | 39 ++++++++++++++++++++++
 1 file changed, 39 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml b/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
index a0f2649129e0..a9b040ac3dee 100644
--- a/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
+++ b/Documentation/devicetree/bindings/iio/dac/adi,ad5758.yaml
@@ -18,6 +18,20 @@ properties:
 
   spi-cpha: true
 
+  avdd1-supply:
+    description: Positive analog supply on the AVDD1 pin.
+
+  avdd2-supply:
+    description: Positive low voltage analog supply on the AVDD2 pin.
+
+  avss-supply:
+    description:
+      Negative analog supply on the AVSS pin. Optional only for unipolar
+      current output, where AVSS may be tied to AGND.
+
+  vlogic-supply:
+    description: Digital supply on the VLOGIC pin.
+
   adi,dc-dc-mode:
     $ref: /schemas/types.yaml#/definitions/uint32
     enum: [1, 2, 3]
@@ -97,6 +111,9 @@ required:
   - reg
   - spi-cpha
   - adi,dc-dc-mode
+  - avdd1-supply
+  - avdd2-supply
+  - vlogic-supply
 
 allOf:
   - $ref: /schemas/spi/spi-peripheral-props.yaml#
@@ -114,6 +131,24 @@ allOf:
         adi,range-microamp: false
       required:
         - adi,range-microvolt
+  - if:
+      anyOf:
+        - properties:
+            adi,dc-dc-mode:
+              const: 2
+          required:
+            - adi,dc-dc-mode
+        - properties:
+            adi,range-microamp:
+              items:
+                - not:
+                    enum: [0, 4000]
+                - {}
+          required:
+            - adi,range-microamp
+    then:
+      required:
+        - avss-supply
 
 unevaluatedProperties: false
 
@@ -128,6 +163,10 @@ examples:
             reg = <0>;
             spi-max-frequency = <1000000>;
             spi-cpha;
+            avdd1-supply = <&avdd1>;
+            avdd2-supply = <&avdd2>;
+            avss-supply = <&avss>;
+            vlogic-supply = <&vlogic>;
 
             reset-gpios = <&gpio 22 0>;
 

-- 
2.53.0

