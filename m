From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sun, 13 Dec 2026 20:51:57 +0300
Subject: [PATCH net-next v11 3/3] MAINTAINERS: Add Cortina CS7542 MDIO
 controller entry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-cs7542-mdio-v11-3-bf2c61c09dd7@gmail.com>
References: <20261213-b4-cs7542-mdio-v11-0-bf2c61c09dd7@gmail.com>
In-Reply-To: <20261213-b4-cs7542-mdio-v11-0-bf2c61c09dd7@gmail.com>
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andrew Lunn <andrew@lunn.ch>, 
 Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, Andrew Lunn <andrew+netdev@lunn.ch>
Cc: Markus Elfring <Markus.Elfring@web.de>, 
 Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797184314; l=887;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=IMPryZ8SpL55mudhZ5E9SfdqKlrRLe0VrYBw2EGDtq8=;
 b=/+L5B0TPWJuglfxaYUgD2NovnbjxtL/ASEqeWtzHUTGOHN2ImN/EjSRLsfu1FkI53sb5L1cEU
 dd1F15b0s7qCB8XTbSm1unoNN3W8Ghgz1CROJvjI3nhqDlvPmN89vlB
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

List the binding and driver under the author maintaining the Almond+
platform support, together with the appropriate subsystem mailing list.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
Reviewed-by: Andrew Lunn <andrew@lunn.ch>
---
 MAINTAINERS | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 0675dbf094ac..c252d7f6207f 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -6935,6 +6935,13 @@ S:	Maintained
 F:	Documentation/hwmon/corsair-psu.rst
 F:	drivers/hwmon/corsair-psu.c
 
+CORTINA SYSTEMS CS7542 MDIO CONTROLLER
+M:	Fil Dunsky <filipp.dunsky@gmail.com>
+L:	netdev@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/net/cortina,cs7542-mdio.yaml
+F:	drivers/net/mdio/mdio-cs75xx.c
+
 COUNTER SUBSYSTEM
 M:	William Breathitt Gray <wbg@kernel.org>
 L:	linux-iio@vger.kernel.org

-- 
2.53.0

