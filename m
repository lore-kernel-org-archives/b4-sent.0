From: Kyle Hendry <khendry@reliablecontrols.com>
Date: Wed, 09 Dec 2026 09:50:28 -0800
Subject: [PATCH net-next v2 1/3] dt-bindings: net: pcs: renesas,rzn1-miic:
 Document rzn1 resets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-miic-reset-consumer-v2-1-6fb77b895200@reliablecontrols.com>
References: <20261209-miic-reset-consumer-v2-0-6fb77b895200@reliablecontrols.com>
In-Reply-To: <20261209-miic-reset-consumer-v2-0-6fb77b895200@reliablecontrols.com>
To: =?utf-8?q?Cl=C3=A9ment_L=C3=A9ger?= <clement.leger@linux.dev>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Geert Uytterhoeven <geert+renesas@glider.be>, 
 Magnus Damm <magnus.damm@gmail.com>, 
 Lad Prabhakar <prabhakar.mahadev-lad.rj@bp.renesas.com>, 
 Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>
Cc: linux-renesas-soc@vger.kernel.org, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, Kyle Hendry <khendry@reliablecontrols.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796838631; l=1782;
 i=khendry@reliablecontrols.com; s=20260813; h=from:subject:message-id;
 bh=PwJ9gT0ax+n7vLDGa3HQn9EiBVIxaKYlzFcOBnrBvd4=;
 b=EXpYSvgzv8p3ELsU+qN2JWrNH2U1sRBiDRUrbMwL8tCyqyiL3UglQDvs/LGZh3T98khlSl8+h
 Q0VaD1Um8NfCtdIVdTYd/+NQms0Y0j/UUezDFtbiJ9/NQOejQTafWNY
X-Developer-Key: i=khendry@reliablecontrols.com; a=ed25519;
 pk=gbK6oghz3qBlBiaGCsEzALLOtj5VklmsuolHQNhDV5M=
X-Endpoint-Received: by B4 Relay for khendry@reliablecontrols.com/20260813 with auth_id=946
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The rz/n1 miic has 2 optional resets that are similar to the ones on the
rz/t2h. The first one resets a different component on the rz/n1, and the
second resets the mii converter the same as the rz/t2h.

Signed-off-by: Kyle Hendry <khendry@reliablecontrols.com>
---
 Documentation/devicetree/bindings/net/pcs/renesas,rzn1-miic.yaml | 9 +++++----
 1 file changed, 5 insertions(+), 4 deletions(-)

diff --git a/Documentation/devicetree/bindings/net/pcs/renesas,rzn1-miic.yaml b/Documentation/devicetree/bindings/net/pcs/renesas,rzn1-miic.yaml
index f9d39114e667..06cedcc37202 100644
--- a/Documentation/devicetree/bindings/net/pcs/renesas,rzn1-miic.yaml
+++ b/Documentation/devicetree/bindings/net/pcs/renesas,rzn1-miic.yaml
@@ -52,12 +52,12 @@ properties:
 
   resets:
     items:
-      - description: Converter register reset
+      - description: Converter register or timestamp selector reset
       - description: Converter reset
 
   reset-names:
     items:
-      - const: rst
+      - enum: [rst, tsrst]
       - const: crst
 
   renesas,miic-switch-portin:
@@ -109,8 +109,6 @@ allOf:
       properties:
         renesas,miic-switch-portin:
           enum: [1, 2]
-        resets: false
-        reset-names: false
       patternProperties:
         "^mii-conv@[0-5]$":
           properties:
@@ -229,6 +227,9 @@ examples:
               <&sysctrl R9A06G032_CLK_RMII_REF>,
               <&sysctrl R9A06G032_HCLK_SWITCH_RG>;
       clock-names = "mii_ref", "rgmii_ref", "rmii_ref", "hclk";
+      resets = <&sysctrl R9A06G032_RST_TS>,
+               <&sysctrl R9A06G032_RST_MIIC>;
+      reset-names = "tsrst", "crst";
       renesas,miic-switch-portin = <MIIC_GMAC2_PORT>;
       power-domains = <&sysctrl>;
 

-- 
2.53.0

