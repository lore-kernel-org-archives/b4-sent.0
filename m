From: Igor Velkov <iav@iav.lv>
Date: Tue, 15 Dec 2026 19:22:00 +0000
Subject: [PATCH v2 2/4] dt-bindings: usb: vialab,vl817: Limit the port
 numbers to four
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-h64-usb-fault-leds-v2-2-2ec9f8eb7b14@iav.lv>
References: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
In-Reply-To: <20261215-h64-usb-fault-leds-v2-0-2ec9f8eb7b14@iav.lv>
To: Heiko Stuebner <heiko@sntech.de>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Anand Moon <linux.amoon@gmail.com>
Cc: Dennis Gilmore <dgilmore@redhat.com>, devicetree@vger.kernel.org, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Icenowy Zheng <uwu@icenowy.me>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1004; i=iav@iav.lv;
 h=from:subject:message-id; bh=isYBgje2zJ2gawjY2WEyLvFNCX8RjM26Bp9ESoP6jsw=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmKk6N9Pv39eksv9KzQ9G3ivGzzTzg4XLdSV00+/1Jh6
 sF72/1KOkpZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEZGoZGR5tX2AqIXk1lCcu
 6BzLRuOYo91PnCfz37n59a5J0crynycYGWb7ab/cdkC1OP+gI+vfe8ICxefKwmNMz321iTZq+Hw
 ylg0A
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

VL815 and VL817 have at most four downstream ports. Limit the reg of
the port nodes to 1-4, as genesys,gl850g and terminus,fe11 do.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 Documentation/devicetree/bindings/usb/vialab,vl817.yaml | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/Documentation/devicetree/bindings/usb/vialab,vl817.yaml b/Documentation/devicetree/bindings/usb/vialab,vl817.yaml
index a0653b1d5566..61b0dd99191e 100644
--- a/Documentation/devicetree/bindings/usb/vialab,vl817.yaml
+++ b/Documentation/devicetree/bindings/usb/vialab,vl817.yaml
@@ -36,6 +36,18 @@ properties:
     description:
       phandle to the peer hub on the controller.
 
+  ports:
+    $ref: /schemas/graph.yaml#/properties/ports
+
+    patternProperties:
+      '^port@':
+        $ref: /schemas/graph.yaml#/properties/port
+
+        properties:
+          reg:
+            minimum: 1
+            maximum: 4
+
 required:
   - compatible
   - reg

-- 
2.53.0

