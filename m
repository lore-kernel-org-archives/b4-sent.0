From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:56 +0530
Subject: [PATCH 4/6] dt-bindings: soc: mediatek: Add the MT6983 MCUPM
 timesync
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-scp-v1-4-c971ecd4f07f@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150893; l=1699;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=W1j/gLnUWsfGqteHmxHoJY5GJ6LDypHMp71X/CDLBAM=;
 b=6HLaoSotwyUNdYXhY0WQaH2g90UQlKleX3B0409C+uoTt1v1CGoxy13Z6lcqYkNenFaXZzEct
 s2D1k7yGZmWAmdpVSvHp07R/HFDlfZRTfr95Q1IiDgHOWfCPZveCQg3
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CPU power management microcontroller (MCUPM) of the MT6983
(Dimensity 9000) needs the kernel timer reference, in a shared SRAM
area, before CPU idle is used.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../mediatek/mediatek,mt6983-mcupm-timesync.yaml   | 36 ++++++++++++++++++++++
 1 file changed, 36 insertions(+)

diff --git a/Documentation/devicetree/bindings/soc/mediatek/mediatek,mt6983-mcupm-timesync.yaml b/Documentation/devicetree/bindings/soc/mediatek/mediatek,mt6983-mcupm-timesync.yaml
new file mode 100644
index 000000000000..ea89fba181b8
--- /dev/null
+++ b/Documentation/devicetree/bindings/soc/mediatek/mediatek,mt6983-mcupm-timesync.yaml
@@ -0,0 +1,36 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/soc/mediatek/mediatek,mt6983-mcupm-timesync.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6983 CPU power management microcontroller timer mailbox
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The MT6983 CPU power management microcontroller uses a dedicated mailbox
+  window to correlate the ARM architectural counter with the host kernel's
+  timer reference. The firmware waits for the first reference during CPU idle
+  initialization.
+
+properties:
+  compatible:
+    const: mediatek,mt6983-mcupm-timesync
+
+  reg:
+    maxItems: 1
+
+required:
+  - compatible
+  - reg
+
+additionalProperties: false
+
+examples:
+  - |
+    mcupm@c0afdb0 {
+        compatible = "mediatek,mt6983-mcupm-timesync";
+        reg = <0x0c0afdb0 0x10>;
+    };

-- 
2.56.1

