From: Mayank Raut <msingh2127@gmail.com>
Date: Sat, 19 Dec 2026 10:50:07 +0000
Subject: [PATCH 1/2] dt-bindings: interrupt-controller:
 amlogic,meson-gpio-intc: Add SC2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-sc2-irqchip-v1-1-597cbd5e5f05@gmail.com>
References: <20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com>
In-Reply-To: <20261219-sc2-irqchip-v1-0-597cbd5e5f05@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797677426; l=1049;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=EvdLo5vcDF87uKgWz7NhNXsyu7nZDiPXbOLeQhhKqgY=;
 b=0shOAHEiYXw8GgDzZIA0h/AJu2K47HE7XpwXyj7a5xVckW/Uu8HeLy4G+Lr+aKxCwTE2DUOZC
 tKRT5OICi5vADYsNts2KUBJVR4MRonuwHN643wExyXH0qnOKE98TDSB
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
index d26671913e89..744fed16ba92 100644
--- a/Documentation/devicetree/bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml
+++ b/Documentation/devicetree/bindings/interrupt-controller/amlogic,meson-gpio-intc.yaml
@@ -35,6 +35,7 @@ properties:
               - amlogic,meson-sm1-gpio-intc
               - amlogic,meson-a1-gpio-intc
               - amlogic,meson-s4-gpio-intc
+              - amlogic,meson-sc2-gpio-intc
               - amlogic,a4-gpio-intc
               - amlogic,a4-gpio-ao-intc
               - amlogic,a5-gpio-intc

-- 
2.43.0

