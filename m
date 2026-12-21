From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:28 +0000
Subject: [PATCH 4/5] dt-bindings: power: supply: max17042: Add a
 temperature io-channel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-max17042-v1-4-90ae61a26cc5@enser.io>
References: <20261221-b4-max17042-v1-0-90ae61a26cc5@enser.io>
In-Reply-To: <20261221-b4-max17042-v1-0-90ae61a26cc5@enser.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839314; l=1646;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=CUQTEq3jEqbOe6EH4dUVIkn3FPyE3UYzpht0FjUb3qY=;
 b=Lv1PwQvnRgsUxuZ1PBdy37yPMKs3dttG85AC94Bz0rBooXq7McFFzAGjsBhRHLviSaHVTDMj6
 ZS+UXFks1SKAvElQjPYFfAogyQJgKxQXNCG/OeE06QvSdEwQ4Y6CeBV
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
battery temperature from it.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 .../devicetree/bindings/power/supply/maxim,max17042.yaml         | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/Documentation/devicetree/bindings/power/supply/maxim,max17042.yaml b/Documentation/devicetree/bindings/power/supply/maxim,max17042.yaml
index 2d9bad1c658c..19e509f52bc9 100644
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

-- 
2.56.1

