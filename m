From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:54 +0530
Subject: [PATCH 2/6] dt-bindings: soc: mediatek: Add the MT6983 tinysys SCP
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-scp-v1-2-c971ecd4f07f@yahoo.com>
References: <20261213-aries-scp-v1-0-c971ecd4f07f@yahoo.com>
In-Reply-To: <20261213-aries-scp-v1-0-c971ecd4f07f@yahoo.com>
To: Jassi Brar <jassisinghbrar@gmail.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jjian Zhou <Jjian.Zhou@mediatek.com>, Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>
Cc: linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150893; l=2867;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=RiQWncVaZtQRzp4ue05IdD/t6ClfjH4Vltd2o1nw/dc=;
 b=tETY1dBF5uEebgxpDX7qEMKRzaasLbTo/jZSRAloxXwzf7ww7pPiQJVZggvFYB1qBDt32SFvQ
 p1lBuYdaslFCCEXiMM1dNB7l0kvnIy8q9goeJdd9uiJisOGXIpckR6z
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The System Companion Processor of the MT6983 (Dimensity 9000) is a
RISC-V core running a "tinysys" firmware installed by the bootloader. It
talks to the AP over mailboxes and shared SRAM, and hosts features such
as the sensor hub, described as child nodes.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../soc/mediatek/mediatek,tinysys-scp.yaml         | 87 ++++++++++++++++++++++
 1 file changed, 87 insertions(+)

diff --git a/Documentation/devicetree/bindings/soc/mediatek/mediatek,tinysys-scp.yaml b/Documentation/devicetree/bindings/soc/mediatek/mediatek,tinysys-scp.yaml
new file mode 100644
index 000000000000..9a88aa42eccf
--- /dev/null
+++ b/Documentation/devicetree/bindings/soc/mediatek/mediatek,tinysys-scp.yaml
@@ -0,0 +1,87 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/soc/mediatek/mediatek,tinysys-scp.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek Tinysys system companion processor
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The Tinysys system companion processor runs RISC-V firmware loaded by
+  the bootloader. Linux requests startup through the secure monitor and
+  exchanges messages through a set of mailbox banks.
+
+properties:
+  compatible:
+    enum:
+      - mediatek,mt6983-scp
+
+  reg:
+    maxItems: 1
+
+  reg-names:
+    const: core0
+
+  mboxes:
+    minItems: 4
+    maxItems: 5
+
+  clocks:
+    maxItems: 1
+
+  mediatek,infracfg:
+    $ref: /schemas/types.yaml#/definitions/phandle
+    description: Infracfg syscon containing the AP-to-SCP awake request registers.
+
+  sensorhub:
+    type: object
+    description: Sensor Hub 2.0 service running on the SCP
+    properties:
+      compatible:
+        enum:
+          - mediatek,mt6983-scp-sensorhub
+
+      memory-region:
+        maxItems: 1
+        description: Shared DRAM region containing the sensor firmware data rings.
+
+    patternProperties:
+      "^(accel|gyro|magn)-mount-matrix$":
+        $ref: /schemas/types.yaml#/definitions/non-unique-string-array
+        minItems: 9
+        maxItems: 9
+        description: Rotation matrix from the firmware coordinate system to the board.
+
+    required:
+      - compatible
+      - memory-region
+
+    additionalProperties: false
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - mboxes
+  - mediatek,infracfg
+
+allOf:
+  - if:
+      properties:
+        compatible:
+          const: mediatek,mt6983-scp
+    then:
+      properties:
+        mboxes:
+          minItems: 5
+      required:
+        - clocks
+    else:
+      properties:
+        mboxes:
+          maxItems: 4
+
+additionalProperties: false

-- 
2.56.1

