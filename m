From: Joseph Telaak <joseph@telaak.dev>
Date: Tue, 01 Dec 2026 02:00:25 -0500
Subject: [PATCH net-next v2 1/3] dt-bindings: net: ethernet-controller:
 Allow a device-specific nvmem cell
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-sf19a2890-gmac-v2-1-8d2c513db496@telaak.dev>
References: <20261201-sf19a2890-gmac-v2-0-8d2c513db496@telaak.dev>
In-Reply-To: <20261201-sf19a2890-gmac-v2-0-8d2c513db496@telaak.dev>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Richard Cochran <richardcochran@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Jose Abreu <joabreu@synopsys.com>, 
 Maxime Chevallier <maxime.chevallier@bootlin.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>
Cc: Chuanhong Guo <gch981213@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, linux-mips@vger.kernel.org, 
 netdev@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Joseph Telaak <joseph@telaak.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796108426; l=1564;
 i=joseph@telaak.dev; s=20261104; h=from:subject:message-id;
 bh=gm0UQsn5c3RU45CmHud5k6AiHLdpX1zxtixaxoc2xy0=;
 b=pAq93ddqUgIvZ/+REgi+ZKLgCRPl2KTOp0Fqb/qzuLcSt4BA2aFymFRGVrzcCZMbdCYsxxXlQ
 tSz8jxoBU2sAQSCakcLt3MmD26s3zj5NFDRuOxE7pJ8UzodkcBIy9rv
X-Developer-Key: i=joseph@telaak.dev; a=ed25519;
 pk=oQI+UfddlZ0wK2ac4WKOGNjUl1ZEN8j9ZVFSqEDoNP0=
X-Endpoint-Received: by B4 Relay for joseph@telaak.dev/20261104 with auth_id=1404
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An Ethernet controller may take more from nvmem than its MAC address,
such as a factory calibration. Every MAC binding includes
ethernet-controller.yaml, which allows only the mac-address cell, so no
binding can add a cell of its own.

Allow a second cell after mac-address, which the device's binding names
and describes. The first user is the Siflower SF19A2890 GMAC, whose
RGMII delay lines are calibrated per unit at the factory.

Signed-off-by: Joseph Telaak <joseph@telaak.dev>
---
 .../devicetree/bindings/net/ethernet-controller.yaml          | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/net/ethernet-controller.yaml b/Documentation/devicetree/bindings/net/ethernet-controller.yaml
index 30b2a335116e..da27ff8012eb 100644
--- a/Documentation/devicetree/bindings/net/ethernet-controller.yaml
+++ b/Documentation/devicetree/bindings/net/ethernet-controller.yaml
@@ -22,12 +22,17 @@ properties:
       Specifies maximum speed in Mbit/s supported by the device.
 
   nvmem-cells:
-    maxItems: 1
+    minItems: 1
+    maxItems: 2
     description:
-      Reference to an nvmem node for the MAC address
+      Reference to an nvmem node for the MAC address, then optionally to a
+      cell that the device's own binding describes
 
   nvmem-cell-names:
-    const: mac-address
+    minItems: 1
+    items:
+      - const: mac-address
+      - description: Named by the device's own binding
 
   phy-connection-type:
     description:

-- 
Git-155)

