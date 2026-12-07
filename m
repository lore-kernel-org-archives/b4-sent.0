From: Michael Reeves <michael.reeves077@gmail.com>
Date: Mon, 07 Dec 2026 12:34:58 +0000
Subject: [PATCH v6 2/8] dt-bindings: input: Add common HID properties
 schema
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-apple-mtp-keyboard-v6-2-5981a5a9700d@gmail.com>
References: <20261207-b4-apple-mtp-keyboard-v6-0-5981a5a9700d@gmail.com>
In-Reply-To: <20261207-b4-apple-mtp-keyboard-v6-0-5981a5a9700d@gmail.com>
To: Sven Peter <sven@kernel.org>, Janne Grunau <j@jannau.net>, 
 Neal Gompa <neal@gompa.dev>, Jassi Brar <jassisinghbrar@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Jiri Kosina <jikos@kernel.org>, 
 Benjamin Tissoires <bentiss@kernel.org>, 
 Michael Reeves <michael.reeves077@gmail.com>
Cc: asahi@lists.linux.dev, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-input@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796646898; l=1236;
 i=michael.reeves077@gmail.com; s=20261107; h=from:subject:message-id;
 bh=t7EN1ZkYNdmIydhLSTbmDbmk4Hyh/Oh8fykuEQ0DL4U=;
 b=SnRyuTB3t6zBmJr/F/OkKdncQDfJTZAsnKPe6LXHOkD4RpjmTUSiHi3P6JKcmg1/zi3wPFUeB
 9rBeuCZ/ApuBA0PpnDm4CQQrxj+ffnj/hqa9+4w9OQkazIflDajNCLk
X-Developer-Key: i=michael.reeves077@gmail.com; a=ed25519;
 pk=ykwkLcuByJYb/cdLc2UuoYP03pIzwrscEZg30+4tJL8=
X-Endpoint-Received: by B4 Relay for michael.reeves077@gmail.com/20261107 with auth_id=1442
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a shared schema for generic HID device properties, defining
hid-country-code to represent the USB HID bCountryCode value for
localized keyboard layouts.

Signed-off-by: Michael Reeves <michael.reeves077@gmail.com>
---
 Documentation/devicetree/bindings/input/hid.yaml | 21 +++++++++++++++++++++
 1 file changed, 21 insertions(+)

diff --git a/Documentation/devicetree/bindings/input/hid.yaml b/Documentation/devicetree/bindings/input/hid.yaml
new file mode 100644
index 000000000000..38a59e99e3cc
--- /dev/null
+++ b/Documentation/devicetree/bindings/input/hid.yaml
@@ -0,0 +1,21 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/input/hid.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: HID Devices Common Properties
+
+maintainers:
+  - Michael Reeves <michael.reeves077@gmail.com>
+
+properties:
+  hid-country-code:
+    $ref: /schemas/types.yaml#/definitions/uint32
+    default: 0
+    maximum: 255
+    description:
+      USB HID country code (bCountryCode) for the keyboard layout variant.
+      The default value of 0 indicates a non-localized layout.
+
+additionalProperties: true

-- 
2.56.0

