From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:07:53 +0000
Subject: [PATCH v2 1/4] dt-bindings: clock: amlogic: Add SC2 PLL and
 peripheral controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-sc2-clk-v2-1-028b71d9e1a6@gmail.com>
References: <20261222-sc2-clk-v2-0-028b71d9e1a6@gmail.com>
In-Reply-To: <20261222-sc2-clk-v2-0-028b71d9e1a6@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Yu Tu <yu.tu@amlogic.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930473; l=2142;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=oMVQ14n/YKVKNiLRjovk4hUT1ARRXhxyu0Oy/m7iwkQ=;
 b=Ao44Lem70Ecu/T/gJ6tgidMqBJd7GRWM7QkwXAG5x/61To2E6yHOqbN+q281q4uFRmdp1k04h
 RDJsqkELYsQCp56/oQEdTWHQrJCqcuqQsvnOnAWJ5m3CYeBZIvlVUyc
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

SC2 shares the S4 clock indices for common clocks, but uses a different
HiFi PLL fractional base and lacks the demodulator clocks. Give each
controller its own compatible without an S4 fallback.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 .../devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml      | 6 ++++--
 Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml    | 6 ++++--
 2 files changed, 8 insertions(+), 4 deletions(-)

diff --git a/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml b/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml
index c229e4f0c1d9..6f8cc01ff2ed 100644
--- a/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml
+++ b/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml
@@ -5,14 +5,16 @@
 $id: http://devicetree.org/schemas/clock/amlogic,s4-peripherals-clkc.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Amlogic S4 Peripherals Clock Controller
+title: Amlogic S4 and SC2 Peripherals Clock Controller
 
 maintainers:
   - Yu Tu <yu.tu@amlogic.com>
 
 properties:
   compatible:
-    const: amlogic,s4-peripherals-clkc
+    enum:
+      - amlogic,s4-peripherals-clkc
+      - amlogic,sc2-peripherals-clkc
 
   reg:
     maxItems: 1
diff --git a/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml b/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml
index d8932ec26ca8..72507384538a 100644
--- a/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml
+++ b/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml
@@ -5,14 +5,16 @@
 $id: http://devicetree.org/schemas/clock/amlogic,s4-pll-clkc.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Amlogic S4 PLL Clock Controller
+title: Amlogic S4 and SC2 PLL Clock Controller
 
 maintainers:
   - Yu Tu <yu.tu@amlogic.com>
 
 properties:
   compatible:
-    const: amlogic,s4-pll-clkc
+    enum:
+      - amlogic,s4-pll-clkc
+      - amlogic,sc2-pll-clkc
 
   reg:
     maxItems: 1

-- 
2.43.0

