From: Erik Peterson <emcp@enser.io>
Date: Thu, 24 Dec 2026 03:28:52 +0000
Subject: [PATCH v2 4/6] dt-bindings: power: supply: max17042: Add a
 temperature io-channel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-max17042-v2-4-56e1d576995b@enser.io>
References: <20261224-b4-max17042-v2-0-56e1d576995b@enser.io>
In-Reply-To: <20261224-b4-max17042-v2-0-56e1d576995b@enser.io>
To: Sebastian Reichel <sre@kernel.org>
Cc: Hans de Goede <hansg@kernel.org>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Sebastian Krzyszkowiak <sebastian.krzyszkowiak@puri.sm>, 
 Purism Kernel Team <kernel@puri.sm>, Rob Herring <robh@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Andr=C3=A9_Draszik?= <andre.draszik@linaro.org>, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082930; l=1842;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=ImU5y26RvHMhsd4lyEd582R3fb08O51w3dyf8XWYfYo=;
 b=kHGzLjVbzycGTNHPmzszX/k5RviD0zJJegHEuNbCFAVORzZpAbC1x2maJIRzYzLIxc1/La1Xz
 h/BsCOOUKj2AUi9RGbME7iKFhueFp8vlM2LWDrlIsCQlS1OQnrfAzry
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some boards wire the battery thermistor to an ADC elsewhere, not to the
gauge, and set the gauge's CONFIG.TEX bit so that it does not measure
temperature itself. The Samsung Galaxy Tab S7+ is one: the thermistor is
on AMUX_THM1 of the PM8150L PMIC, and the MAX77705 gauge's Temp register
holds only what the vendor firmware wrote to it.

Allow such a board to name the ADC channel, so the driver can report the
battery temperature from it. The driver looks the channel up by name,
so io-channel-names is required with io-channels.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 .../devicetree/bindings/power/supply/maxim,max17042.yaml     | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/Documentation/devicetree/bindings/power/supply/maxim,max17042.yaml b/Documentation/devicetree/bindings/power/supply/maxim,max17042.yaml
index 2d9bad1c658c..44ae3bc07844 100644
--- a/Documentation/devicetree/bindings/power/supply/maxim,max17042.yaml
+++ b/Documentation/devicetree/bindings/power/supply/maxim,max17042.yaml
@@ -43,6 +43,15 @@ properties:
       Resistance of rsns resistor in micro Ohms (datasheet-recommended value is 10000).
       Defining this property enables current-sense functionality.
 
+  io-channels:
+    maxItems: 1
+    description:
+      ADC channel that measures the battery's thermistor, on boards that
+      wire the thermistor to an ADC instead of the gauge.
+
+  io-channel-names:
+    const: temp
+
   maxim,cold-temp:
     $ref: /schemas/types.yaml#/definitions/int32
     description:
@@ -67,6 +76,9 @@ properties:
       Voltage threshold to report battery as over voltage (in mV).
       Default is not to report over-voltage events.
 
+dependentRequired:
+  io-channels: [ io-channel-names ]
+
 required:
   - compatible
   - reg

-- 
2.56.1

