From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:29:43 +0000
Subject: [PATCH 1/2] dt-bindings: net: bluetooth: realtek: Add RTL8822ES
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-rtl8822es-bt-v1-1-106cae069e73@gmail.com>
References: <20261222-rtl8822es-bt-v1-0-106cae069e73@gmail.com>
In-Reply-To: <20261222-rtl8822es-bt-v1-0-106cae069e73@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Vasily Khoruzhick <anarsoul@gmail.com>, 
 Alistair Francis <alistair@alistair23.me>, Max Chou <max.chou@realtek.com>, 
 Hilda Wu <hildawu@realtek.com>, linux-bluetooth@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797931788; l=1965;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=HrPTxihDRDHvx/jth1GKZVZQgRTB0cPE3TkOPZ/KHmI=;
 b=/u0AEt5amLEt1bzAnwikv+VbZavUdYSrHYCBnaW8RxyeFe9xnFb3OhSKrTMsAokOBmnjFhsQa
 41Mk84CfqrlC0gXoMm8qirHAsPugjtEk4DfgmxzmDRA9o/cEdsJqp1t
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RTL8822ES has an SDIO Wi-Fi function and a Bluetooth function on a
UART, like the RTL8822CS. Its Bluetooth part uses the same H5 transport
and setup sequence, and the driver identifies the chip variant at run
time. Document it with realtek,rtl8822cs-bt as the fallback, as for the
RTL8852BS.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 .../devicetree/bindings/net/bluetooth/realtek,bluetooth.yaml     | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/net/bluetooth/realtek,bluetooth.yaml b/Documentation/devicetree/bindings/net/bluetooth/realtek,bluetooth.yaml
index ffdf13b0561d..9a871c37f5ec 100644
--- a/Documentation/devicetree/bindings/net/bluetooth/realtek,bluetooth.yaml
+++ b/Documentation/devicetree/bindings/net/bluetooth/realtek,bluetooth.yaml
@@ -4,14 +4,15 @@
 $id: http://devicetree.org/schemas/net/bluetooth/realtek,bluetooth.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: RTL8723BS/RTL8723CS/RTL8821CS/RTL8822CS/RTL8852BS Bluetooth
+title: RTL8723BS/RTL8723CS/RTL8821CS/RTL8822CS/RTL8822ES/RTL8852BS Bluetooth
 
 maintainers:
   - Vasily Khoruzhick <anarsoul@gmail.com>
   - Alistair Francis <alistair@alistair23.me>
 
 description:
-  RTL8723BS/RTL8723CS/RTL8821CS/RTL8822CS/RTL8852BS is a WiFi + BT chip.
+  RTL8723BS/RTL8723CS/RTL8821CS/RTL8822CS/RTL8822ES/RTL8852BS is a WiFi + BT
+  chip.
   WiFi part is connected over SDIO, while BT is connected over serial. It
   speaks H5 protocol with few extra commands to upload firmware and change
   module speed.
@@ -29,7 +30,9 @@ properties:
               - realtek,rtl8821cs-bt
           - const: realtek,rtl8723bs-bt
       - items:
-          - const: realtek,rtl8852bs-bt
+          - enum:
+              - realtek,rtl8822es-bt
+              - realtek,rtl8852bs-bt
           - const: realtek,rtl8822cs-bt
 
   device-wake-gpios:

-- 
2.43.0

