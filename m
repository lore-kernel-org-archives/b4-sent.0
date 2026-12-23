From: Wenjie Qiao <wenjie.qiao@amlogic.com>
Date: Wed, 23 Dec 2026 07:52:26 +0000
Subject: [PATCH 3/3] dt-bindings: display: add Amlogic IVCS HDMI TX [3/3]
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-ivcs-bridge-v1-3-fafd18e39de8@amlogic.com>
References: <20261223-ivcs-bridge-v1-0-fafd18e39de8@amlogic.com>
In-Reply-To: <20261223-ivcs-bridge-v1-0-fafd18e39de8@amlogic.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-amlogic@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, Wenjie Qiao <wenjie.qiao@amlogic.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798012348; l=3594;
 i=wenjie.qiao@amlogic.com; s=20261223; h=from:subject:message-id;
 bh=Yv8ppRKXd1VqO8ga5M05gnXwcalLGRUV+rMykl5SUsY=;
 b=/Vn7zyd9azZZg3UHHpOGv7v9SORNN+B5GrDU7wdCt2CsTHQuo4NBdWivVO56xziXyso48ghEf
 TEIJKwM+X7PBhRqAjJrfk2cbPYdPDt8uVZdQaKLqKNfrC4fdMhtBknv
X-Developer-Key: i=wenjie.qiao@amlogic.com; a=ed25519;
 pk=cuwaEIAXbeUkQh9w+f/oJ9ZCei1JcBeA854qs492Ab0=
X-Endpoint-Received: by B4 Relay for wenjie.qiao@amlogic.com/20261223 with auth_id=1974
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the DT binding schema for the Amlogic IVCS HDMI transmitter found on
the T7C, S7D and A9 SoCs.

The transmitter is composed of a TOP control block that handles interrupts
and the HPD signal, and a CORE block that generates the TMDS output.
Pixel data arrives from the VENC block in 4:4:4 format, and the TMDS
signal is driven by an external HDMI PHY.

The HPD and DDC pins are muxed through a pinctrl state named "default".

Signed-off-by: Wenjie Qiao <wenjie.qiao@amlogic.com>
---
 .../bindings/display/amlogic,ivcs-hdmi-tx.yaml     | 98 ++++++++++++++++++++++
 1 file changed, 98 insertions(+)

diff --git a/Documentation/devicetree/bindings/display/amlogic,ivcs-hdmi-tx.yaml b/Documentation/devicetree/bindings/display/amlogic,ivcs-hdmi-tx.yaml
new file mode 100644
index 000000000000..70b3906f5f86
--- /dev/null
+++ b/Documentation/devicetree/bindings/display/amlogic,ivcs-hdmi-tx.yaml
@@ -0,0 +1,98 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+# Copyright 2026 Amlogic, Inc.
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/display/amlogic,ivcs-hdmi-tx.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Amlogic IVCS HDMI TX Controller
+
+maintainers:
+  - Wenjie Qiao <wenjie.qiao@amlogic.com>
+
+description: |
+  The Amlogic IVCS HDMI transmitter is the HDMI 2.x TX encoder embedded in
+  the Amlogic T7C, S7D and A9 SoCs. It is composed of
+  - A TOP control block handling the interrupts and the HPD signal
+  - The HDMI controller CORE block generating the TMDS signal
+
+   ___________________________________
+  |            HDMI TOP               |<= HPD
+  |___________________________________|
+  |                  |                |
+  |    HDMI TX Core  | VPU interface  |<= VENC pixel stream
+  |                  |________________|
+  |___________________________________|<=> DDC
+                    |
+             External HDMI PHY  => TMDS
+
+  Pixel data arrives in "4:4:4" format from the VENC block and the VPU
+  interface block feeds it to the HDMI TX core. The TMDS output is driven
+  by the external HDMI PHY connected through the "hdmi" PHY.
+
+  The HPD and DDC pins are muxed with a pinctrl state named
+  "default".
+
+  The HDMI audio output is exposed as a sound DAI connected through the
+  port@2 graph port to the SoC audio controller.
+
+properties:
+  compatible:
+    enum:
+      - amlogic,a9-hdmi-tx
+
+  reg:
+    maxItems: 2
+
+  reg-names:
+    items:
+      - const: top
+      - const: core
+
+  interrupts:
+    maxItems: 1
+
+  pinctrl-names:
+    const: default
+
+  pinctrl-0:
+    minItems: 1
+    maxItems: 2
+    description:
+      HPD and DDC pin groups for the HDMI transmitter
+
+  "#address-cells":
+    const: 1
+
+  "#size-cells":
+    const: 0
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - interrupts
+  - "#address-cells"
+  - "#size-cells"
+  - pinctrl-names
+  - pinctrl-0
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+
+    hdmi_tx: hdmi-tx@fe300000 {
+        compatible = "amlogic,a9-hdmi-tx";
+        reg = <0x0 0xfe300000 0x0 0x10000>,
+              <0x0 0xfe310000 0x0 0x10000>;
+        reg-names = "top",
+                    "core";
+        interrupts = <GIC_SPI 204 IRQ_TYPE_LEVEL_HIGH>;
+        #address-cells = <1>;
+        #size-cells = <0>;
+        pinctrl-names = "default";
+        pinctrl-0 = <&hdmitx_hpd_pins>, <&hdmitx_ddc_pins>;
+
+    };

-- 
2.53.0

