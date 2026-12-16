From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Thu, 17 Dec 2026 01:05:17 +0530
Subject: [PATCH v2 1/4] dt-bindings: clock: mediatek: Add MT6983 clock
 controllers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aries-clk-v2-1-812507bed2a1@yahoo.com>
References: <20261217-aries-clk-v2-0-812507bed2a1@yahoo.com>
In-Reply-To: <20261217-aries-clk-v2-0-812507bed2a1@yahoo.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, Eugen Hristev <ehristev@kernel.org>, 
 Chun-Jie Chen <chun-jie.chen@mediatek.com>
Cc: devicetree@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, phone-devel@vger.kernel.org, 
 Roman Vivchar <rva333@protonmail.com>, 
 =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <u.kleine-koenig@baylibre.com>, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797449716; l=30388;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=HPUmovgIsjOiOfw1GR5L21RsQKJcDlbNh93J/YgRzLI=;
 b=xrZKRG9K+LrkoIeOmyYpqV9d94QxI4jSLgK0zrxPizUkHPbw/aoe50tDRUWMOIKHSGIEHGr8G
 0ms7ik5O+6CDoBw2Y3FK5zrrikUyZxmCNgTKrPGYo2Mfs8WGYREDbBB
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the clock controllers of the MediaTek MT6983 (Dimensity 9000):

 - apmixedsys, topckgen, vlpckgen, infracfg_ao and pericfg_ao provide
   the PLLs, the muxes and the infrastructure and peripheral gates, like
   on MT8186;
 - the three imp_iic_wrap blocks gate the I2C controllers, and the two
   ufscfg blocks hold the UFS host controller gates and resets. The
   gates are not described by the MediaTek kernel, so only the resets
   get indices for now;
 - audsys gates the audio front end;
 - camsys, the two vdecsys and the two vencsys blocks gate the camera,
   video decoder and video encoder subsystems. They are only accessible
   while their power domain is on, so they get their own binding, which
   requires one.

Add one clock index header per block, a reset index header for
infracfg_ao and one for the ufscfg blocks. The display subsystems
(dispsys0 and dispsys1), whose clocks are registered by the mmsys driver
like on the other MediaTek SoCs, get a clock index header too; their
mmsys compatibles come with the display series.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 .../bindings/arm/mediatek/mediatek,audsys.yaml     |   1 +
 .../bindings/clock/mediatek,mt6983-clock.yaml      |  51 ++++++
 .../bindings/clock/mediatek,mt8186-clock.yaml      |   7 +
 .../bindings/clock/mediatek,mt8186-sys-clock.yaml  |   5 +
 .../dt-bindings/clock/mediatek,mt6983-apmixedsys.h |  19 +++
 include/dt-bindings/clock/mediatek,mt6983-audsys.h |  49 ++++++
 include/dt-bindings/clock/mediatek,mt6983-camsys.h |  22 +++
 .../dt-bindings/clock/mediatek,mt6983-dispsys.h    | 109 ++++++++++++
 .../clock/mediatek,mt6983-imp-iic-wrap.h           |  29 ++++
 .../clock/mediatek,mt6983-infracfg-ao.h            |  33 ++++
 .../dt-bindings/clock/mediatek,mt6983-pericfg-ao.h |  61 +++++++
 .../dt-bindings/clock/mediatek,mt6983-topckgen.h   | 186 +++++++++++++++++++++
 .../dt-bindings/clock/mediatek,mt6983-vdecsys.h    |  17 ++
 .../dt-bindings/clock/mediatek,mt6983-vencsys.h    |  17 ++
 .../dt-bindings/clock/mediatek,mt6983-vlpckgen.h   |  26 +++
 .../reset/mediatek,mt6983-infracfg-ao.h            |  12 ++
 include/dt-bindings/reset/mediatek,mt6983-ufscfg.h |  16 ++
 17 files changed, 660 insertions(+)

diff --git a/Documentation/devicetree/bindings/arm/mediatek/mediatek,audsys.yaml b/Documentation/devicetree/bindings/arm/mediatek/mediatek,audsys.yaml
index 5ede7d277488..25f4237ddf94 100644
--- a/Documentation/devicetree/bindings/arm/mediatek/mediatek,audsys.yaml
+++ b/Documentation/devicetree/bindings/arm/mediatek/mediatek,audsys.yaml
@@ -20,6 +20,7 @@ properties:
               - mediatek,mt2701-audsys
               - mediatek,mt6765-audsys
               - mediatek,mt6779-audio
+              - mediatek,mt6983-audsys
               - mediatek,mt7622-audsys
               - mediatek,mt8167-audsys
               - mediatek,mt8173-audsys
diff --git a/Documentation/devicetree/bindings/clock/mediatek,mt6983-clock.yaml b/Documentation/devicetree/bindings/clock/mediatek,mt6983-clock.yaml
new file mode 100644
index 000000000000..81507ccdfecc
--- /dev/null
+++ b/Documentation/devicetree/bindings/clock/mediatek,mt6983-clock.yaml
@@ -0,0 +1,51 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/clock/mediatek,mt6983-clock.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: MediaTek MT6983 multimedia subsystem clock controllers
+
+maintainers:
+  - Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+
+description:
+  The camera, video decoder and video encoder subsystems of the MT6983 each
+  have a clock controller gating their engines, local SMI arbiters and
+  asynchronous bridges. The controllers are only accessible while the power
+  domain of their subsystem is on.
+
+properties:
+  compatible:
+    enum:
+      - mediatek,mt6983-camsys
+      - mediatek,mt6983-vdecsys
+      - mediatek,mt6983-vdecsys-soc
+      - mediatek,mt6983-vencsys
+      - mediatek,mt6983-vencsys-c1
+
+  reg:
+    maxItems: 1
+
+  power-domains:
+    maxItems: 1
+
+  '#clock-cells':
+    const: 1
+
+required:
+  - compatible
+  - reg
+  - power-domains
+  - '#clock-cells'
+
+additionalProperties: false
+
+examples:
+  - |
+    clock-controller@17000000 {
+        compatible = "mediatek,mt6983-vencsys";
+        reg = <0x17000000 0x1000>;
+        power-domains = <&spm 16>;
+        #clock-cells = <1>;
+    };
diff --git a/Documentation/devicetree/bindings/clock/mediatek,mt8186-clock.yaml b/Documentation/devicetree/bindings/clock/mediatek,mt8186-clock.yaml
index f5d97aa9ec16..cf5ecaf1e544 100644
--- a/Documentation/devicetree/bindings/clock/mediatek,mt8186-clock.yaml
+++ b/Documentation/devicetree/bindings/clock/mediatek,mt8186-clock.yaml
@@ -23,6 +23,11 @@ properties:
   compatible:
     items:
       - enum:
+          - mediatek,mt6983-imp-iic-wrap-c
+          - mediatek,mt6983-imp-iic-wrap-s
+          - mediatek,mt6983-imp-iic-wrap-w
+          - mediatek,mt6983-ufscfg-ao
+          - mediatek,mt6983-ufscfg-pdn
           - mediatek,mt8186-camsys
           - mediatek,mt8186-camsys_rawa
           - mediatek,mt8186-camsys_rawb
@@ -137,6 +142,8 @@ allOf:
         compatible:
           contains:
             enum:
+              - mediatek,mt6983-ufscfg-ao
+              - mediatek,mt6983-ufscfg-pdn
               - mediatek,mt8188-camsys-rawa
               - mediatek,mt8188-camsys-rawb
               - mediatek,mt8188-camsys-yuva
diff --git a/Documentation/devicetree/bindings/clock/mediatek,mt8186-sys-clock.yaml b/Documentation/devicetree/bindings/clock/mediatek,mt8186-sys-clock.yaml
index 2575f84ef917..f9679b1b81a5 100644
--- a/Documentation/devicetree/bindings/clock/mediatek,mt8186-sys-clock.yaml
+++ b/Documentation/devicetree/bindings/clock/mediatek,mt8186-sys-clock.yaml
@@ -27,6 +27,11 @@ properties:
   compatible:
     items:
       - enum:
+          - mediatek,mt6983-apmixedsys
+          - mediatek,mt6983-infracfg-ao
+          - mediatek,mt6983-pericfg-ao
+          - mediatek,mt6983-topckgen
+          - mediatek,mt6983-vlpckgen
           - mediatek,mt8186-apmixedsys
           - mediatek,mt8186-infracfg_ao
           - mediatek,mt8186-mcusys
diff --git a/include/dt-bindings/clock/mediatek,mt6983-apmixedsys.h b/include/dt-bindings/clock/mediatek,mt6983-apmixedsys.h
new file mode 100644
index 000000000000..41a9e5e3d8aa
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-apmixedsys.h
@@ -0,0 +1,19 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_APMIXEDSYS_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_APMIXEDSYS_H
+
+#define CLK_APMIXED_MAINPLL				0
+#define CLK_APMIXED_UNIVPLL				1
+#define CLK_APMIXED_MSDCPLL				2
+#define CLK_APMIXED_MMPLL				3
+#define CLK_APMIXED_ADSPPLL				4
+#define CLK_APMIXED_TVDPLL				5
+#define CLK_APMIXED_APLL1				6
+#define CLK_APMIXED_APLL2				7
+#define CLK_APMIXED_IMGPLL				8
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_APMIXEDSYS_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-audsys.h b/include/dt-bindings/clock/mediatek,mt6983-audsys.h
new file mode 100644
index 000000000000..21bfb0eb20d6
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-audsys.h
@@ -0,0 +1,49 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_AUDSYS_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_AUDSYS_H
+
+#define CLK_AUD_AFE					0
+#define CLK_AUD_22M					1
+#define CLK_AUD_24M					2
+#define CLK_AUD_APLL2_TUNER				3
+#define CLK_AUD_APLL_TUNER				4
+#define CLK_AUD_TDM					5
+#define CLK_AUD_ADC					6
+#define CLK_AUD_DAC					7
+#define CLK_AUD_DAC_PREDIS				8
+#define CLK_AUD_TML					9
+#define CLK_AUD_NLE					10
+#define CLK_AUD_GENERAL3_ASRC				11
+#define CLK_AUD_CONNSYS_I2S_ASRC			12
+#define CLK_AUD_GENERAL1_ASRC				13
+#define CLK_AUD_GENERAL2_ASRC				14
+#define CLK_AUD_DAC_HIRES				15
+#define CLK_AUD_ADC_HIRES				16
+#define CLK_AUD_ADC_HIRES_TML				17
+#define CLK_AUD_ADDA6_ADC				18
+#define CLK_AUD_ADDA6_ADC_HIRES				19
+#define CLK_AUD_ADDA7_ADC				20
+#define CLK_AUD_ADDA7_ADC_HIRES				21
+#define CLK_AUD_3RD_DAC					22
+#define CLK_AUD_3RD_DAC_PREDIS				23
+#define CLK_AUD_3RD_DAC_TML				24
+#define CLK_AUD_3RD_DAC_HIRES				25
+#define CLK_AUD_I2S5_B					26
+#define CLK_AUD_I2S6_B					27
+#define CLK_AUD_I2S7_B					28
+#define CLK_AUD_I2S8_B					29
+#define CLK_AUD_I2S9_B					30
+#define CLK_AUD_ETDM_IN0_B				31
+#define CLK_AUD_ETDM_OUT0_B				32
+#define CLK_AUD_I2S1_B					33
+#define CLK_AUD_I2S2_B					34
+#define CLK_AUD_I2S3_B					35
+#define CLK_AUD_I2S4_B					36
+#define CLK_AUD_ETDM_IN1_B				37
+#define CLK_AUD_ETDM_OUT1_B				38
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_AUDSYS_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-camsys.h b/include/dt-bindings/clock/mediatek,mt6983-camsys.h
new file mode 100644
index 000000000000..8c15cb005c82
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-camsys.h
@@ -0,0 +1,22 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_CAMSYS_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_CAMSYS_H
+
+#define CLK_CAM_LARB13					0
+#define CLK_CAM_MAIN					1
+#define CLK_CAM_TG					2
+#define CLK_CAM_SENINF					3
+#define CLK_CAM_CAMSVA					4
+#define CLK_CAM_CAMSV_TOP				5
+#define CLK_CAM_CAMSV_CQ_A				6
+#define CLK_CAM_CAMSV_CQ_C				7
+#define CLK_CAM_ADL					8
+#define CLK_CAM_CAM2MM0_GALS				9
+#define CLK_CAM_CAM2MM1_GALS				10
+#define CLK_CAM_CAM2SYS_GALS				11
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_CAMSYS_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-dispsys.h b/include/dt-bindings/clock/mediatek,mt6983-dispsys.h
new file mode 100644
index 000000000000..fcee24926b7a
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-dispsys.h
@@ -0,0 +1,109 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_DISPSYS_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_DISPSYS_H
+
+/* DISPSYS0_CONFIG (0x14000000) */
+#define CLK_DISP0_DISP_MUTEX				0
+#define CLK_DISP0_DISP_OVL0				1
+#define CLK_DISP0_DISP_MERGE0				2
+#define CLK_DISP0_DISP_FAKE_ENG0			3
+#define CLK_DISP0_INLINEROT				4
+#define CLK_DISP0_DISP_WDMA0				5
+#define CLK_DISP0_DISP_FAKE_ENG1			6
+#define CLK_DISP0_DISP_DPI0				7
+#define CLK_DISP0_DISP_OVL0_2L_NWCG			8
+#define CLK_DISP0_DISP_RDMA0				9
+#define CLK_DISP0_DISP_RDMA1				10
+#define CLK_DISP0_DISP_DLI_ASYNC0			11
+#define CLK_DISP0_DISP_DLI_ASYNC1			12
+#define CLK_DISP0_DISP_DLI_ASYNC2			13
+#define CLK_DISP0_DISP_DLO_ASYNC0			14
+#define CLK_DISP0_DISP_DLO_ASYNC1			15
+#define CLK_DISP0_DISP_DLO_ASYNC2			16
+#define CLK_DISP0_DISP_RSZ0				17
+#define CLK_DISP0_DISP_COLOR0				18
+#define CLK_DISP0_DISP_CCORR0				19
+#define CLK_DISP0_DISP_CCORR1				20
+#define CLK_DISP0_DISP_AAL0				21
+#define CLK_DISP0_DISP_GAMMA0				22
+#define CLK_DISP0_DISP_POSTMASK0			23
+#define CLK_DISP0_DISP_DITHER0				24
+#define CLK_DISP0_DISP_CM0				25
+#define CLK_DISP0_DISP_SPR0				26
+#define CLK_DISP0_DISP_DSC_WRAP0			27
+#define CLK_DISP0_DISP_DSI0				28
+#define CLK_DISP0_DISP_UFBC_WDMA0			29
+#define CLK_DISP0_DISP_WDMA1				30
+#define CLK_DISP0_DISP_DP_INTF0				31
+#define CLK_DISP0_APB_BUS				32
+#define CLK_DISP0_DISP_TDSHP0				33
+#define CLK_DISP0_DISP_C3D0				34
+#define CLK_DISP0_DISP_Y2R0				35
+#define CLK_DISP0_DISP_MDP_AAL0				36
+#define CLK_DISP0_DISP_CHIST0				37
+#define CLK_DISP0_DISP_CHIST1				38
+#define CLK_DISP0_DISP_OVL0_2L				39
+#define CLK_DISP0_DISP_DLI_ASYNC3			40
+#define CLK_DISP0_DISP_DLO_ASYNC3			41
+#define CLK_DISP0_DISP_OVL1_2L				42
+#define CLK_DISP0_DISP_OVL1_2L_NWCG			43
+#define CLK_DISP0_SMI_SUB_COMM				44
+#define CLK_DISP0_DSI_CLK				45
+#define CLK_DISP0_DP_CLK				46
+#define CLK_DISP0_26M_CLK				47
+
+/* DISPSYS1_CONFIG (0x14400000) */
+#define CLK_DISP1_DISP_MUTEX				0
+#define CLK_DISP1_DISP_OVL0				1
+#define CLK_DISP1_DISP_MERGE0				2
+#define CLK_DISP1_DISP_FAKE_ENG0			3
+#define CLK_DISP1_INLINEROT				4
+#define CLK_DISP1_DISP_WDMA0				5
+#define CLK_DISP1_DISP_FAKE_ENG1			6
+#define CLK_DISP1_DISP_DPI0				7
+#define CLK_DISP1_DISP_OVL0_2L_NWCG			8
+#define CLK_DISP1_DISP_RDMA0				9
+#define CLK_DISP1_DISP_RDMA1				10
+#define CLK_DISP1_DISP_DLI_ASYNC0			11
+#define CLK_DISP1_DISP_DLI_ASYNC1			12
+#define CLK_DISP1_DISP_DLI_ASYNC2			13
+#define CLK_DISP1_DISP_DLO_ASYNC0			14
+#define CLK_DISP1_DISP_DLO_ASYNC1			15
+#define CLK_DISP1_DISP_DLO_ASYNC2			16
+#define CLK_DISP1_DISP_RSZ0				17
+#define CLK_DISP1_DISP_COLOR0				18
+#define CLK_DISP1_DISP_CCORR0				19
+#define CLK_DISP1_DISP_CCORR1				20
+#define CLK_DISP1_DISP_AAL0				21
+#define CLK_DISP1_DISP_GAMMA0				22
+#define CLK_DISP1_DISP_POSTMASK0			23
+#define CLK_DISP1_DISP_DITHER0				24
+#define CLK_DISP1_DISP_CM0				25
+#define CLK_DISP1_DISP_SPR0				26
+#define CLK_DISP1_DISP_DSC_WRAP0			27
+#define CLK_DISP1_DISP_DSI0				28
+#define CLK_DISP1_DISP_UFBC_WDMA0			29
+#define CLK_DISP1_DISP_WDMA1				30
+#define CLK_DISP1_DISP_DP_INTF0				31
+#define CLK_DISP1_APB_BUS				32
+#define CLK_DISP1_DISP_TDSHP0				33
+#define CLK_DISP1_DISP_C3D0				34
+#define CLK_DISP1_DISP_Y2R0				35
+#define CLK_DISP1_DISP_MDP_AAL0				36
+#define CLK_DISP1_DISP_CHIST0				37
+#define CLK_DISP1_DISP_CHIST1				38
+#define CLK_DISP1_DISP_OVL0_2L				39
+#define CLK_DISP1_DISP_DLI_ASYNC3			40
+#define CLK_DISP1_DISP_DLO_ASYNC3			41
+#define CLK_DISP1_DISP_OVL1_2L				42
+#define CLK_DISP1_DISP_OVL1_2L_NWCG			43
+#define CLK_DISP1_SMI_SUB_COMM				44
+#define CLK_DISP1_DSI_CLK				45
+#define CLK_DISP1_DP_CLK				46
+#define CLK_DISP1_26M_CLK				47
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_DISPSYS_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-imp-iic-wrap.h b/include/dt-bindings/clock/mediatek,mt6983-imp-iic-wrap.h
new file mode 100644
index 000000000000..61be72f9bb7b
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-imp-iic-wrap.h
@@ -0,0 +1,29 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_IMP_IIC_WRAP_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_IMP_IIC_WRAP_H
+
+/* IMP_IIC_WRAP_C (0x11284000) */
+#define CLK_IMPC_I2C10					0
+#define CLK_IMPC_I2C11					1
+#define CLK_IMPC_I2C12					2
+#define CLK_IMPC_I2C13					3
+
+/* IMP_IIC_WRAP_S (0x11d07000) */
+#define CLK_IMPS_I2C1					0
+#define CLK_IMPS_I2C2					1
+#define CLK_IMPS_I2C3					2
+#define CLK_IMPS_I2C4					3
+#define CLK_IMPS_I2C7					4
+#define CLK_IMPS_I2C8					5
+#define CLK_IMPS_I2C9					6
+
+/* IMP_IIC_WRAP_W (0x11e03000) */
+#define CLK_IMPW_I2C0					0
+#define CLK_IMPW_I2C5					1
+#define CLK_IMPW_I2C6					2
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_IMP_IIC_WRAP_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-infracfg-ao.h b/include/dt-bindings/clock/mediatek,mt6983-infracfg-ao.h
new file mode 100644
index 000000000000..2de969e3243a
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-infracfg-ao.h
@@ -0,0 +1,33 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_INFRACFG_AO_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_INFRACFG_AO_H
+
+#define CLK_IFRAO_THERM					0
+#define CLK_IFRAO_DMA					1
+#define CLK_IFRAO_TRNG					2
+#define CLK_IFRAO_CPUM					3
+#define CLK_IFRAO_CCIF1_AP				4
+#define CLK_IFRAO_CCIF1_MD				5
+#define CLK_IFRAO_CCIF_AP				6
+#define CLK_IFRAO_DEBUGSYS				7
+#define CLK_IFRAO_CCIF_MD				8
+#define CLK_IFRAO_DBG_TRACE				9
+#define CLK_IFRAO_CLDMABCLK				10
+#define CLK_IFRAO_CQ_DMA				11
+#define CLK_IFRAO_CCIF5_AP				12
+#define CLK_IFRAO_CCIF5_MD				13
+#define CLK_IFRAO_CCIF2_AP				14
+#define CLK_IFRAO_CCIF2_MD				15
+#define CLK_IFRAO_CCIF3_AP				16
+#define CLK_IFRAO_CCIF3_MD				17
+#define CLK_IFRAO_FBIST2FPC				18
+#define CLK_IFRAO_DPMAIF_MAIN				19
+#define CLK_IFRAO_CCIF4_AP				20
+#define CLK_IFRAO_CCIF4_MD				21
+#define CLK_IFRAO_DPMAIF_26M				22
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_INFRACFG_AO_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-pericfg-ao.h b/include/dt-bindings/clock/mediatek,mt6983-pericfg-ao.h
new file mode 100644
index 000000000000..ada6a0c71e00
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-pericfg-ao.h
@@ -0,0 +1,61 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_PERICFG_AO_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_PERICFG_AO_H
+
+#define CLK_PERAO_UART0					0
+#define CLK_PERAO_UART1					1
+#define CLK_PERAO_UART2					2
+#define CLK_PERAO_UART3					3
+#define CLK_PERAO_PWM_HCLK				4
+#define CLK_PERAO_PWM_BCLK				5
+#define CLK_PERAO_PWM_FBCLK1				6
+#define CLK_PERAO_PWM_FBCLK2				7
+#define CLK_PERAO_PWM_FBCLK3				8
+#define CLK_PERAO_PWM_FBCLK4				9
+#define CLK_PERAO_BTIF_BCLK				10
+#define CLK_PERAO_DISP_PWM0				11
+#define CLK_PERAO_DISP_PWM1				12
+#define CLK_PERAO_SPI0_BCLK				13
+#define CLK_PERAO_SPI1_BCLK				14
+#define CLK_PERAO_SPI2_BCLK				15
+#define CLK_PERAO_SPI3_BCLK				16
+#define CLK_PERAO_SPI4_BCLK				17
+#define CLK_PERAO_SPI5_BCLK				18
+#define CLK_PERAO_SPI6_BCLK				19
+#define CLK_PERAO_SPI7_BCLK				20
+#define CLK_PERAO_SPI0_HCLK				21
+#define CLK_PERAO_SPI1_HCLK				22
+#define CLK_PERAO_SPI2_HCLK				23
+#define CLK_PERAO_SPI3_HCLK				24
+#define CLK_PERAO_SPI4_HCLK				25
+#define CLK_PERAO_SPI5_HCLK				26
+#define CLK_PERAO_SPI6_HCLK				27
+#define CLK_PERAO_SPI7_HCLK				28
+#define CLK_PERAO_FSFLASH				29
+#define CLK_PERAO_FSFLASH_FCLK				30
+#define CLK_PERAO_FSFLASH_HCLK				31
+#define CLK_PERAO_APDMA					32
+#define CLK_PERAO_SSUSB_REF				33
+#define CLK_PERAO_SSUSB_FRMCNT				34
+#define CLK_PERAO_SSUSB_PHY				35
+#define CLK_PERAO_SSUSB_SYS				36
+#define CLK_PERAO_SSUSB_XHCI				37
+#define CLK_PERAO_SSUSB_DMA_BUS				38
+#define CLK_PERAO_SSUSB_MCU_BUS				39
+#define CLK_PERAO_SSUSB1_REF				40
+#define CLK_PERAO_SSUSB1_FRMCNT				41
+#define CLK_PERAO_SSUSB1_PHY				42
+#define CLK_PERAO_SSUSB1_SYS				43
+#define CLK_PERAO_SSUSB1_XHCI				44
+#define CLK_PERAO_SSUSB1_DMA_BUS			45
+#define CLK_PERAO_SSUSB1_MCU_BUS			46
+#define CLK_PERAO_MSDC1_S				47
+#define CLK_PERAO_MSDC1_H				48
+#define CLK_PERAO_MSDC2_S				49
+#define CLK_PERAO_MSDC2_H				50
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_PERICFG_AO_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-topckgen.h b/include/dt-bindings/clock/mediatek,mt6983-topckgen.h
new file mode 100644
index 000000000000..8512b740e661
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-topckgen.h
@@ -0,0 +1,186 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_TOPCKGEN_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_TOPCKGEN_H
+
+#define CLK_TOP_APLL1_D2				0
+#define CLK_TOP_APLL1_D4				1
+#define CLK_TOP_APLL1_D8				2
+#define CLK_TOP_APLL2_D2				3
+#define CLK_TOP_APLL2_D4				4
+#define CLK_TOP_APLL2_D8				5
+#define CLK_TOP_IMGPLL_D2				6
+#define CLK_TOP_IMGPLL_D5				7
+#define CLK_TOP_MAINPLL_D3				8
+#define CLK_TOP_MAINPLL_D4				9
+#define CLK_TOP_MAINPLL_D4_D16				10
+#define CLK_TOP_MAINPLL_D4_D2				11
+#define CLK_TOP_MAINPLL_D4_D4				12
+#define CLK_TOP_MAINPLL_D4_D8				13
+#define CLK_TOP_MAINPLL_D5				14
+#define CLK_TOP_MAINPLL_D5_D2				15
+#define CLK_TOP_MAINPLL_D5_D4				16
+#define CLK_TOP_MAINPLL_D5_D8				17
+#define CLK_TOP_MAINPLL_D6				18
+#define CLK_TOP_MAINPLL_D6_D2				19
+#define CLK_TOP_MAINPLL_D6_D4				20
+#define CLK_TOP_MAINPLL_D6_D8				21
+#define CLK_TOP_MAINPLL_D7				22
+#define CLK_TOP_MAINPLL_D7_D2				23
+#define CLK_TOP_MAINPLL_D7_D4				24
+#define CLK_TOP_MAINPLL_D7_D8				25
+#define CLK_TOP_MAINPLL_D9				26
+#define CLK_TOP_MMPLL_D4				27
+#define CLK_TOP_MMPLL_D4_D2				28
+#define CLK_TOP_MMPLL_D5				29
+#define CLK_TOP_MMPLL_D5_D2				30
+#define CLK_TOP_MMPLL_D6				31
+#define CLK_TOP_MMPLL_D6_D2				32
+#define CLK_TOP_MMPLL_D7				33
+#define CLK_TOP_MMPLL_D9				34
+#define CLK_TOP_MSDCPLL_D2				35
+#define CLK_TOP_TVDPLL_D16				36
+#define CLK_TOP_TVDPLL_D2				37
+#define CLK_TOP_TVDPLL_D4				38
+#define CLK_TOP_TVDPLL_D8				39
+#define CLK_TOP_UNIVPLL_192M_D10			40
+#define CLK_TOP_UNIVPLL_192M_D16			41
+#define CLK_TOP_UNIVPLL_192M_D2				42
+#define CLK_TOP_UNIVPLL_192M_D32			43
+#define CLK_TOP_UNIVPLL_192M_D8				44
+#define CLK_TOP_UNIVPLL_D3				45
+#define CLK_TOP_UNIVPLL_D4				46
+#define CLK_TOP_UNIVPLL_D4_D2				47
+#define CLK_TOP_UNIVPLL_D4_D4				48
+#define CLK_TOP_UNIVPLL_D4_D8				49
+#define CLK_TOP_UNIVPLL_D5				50
+#define CLK_TOP_UNIVPLL_D5_D2				51
+#define CLK_TOP_UNIVPLL_D5_D4				52
+#define CLK_TOP_UNIVPLL_D6				53
+#define CLK_TOP_UNIVPLL_D6_D16				54
+#define CLK_TOP_UNIVPLL_D6_D2				55
+#define CLK_TOP_UNIVPLL_D6_D4				56
+#define CLK_TOP_UNIVPLL_D6_D8				57
+#define CLK_TOP_UNIVPLL_D7				58
+#define CLK_TOP_OSC_D10					59
+#define CLK_TOP_OSC_D16					60
+#define CLK_TOP_OSC_D2					61
+#define CLK_TOP_OSC_D4					62
+#define CLK_TOP_OSC_D7					63
+#define CLK_TOP_OSC_D8					64
+#define CLK_TOP_PERI_HD_FAXI				65
+#define CLK_TOP_UFS_HD_HAXI				66
+#define CLK_TOP_BUS_AXIMEM				67
+#define CLK_TOP_AXI					68
+#define CLK_TOP_DISP0					69
+#define CLK_TOP_DISP1					70
+#define CLK_TOP_MDP0					71
+#define CLK_TOP_MDP1					72
+#define CLK_TOP_MMINFRA					73
+#define CLK_TOP_MMUP					74
+#define CLK_TOP_DSP					75
+#define CLK_TOP_DSP1					76
+#define CLK_TOP_DSP2					77
+#define CLK_TOP_DSP3					78
+#define CLK_TOP_DSP4					79
+#define CLK_TOP_DSP5					80
+#define CLK_TOP_DSP6					81
+#define CLK_TOP_DSP7					82
+#define CLK_TOP_IPU_IF					83
+#define CLK_TOP_MFG_REF					84
+#define CLK_TOP_MFGSC_REF				85
+#define CLK_TOP_CAMTG					86
+#define CLK_TOP_CAMTG2					87
+#define CLK_TOP_CAMTG3					88
+#define CLK_TOP_CAMTG4					89
+#define CLK_TOP_CAMTG5					90
+#define CLK_TOP_CAMTG6					91
+#define CLK_TOP_CAMTG7					92
+#define CLK_TOP_CAMTG8					93
+#define CLK_TOP_UART					94
+#define CLK_TOP_SPI					95
+#define CLK_TOP_MSDC50_0_HCLK				96
+#define CLK_TOP_MSDC_MACRO				97
+#define CLK_TOP_MSDC30_1				98
+#define CLK_TOP_MSDC30_2				99
+#define CLK_TOP_AUDIO					100
+#define CLK_TOP_AUD_INTBUS				101
+#define CLK_TOP_PWRAP_ULPOSC				102
+#define CLK_TOP_ATB					103
+#define CLK_TOP_DP					104
+#define CLK_TOP_DISP_PWM				105
+#define CLK_TOP_USB_TOP					106
+#define CLK_TOP_SSUSB_XHCI				107
+#define CLK_TOP_USB_TOP_1P				108
+#define CLK_TOP_SSUSB_XHCI_1P				109
+#define CLK_TOP_I2C					110
+#define CLK_TOP_SENINF					111
+#define CLK_TOP_SENINF1					112
+#define CLK_TOP_SENINF2					113
+#define CLK_TOP_SENINF3					114
+#define CLK_TOP_SENINF4					115
+#define CLK_TOP_SENINF5					116
+#define CLK_TOP_DXCC					117
+#define CLK_TOP_AUD_ENGEN1				118
+#define CLK_TOP_AUD_ENGEN2				119
+#define CLK_TOP_AES_UFSFDE				120
+#define CLK_TOP_UFS					121
+#define CLK_TOP_UFS_MBIST				122
+#define CLK_TOP_PEXTP_MBIST				123
+#define CLK_TOP_AUD_1					124
+#define CLK_TOP_VENC					125
+#define CLK_TOP_AUD_2					126
+#define CLK_TOP_ADSP					127
+#define CLK_TOP_DPMAIF_MAIN				128
+#define CLK_TOP_VDEC					129
+#define CLK_TOP_PWM					130
+#define CLK_TOP_AUDIO_H					131
+#define CLK_TOP_MCUPM					132
+#define CLK_TOP_SPMI_P_MST				133
+#define CLK_TOP_SPMI_M_MST				134
+#define CLK_TOP_TL					135
+#define CLK_TOP_MEM_SUB					136
+#define CLK_TOP_PERI_HF_FMEM				137
+#define CLK_TOP_UFS_HF_FMEM				138
+#define CLK_TOP_AES_MSDCFDE				139
+#define CLK_TOP_DSI_OCC					140
+#define CLK_TOP_DPTX					141
+#define CLK_TOP_CCU_AHB					142
+#define CLK_TOP_AP2CONN_HOST				143
+#define CLK_TOP_IMG1					144
+#define CLK_TOP_IPE					145
+#define CLK_TOP_CAM					146
+#define CLK_TOP_CCUSYS					147
+#define CLK_TOP_CAMTM					148
+#define CLK_TOP_SFLASH					149
+#define CLK_TOP_MCU_ACP					150
+#define CLK_TOP_TL_P1					151
+#define CLK_TOP_MFG_SEL_0				152
+#define CLK_TOP_MFG_SEL_1				153
+#define CLK_TOP_APLL_I2S0_MCK				154
+#define CLK_TOP_APLL_I2S1_MCK				155
+#define CLK_TOP_APLL_I2S2_MCK				156
+#define CLK_TOP_APLL_I2S3_MCK				157
+#define CLK_TOP_APLL_I2S4_MCK				158
+#define CLK_TOP_APLL_I2S5_MCK				159
+#define CLK_TOP_APLL_I2S6_MCK				160
+#define CLK_TOP_APLL_I2S7_MCK				161
+#define CLK_TOP_APLL_I2S8_MCK				162
+#define CLK_TOP_APLL_I2S9_MCK				163
+#define CLK_TOP_APLL12_DIV0				164
+#define CLK_TOP_APLL12_DIV1				165
+#define CLK_TOP_APLL12_DIV2				166
+#define CLK_TOP_APLL12_DIV3				167
+#define CLK_TOP_APLL12_DIV4				168
+#define CLK_TOP_APLL12_DIV5				169
+#define CLK_TOP_APLL12_DIV6				170
+#define CLK_TOP_APLL12_DIV7				171
+#define CLK_TOP_APLL12_DIV8				172
+#define CLK_TOP_APLL12_DIV9				173
+#define CLK_TOP_APLL12_DIVB				174
+#define CLK_TOP_ULPOSC					175
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_TOPCKGEN_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-vdecsys.h b/include/dt-bindings/clock/mediatek,mt6983-vdecsys.h
new file mode 100644
index 000000000000..3b987513425f
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-vdecsys.h
@@ -0,0 +1,17 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VDECSYS_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VDECSYS_H
+
+#define CLK_VDEC_MAIN					0
+#define CLK_VDEC_ACTIVE					1
+#define CLK_VDEC_ENGINE					2
+#define CLK_VDEC_LAT					3
+#define CLK_VDEC_LAT_ACTIVE				4
+#define CLK_VDEC_LAT_ENGINE				5
+#define CLK_VDEC_LARB					6
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VDECSYS_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-vencsys.h b/include/dt-bindings/clock/mediatek,mt6983-vencsys.h
new file mode 100644
index 000000000000..13ba5a2036fe
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-vencsys.h
@@ -0,0 +1,17 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VENCSYS_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VENCSYS_H
+
+#define CLK_VENC_LARB					0
+#define CLK_VENC_VENC					1
+#define CLK_VENC_JPGENC					2
+#define CLK_VENC_JPGDEC					3
+#define CLK_VENC_JPGDEC_C1				4
+#define CLK_VENC_GALS					5
+#define CLK_VENC_GALS_SRAM				6
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VENCSYS_H */
diff --git a/include/dt-bindings/clock/mediatek,mt6983-vlpckgen.h b/include/dt-bindings/clock/mediatek,mt6983-vlpckgen.h
new file mode 100644
index 000000000000..dda39b61843e
--- /dev/null
+++ b/include/dt-bindings/clock/mediatek,mt6983-vlpckgen.h
@@ -0,0 +1,26 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VLPCKGEN_H
+#define _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VLPCKGEN_H
+
+#define CLK_VLP_APXGPT66M_BCLK				0
+#define CLK_VLP_DXCC_VLP				1
+#define CLK_VLP_SCP					2
+#define CLK_VLP_PWRAP_ULPOSC				3
+#define CLK_VLP_SPMI_P_MST				4
+#define CLK_VLP_SPMI_M_MST				5
+#define CLK_VLP_DVFSRC					6
+#define CLK_VLP_PWM_VLP					7
+#define CLK_VLP_AXI_VLP					8
+#define CLK_VLP_DBGAO_26M				9
+#define CLK_VLP_SYSTIMER_26M				10
+#define CLK_VLP_SSPM					11
+#define CLK_VLP_SSPM_F26M				12
+#define CLK_VLP_APEINT_66M				13
+#define CLK_VLP_SRCK					14
+#define CLK_VLP_SRAMRC					15
+
+#endif /* _DT_BINDINGS_CLOCK_MEDIATEK_MT6983_VLPCKGEN_H */
diff --git a/include/dt-bindings/reset/mediatek,mt6983-infracfg-ao.h b/include/dt-bindings/reset/mediatek,mt6983-infracfg-ao.h
new file mode 100644
index 000000000000..aae3dafa47d8
--- /dev/null
+++ b/include/dt-bindings/reset/mediatek,mt6983-infracfg-ao.h
@@ -0,0 +1,12 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_RESET_MEDIATEK_MT6983_INFRACFG_AO_H
+#define _DT_BINDINGS_RESET_MEDIATEK_MT6983_INFRACFG_AO_H
+
+#define MT6983_INFRA_RST0_THERM_CTRL_SWRST	0
+#define MT6983_INFRA_RST4_THERM_CTRL_MCU_SWRST	1
+
+#endif /* _DT_BINDINGS_RESET_MEDIATEK_MT6983_INFRACFG_AO_H */
diff --git a/include/dt-bindings/reset/mediatek,mt6983-ufscfg.h b/include/dt-bindings/reset/mediatek,mt6983-ufscfg.h
new file mode 100644
index 000000000000..3e9f1337e21d
--- /dev/null
+++ b/include/dt-bindings/reset/mediatek,mt6983-ufscfg.h
@@ -0,0 +1,16 @@
+/* SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause) */
+/*
+ * Copyright (c) 2026 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
+ */
+
+#ifndef _DT_BINDINGS_RESET_MEDIATEK_MT6983_UFSCFG_H
+#define _DT_BINDINGS_RESET_MEDIATEK_MT6983_UFSCFG_H
+
+/* UFSCFG_AO */
+#define MT6983_UFSAO_RST_UNIPRO		0
+
+/* UFSCFG_PDN */
+#define MT6983_UFSPDN_RST_CRYPTO	0
+#define MT6983_UFSPDN_RST_UFSHCI	1
+
+#endif /* _DT_BINDINGS_RESET_MEDIATEK_MT6983_UFSCFG_H */

-- 
2.56.1

