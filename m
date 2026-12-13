From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:57 +0530
Subject: [PATCH 1/5] dt-bindings: thermal: mediatek: lvts: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-thermal-v1-1-0629a8ab2e4b@yahoo.com>
References: <20261213-aries-thermal-v1-0-0629a8ab2e4b@yahoo.com>
In-Reply-To: <20261213-aries-thermal-v1-0-0629a8ab2e4b@yahoo.com>
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Balsam CHIHI <bchihi@baylibre.com>, Laxman Dewangan <ldewangan@nvidia.com>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150837; l=2701;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Pzp8QofbeesVZkkiQ4Ip5GGLLt56cuFsBIVnZNv60AQ=;
 b=ZtLaHpDo9bLDO9b+wqXYZ17sbf0plR5VY6EQ7GzW7K6sNt0XZ995aPf+cJ8m6F74vsK+Xvlym
 J2s5OJoOacOAWOl1d4TnL5CE7DT5nW7bdizR1rzq1WxHkqNtci1gws5
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) has two LVTS thermal controllers: one for
the CPU clusters (MCU) and one for the GPU, APU, DRAM and SoC sensors
(AP), like the MT8195.

Add their compatibles and the indices of their sensors.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/thermal/mediatek,lvts-thermal.yaml    |  4 +++
 .../dt-bindings/thermal/mediatek,lvts-thermal.h    | 29 ++++++++++++++++++++++
 2 files changed, 33 insertions(+)

diff --git a/Documentation/devicetree/bindings/thermal/mediatek,lvts-thermal.yaml b/Documentation/devicetree/bindings/thermal/mediatek,lvts-thermal.yaml
index 29f431fcdcd5..5d2b3cbb9bfc 100644
--- a/Documentation/devicetree/bindings/thermal/mediatek,lvts-thermal.yaml
+++ b/Documentation/devicetree/bindings/thermal/mediatek,lvts-thermal.yaml
@@ -18,6 +18,8 @@ description: |
 properties:
   compatible:
     enum:
+      - mediatek,mt6983-lvts-ap
+      - mediatek,mt6983-lvts-mcu
       - mediatek,mt7987-lvts-ap
       - mediatek,mt7988-lvts-ap
       - mediatek,mt8186-lvts
@@ -83,6 +85,8 @@ allOf:
         compatible:
           contains:
             enum:
+              - mediatek,mt6983-lvts-ap
+              - mediatek,mt6983-lvts-mcu
               - mediatek,mt8186-lvts
               - mediatek,mt8195-lvts-ap
               - mediatek,mt8195-lvts-mcu
diff --git a/include/dt-bindings/thermal/mediatek,lvts-thermal.h b/include/dt-bindings/thermal/mediatek,lvts-thermal.h
index 350f98178b26..858c5f75a824 100644
--- a/include/dt-bindings/thermal/mediatek,lvts-thermal.h
+++ b/include/dt-bindings/thermal/mediatek,lvts-thermal.h
@@ -10,6 +10,35 @@
 #define MT7987_CPU		0
 #define MT7987_ETH2P5G		1
 
+#define MT6983_MCU_MEDIUM_CPU0		0
+#define MT6983_MCU_MEDIUM_CPU1		1
+#define MT6983_MCU_MEDIUM_CPU2		2
+#define MT6983_MCU_MEDIUM_CPU3		3
+#define MT6983_MCU_MEDIUM_CPU4		4
+#define MT6983_MCU_BIG_CPU0		5
+#define MT6983_MCU_MEDIUM_CPU5		6
+#define MT6983_MCU_BIG_CPU1		7
+#define MT6983_MCU_LITTLE_CPU0		8
+#define MT6983_MCU_LITTLE_CPU1		9
+#define MT6983_MCU_LITTLE_CPU2		10
+#define MT6983_MCU_LITTLE_CPU3		11
+
+#define MT6983_AP_GPU0			0
+#define MT6983_AP_GPU1			1
+#define MT6983_AP_APU0			2
+#define MT6983_AP_APU1			3
+#define MT6983_AP_APU2			4
+#define MT6983_AP_APU3			5
+#define MT6983_AP_DRAM_CH2		6
+#define MT6983_AP_DRAM_CH0		7
+#define MT6983_AP_SOC_TOP		8
+#define MT6983_AP_DRAM_CH3		9
+#define MT6983_AP_DRAM_CH1		10
+#define MT6983_AP_SOC_MM		11
+#define MT6983_AP_MD0			12
+#define MT6983_AP_MD1			13
+#define MT6983_AP_MD2			14
+
 #define MT7988_CPU_0		0
 #define MT7988_CPU_1		1
 #define MT7988_ETH2P5G_0	2

-- 
2.56.1

