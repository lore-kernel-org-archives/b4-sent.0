From: Albert Wong <nanami@yosoro.hk>
Date: Fri, 01 Jan 2027 18:14:23 +0800
Subject: [PATCH 1/3] dt-bindings: iio: adc: Add Canaan Kendryte K230 SAR
 ADC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-k230-adc-v1-v1-1-44bda47fdd35@yosoro.hk>
References: <20270101-k230-adc-v1-v1-0-44bda47fdd35@yosoro.hk>
In-Reply-To: <20270101-k230-adc-v1-v1-0-44bda47fdd35@yosoro.hk>
To: Albert Wong <nanami@yosoro.hk>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Conor Dooley <conor@kernel.org>, Paul Walmsley <pjw@kernel.org>, 
 Palmer Dabbelt <palmer@dabbelt.com>, Albert Ou <aou@eecs.berkeley.edu>, 
 Alexandre Ghiti <alex@ghiti.fr>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798798472; l=2569;
 i=nanami@yosoro.hk; h=from:subject:message-id;
 bh=rL7k3Jl771iOdQtCgDZ5VwIlEXgxq9ea2lrz7ZkueGI=;
 b=xNBDJN/yJX9yXC6FYamVyRFboQ4ixR3lA15SH1+gwofYzDGbCNn2XsqMDH/t2TCyG0ncMuCH2
 G5viFpVUt9tCBrCtoIFD0M5Yu/5MpvZeIP2U0wOwfSdZLrcCs3MgyyQ
X-Developer-Key: i=nanami@yosoro.hk; a=ed25519;
 pk=547Q2jsqEWm9bjQGtAn/OBVUeMr6sXvlFoaDP8VMPnc=
X-Endpoint-Received: by B4 Relay for nanami@yosoro.hk/default with auth_id=1742
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Device Tree binding for the 6-channel 12-bit low-speed SAR ADC
integrated in the Canaan Kendryte K230 SoC.

Signed-off-by: Albert Wong <nanami@yosoro.hk>
---
 .../bindings/iio/adc/canaan,k230-adc.yaml          | 84 ++++++++++++++++++++++
 1 file changed, 84 insertions(+)

diff --git a/Documentation/devicetree/bindings/iio/adc/canaan,k230-adc.yaml b/Documentation/devicetree/bindings/iio/adc/canaan,k230-adc.yaml
new file mode 100644
index 000000000..665f24ad4
--- /dev/null
+++ b/Documentation/devicetree/bindings/iio/adc/canaan,k230-adc.yaml
@@ -0,0 +1,84 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/iio/adc/canaan,k230-adc.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Canaan Kendryte K230 Low-Speed SAR ADC
+
+maintainers:
+  - Albert Wong <nanami@yosoro.hk>
+
+description:
+  The Canaan Kendryte K230 integrates a 6-channel 12-bit Successive
+  Approximation Register (SAR) low-speed ADC (LSADC).
+
+properties:
+  compatible:
+    const: canaan,k230-adc
+
+  reg:
+    maxItems: 1
+
+  clocks:
+    items:
+      - description: APB bus clock
+      - description: ADC sampling clock
+
+  clock-names:
+    items:
+      - const: apb
+      - const: adc
+
+  resets:
+    items:
+      - description: APB interface reset
+      - description: ADC core reset
+
+  reset-names:
+    items:
+      - const: apb
+      - const: adc
+
+  avdd-supply:
+    description:
+      Analog power supply (AVDD1P8_ADC), also used as the external reference
+      voltage.
+
+  '#io-channel-cells':
+    const: 1
+
+required:
+  - compatible
+  - reg
+  - clocks
+  - clock-names
+  - resets
+  - reset-names
+  - avdd-supply
+  - '#io-channel-cells'
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/clock/canaan,k230-clk.h>
+    #include <dt-bindings/reset/canaan,k230-rst.h>
+
+    soc {
+        #address-cells = <2>;
+        #size-cells = <2>;
+
+        adc@9140d000 {
+            compatible = "canaan,k230-adc";
+            reg = <0x0 0x9140d000 0x0 0x1000>;
+            clocks = <&sysclk K230_LS_ADC_APB_GATE>,
+                     <&sysclk K230_LS_ADC_RATE>;
+            clock-names = "apb", "adc";
+            resets = <&rst RST_ADC_APB>,
+                     <&rst RST_ADC>;
+            reset-names = "apb", "adc";
+            avdd-supply = <&vdd_1v8>;
+            #io-channel-cells = <1>;
+        };
+    };

-- 
2.56.1

