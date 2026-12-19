From: Mayank Raut <msingh2127@gmail.com>
Date: Sat, 19 Dec 2026 11:02:05 +0000
Subject: [PATCH 1/2] dt-bindings: clock: amlogic: Add SC2 PLL and
 peripherals clock controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-sc2-clk-v1-1-89127d2e7feb@gmail.com>
References: <20261219-sc2-clk-v1-0-89127d2e7feb@gmail.com>
In-Reply-To: <20261219-sc2-clk-v1-0-89127d2e7feb@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Yu Tu <yu.tu@amlogic.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797678126; l=1644;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=ZFMOOiZ4Ft0+Ycg11/zv252Ps54hhPYUKND6K7srhBA=;
 b=jg4ddVvZ3XZX5REosToZnZf9KHOrk8wqJ+aJeQJPinbwXMbPLpfi84+1O4Egs/1ZLsddJ+Umt
 MME10+Smt0fCaGKpfGIfGizHLewgpc6nLFNoELyztrP0XULuPnXkOIq
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Amlogic SC2 (S905X4) clock controllers have the S4 register layout:
all SC2 clock and PLL registers are at the S4 offsets. S4 additionally
has the demodulator and ADC PLL clocks. Reuse the S4 bindings and clock
indices for SC2.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 .../devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml        | 4 +++-
 Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml      | 4 +++-
 2 files changed, 6 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml b/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml
index c229e4f0c1d9..cef864420fc6 100644
--- a/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml
+++ b/Documentation/devicetree/bindings/clock/amlogic,s4-peripherals-clkc.yaml
@@ -12,7 +12,9 @@ maintainers:
 
 properties:
   compatible:
-    const: amlogic,s4-peripherals-clkc
+    enum:
+      - amlogic,s4-peripherals-clkc
+      - amlogic,sc2-peripherals-clkc
 
   reg:
     maxItems: 1
diff --git a/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml b/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml
index d8932ec26ca8..4f5c6ff63b54 100644
--- a/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml
+++ b/Documentation/devicetree/bindings/clock/amlogic,s4-pll-clkc.yaml
@@ -12,7 +12,9 @@ maintainers:
 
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

