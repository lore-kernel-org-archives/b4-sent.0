From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Date: Wed, 16 Dec 2026 12:37:02 +0100
Subject: [PATCH 1/3] dt-bindings: embedded-controller: Add ASUS Zenbook A14
 UX3407QA EC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-b4-asus-hamoa-ec-v1-1-54a0ac6944de@yahoo.com>
References: <20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com>
In-Reply-To: <20261216-b4-asus-hamoa-ec-v1-0-54a0ac6944de@yahoo.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: platform-driver-x86@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797421021; l=2354;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=VoPPUeenpE1GS6//QFt93txuDn3jpOpTd3UBWG7m36o=;
 b=2Mi8Irn+Xpt8YZtjNaCA4mWpS+F7JkX5qOiuh9CV3FvyG3+iktIDXfRgXuv0d+VFqhvW6IbW0
 nlvdUmeC0PJAlAOcA3aUz2kEWTHYukWK9EKiAVUIGozp30NJkvbfIId
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Snapdragon X1 based Zenbook A14 (UX3407QA) has an ITE embedded
controller with ASUS firmware. It has one I2C interface at 0x5b, used
for the keyboard backlight, the fans and the temperature sensors.

The EC of the Snapdragon X2 Zenbooks (asus,zenbook-a16-ux3607oa-ec) has
the same interface at 0x5b, but its main interface is a Qualcomm derived
one at 0x76. That one does not exist here, so this EC gets its own
binding.

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
 .../asus,zenbook-a14-ux3407qa-ec.yaml              | 53 ++++++++++++++++++++++
 1 file changed, 53 insertions(+)

diff --git a/Documentation/devicetree/bindings/embedded-controller/asus,zenbook-a14-ux3407qa-ec.yaml b/Documentation/devicetree/bindings/embedded-controller/asus,zenbook-a14-ux3407qa-ec.yaml
new file mode 100644
index 0000000000000000000000000000000000000000..a249429fc36d7c6a6c318c6c65e553ee006a6dbc
--- /dev/null
+++ b/Documentation/devicetree/bindings/embedded-controller/asus,zenbook-a14-ux3407qa-ec.yaml
@@ -0,0 +1,53 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/embedded-controller/asus,zenbook-a14-ux3407qa-ec.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: ASUS Zenbook A14 (UX3407QA)-class Embedded Controller
+
+maintainers:
+  - Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
+
+description:
+  The Qualcomm Snapdragon X1 series-based ASUS Zenbook A14 (and similar
+  machines) come with a custom EC firmware. Unlike the Snapdragon X2 based
+  machines, it has no interface derived from the Qualcomm reference ("Hamoa
+  CRD EC") implementation. Everything goes through the custom ASUS interface.
+
+properties:
+  compatible:
+    enum:
+      - asus,zenbook-a14-ux3407qa-ec
+
+  reg:
+    const: 0x5b
+
+  interrupts:
+    maxItems: 1
+
+  "#thermal-sensor-cells":
+    const: 1
+
+  wakeup-source: true
+
+required:
+  - compatible
+  - reg
+
+additionalProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        embedded-controller@5b {
+            compatible = "asus,zenbook-a14-ux3407qa-ec";
+            reg = <0x5b>;
+
+            #thermal-sensor-cells = <1>;
+        };
+    };
+...

-- 
2.51.0

