From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:07:38 +0000
Subject: [PATCH v2 1/2] dt-bindings: interrupt-controller:
 amlogic,meson-gpio-intc: Add SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-sc2-irqchip-v2-1-7e272c4024ac@gmail.com>
References: <20261222-sc2-irqchip-v2-0-7e272c4024ac@gmail.com>
In-Reply-To: <20261222-sc2-irqchip-v2-0-7e272c4024ac@gmail.com>
To: Thomas Gleixner <tglx@kernel.org>, Radu Rendec <radu@rendec.net>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Heiner Kallweit <hkallweit1@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-amlogic@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930459; l=992;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=HJQqzNTbSMRd8G3JrfAAmtumq3t06HLYt7aGn83QMWI=;
 b=OfFadFGuBu3crhjltrh9zLQx3Q1BllRGIGFAMaYCOuxPErRFIJI+9tUkMrka54/yCkmCDs2ZL
 T/64s1RBU8gAChZcphpMreNnTgNZHtgP/EoVe7NGa3wo9+nguo3eh+w
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a compatible for the GPIO interrupt controller of the Amlogic SC2
(S905X4) SoC. It is S4-like with 87 GPIO lines.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 .../bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml           | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml b/Documentation/devicetree/bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml
index d26671913e89..eac649f4d057 100644
--- a/Documentation/devicetree/bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml
+++ b/Documentation/devicetree/bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml
@@ -44,6 +44,7 @@ properties:
               - amlogic,s6-gpio-intc
               - amlogic,s7-gpio-intc
               - amlogic,s7d-gpio-intc
+              - amlogic,sc2-gpio-intc
               - amlogic,t7-gpio-intc
           - const: amlogic,meson-gpio-intc
 

-- 
2.43.0

