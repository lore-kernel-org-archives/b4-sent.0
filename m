From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 07 Dec 2026 19:58:47 +0100
Subject: [PATCH 1/3] dt-bindings: media: qcom,sm8150-iris: document SM8150
 and SC8180X Iris VPU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-qcom-iris-sc8180x-v1-1-cea59ec42c95@gmail.com>
References: <20261207-qcom-iris-sc8180x-v1-0-cea59ec42c95@gmail.com>
In-Reply-To: <20261207-qcom-iris-sc8180x-v1-0-cea59ec42c95@gmail.com>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Dmitry Baryshkov <lumag@kernel.org>, linux-media@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796669928; l=6131;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=TEh1JAY8DeQl4V1UvaLYu/8MS2rPg47b4yiv9PIvRVs=;
 b=O8apsYx4t8zt0ua/6B6nOw/4/oK+zqdJGcw5YJ3o7QeRjJXYBWjfBLxsZaa178NVkjgS+vaOc
 qnQG/b10n/zAavLxSQVK+mi20sqhFEkNssmvfmNhPtgQdvehWOeFyS8
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document the Qualcomm Iris 1 (VPU 1.0) video encode and decode
accelerator found on the SM8150 and SC8180X SoCs.

Compared to VPU 2.0 (SM8250), Iris 1 uses an ARM9 controller subsystem
with dedicated controller AXI (GCC_VIDEO_AXIC_CLK) and Iris AHB
(VIDEO_CC_IRIS_AHB_CLK) clocks alongside the MVS0 video codec slice
(GCC_VIDEO_AXI0_CLK and VIDEO_CC_MVS0_CORE_CLK), and is not hardware
cache-coherent.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 .../bindings/media/qcom,sm8150-iris.yaml           | 179 +++++++++++++++++++++
 1 file changed, 179 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/qcom,sm8150-iris.yaml b/Documentation/devicetree/bindings/media/qcom,sm8150-iris.yaml
new file mode 100644
index 000000000000..74461407971a
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/qcom,sm8150-iris.yaml
@@ -0,0 +1,179 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/qcom,sm8150-iris.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Qualcomm SM8150 and SC8180X Iris video encoder and decoder
+
+maintainers:
+  - Vikash Garodia <vikash.garodia@oss.qualcomm.com>
+  - Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>
+
+description:
+  The Iris 1 (VPU 1.0) video processing unit on Qualcomm SM8150 and SC8180X
+  SoCs is a video encode and decode accelerator.
+
+properties:
+  compatible:
+    oneOf:
+      - items:
+          - enum:
+              - qcom,sc8180x-iris
+          - const: qcom,sm8150-iris
+      - const: qcom,sm8150-iris
+
+  clocks:
+    maxItems: 5
+
+  clock-names:
+    items:
+      - const: iface
+      - const: iface1
+      - const: bus
+      - const: core
+      - const: vcodec0_core
+
+  interconnects:
+    maxItems: 2
+
+  interconnect-names:
+    items:
+      - const: cpu-cfg
+      - const: video-mem
+
+  iommus:
+    maxItems: 2
+
+  operating-points-v2: true
+  opp-table:
+    type: object
+
+  power-domains:
+    maxItems: 4
+
+  power-domain-names:
+    items:
+      - const: venus
+      - const: vcodec0
+      - const: mx
+      - const: mmcx
+
+  resets:
+    maxItems: 3
+
+  reset-names:
+    items:
+      - const: bus0
+      - const: bus1
+      - const: core
+
+required:
+  - compatible
+  - interconnects
+  - interconnect-names
+  - iommus
+  - power-domain-names
+  - resets
+  - reset-names
+
+allOf:
+  - $ref: qcom,venus-common.yaml#
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/clock/qcom,gcc-sc8180x.h>
+    #include <dt-bindings/clock/qcom,videocc-sm8150.h>
+    #include <dt-bindings/interconnect/qcom,icc.h>
+    #include <dt-bindings/interconnect/qcom,sc8180x.h>
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+    #include <dt-bindings/power/qcom,rpmhpd.h>
+
+    video-codec@aa00000 {
+        compatible = "qcom,sc8180x-iris", "qcom,sm8150-iris";
+        reg = <0x0aa00000 0x100000>;
+        interrupts = <GIC_SPI 174 IRQ_TYPE_LEVEL_HIGH>;
+
+        clocks = <&gcc GCC_VIDEO_AXI0_CLK>,
+                 <&gcc GCC_VIDEO_AXIC_CLK>,
+                 <&videocc VIDEO_CC_IRIS_AHB_CLK>,
+                 <&videocc VIDEO_CC_MVSC_CORE_CLK>,
+                 <&videocc VIDEO_CC_MVS0_CORE_CLK>;
+        clock-names = "iface",
+                      "iface1",
+                      "bus",
+                      "core",
+                      "vcodec0_core";
+
+        iommus = <&apps_smmu 0x2300 0x0>,
+                 <&apps_smmu 0x2340 0x0>;
+
+        interconnects = <&gem_noc MASTER_AMPSS_M0 QCOM_ICC_TAG_ACTIVE_ONLY
+                         &config_noc SLAVE_VENUS_CFG QCOM_ICC_TAG_ACTIVE_ONLY>,
+                        <&mmss_noc MASTER_VIDEO_P0 QCOM_ICC_TAG_ALWAYS
+                         &mc_virt SLAVE_EBI_CH0 QCOM_ICC_TAG_ALWAYS>;
+        interconnect-names = "cpu-cfg",
+                             "video-mem";
+
+        memory-region = <&video_mem>;
+
+        operating-points-v2 = <&iris_opp_table>;
+
+        power-domains = <&videocc VENUS_GDSC>,
+                        <&videocc VCODEC0_GDSC>,
+                        <&rpmhpd SC8180X_MX>,
+                        <&rpmhpd SC8180X_MMCX>;
+        power-domain-names = "venus",
+                             "vcodec0",
+                             "mx",
+                             "mmcx";
+
+        resets = <&gcc GCC_VIDEO_AXI0_CLK_BCR>,
+                 <&gcc GCC_VIDEO_AXIC_CLK_BCR>,
+                 <&videocc VIDEO_CC_MVSC_CORE_CLK_BCR>;
+        reset-names = "bus0",
+                      "bus1",
+                      "core";
+
+        iris_opp_table: opp-table {
+            compatible = "operating-points-v2";
+
+            opp-200000000 {
+                opp-hz = /bits/ 64 <200000000>;
+                required-opps = <&rpmhpd_opp_svs>,
+                                <&rpmhpd_opp_low_svs>;
+            };
+
+            opp-240000000 {
+                opp-hz = /bits/ 64 <240000000>;
+                required-opps = <&rpmhpd_opp_svs>,
+                                <&rpmhpd_opp_low_svs>;
+            };
+
+            opp-338000000 {
+                opp-hz = /bits/ 64 <338000000>;
+                required-opps = <&rpmhpd_opp_svs>,
+                                <&rpmhpd_opp_svs>;
+            };
+
+            opp-365000000 {
+                opp-hz = /bits/ 64 <365000000>;
+                required-opps = <&rpmhpd_opp_svs_l1>,
+                                <&rpmhpd_opp_svs_l1>;
+            };
+
+            opp-444000000 {
+                opp-hz = /bits/ 64 <444000000>;
+                required-opps = <&rpmhpd_opp_svs_l1>,
+                                <&rpmhpd_opp_nom>;
+            };
+
+            opp-533000000 {
+                opp-hz = /bits/ 64 <533000000>;
+                required-opps = <&rpmhpd_opp_nom>,
+                                <&rpmhpd_opp_turbo>;
+            };
+        };
+    };

-- 
2.56.1

