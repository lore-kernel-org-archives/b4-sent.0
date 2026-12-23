From: Devon Openheim <devopenm@proton.me>
Date: Wed, 23 Dec 2026 12:13:23 +0100
Subject: [PATCH v2 1/4] dt-bindings: media: qcom: Document MSM8937 Venus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-b4-msm8937-venus-v2-1-f29e4eb6e7ec@proton.me>
References: <20261223-b4-msm8937-venus-v2-0-f29e4eb6e7ec@proton.me>
In-Reply-To: <20261223-b4-msm8937-venus-v2-0-f29e4eb6e7ec@proton.me>
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Barnab=C3=A1s_Cz=C3=A9m=C3=A1n?= <barnabas.czeman@mainlining.org>, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798024477; l=3510;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=5jy+EIpeSSCsfquWSavAdIDY44Xj+gEZQrftxP9CIwk=;
 b=wiTYbIs8k9fa2Ub0gyyaM33O3vi6rR8jxW0wXyUpBkIv3BWLfECRnsCsNxlGU+Vme58GphGsB
 gB/MsPG0OmmDoNNkjzIKiQNTFFxIfPNm1KUsimYpvbJRBWJxCJzN5Fw
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a device tree binding schema for the Venus video encode and decode
accelerator on Qualcomm MSM8937, modeled on qcom,qcm2290-venus.yaml with
4 clocks (core, iface, bus, vcodec0_core), 3 power domains (venus,
vcodec0, cx), iommus, memory-region, operating-points-v2, and optional
interconnects.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
 .../bindings/media/qcom,msm8937-venus.yaml         | 106 +++++++++++++++++++++
 1 file changed, 106 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/qcom,msm8937-venus.yaml b/Documentation/devicetree/bindings/media/qcom,msm8937-venus.yaml
new file mode 100644
index 000000000..49f1ae0b5
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/qcom,msm8937-venus.yaml
@@ -0,0 +1,106 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/qcom,msm8937-venus.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Qualcomm MSM8937 Venus video encode and decode accelerators
+
+maintainers:
+  - Devon Openheim <devopenm@proton.me>
+
+description:
+  The Venus IP is a video encode and decode accelerator present
+  on Qualcomm platforms.
+
+allOf:
+  - $ref: qcom,venus-common.yaml#
+
+properties:
+  compatible:
+    const: qcom,msm8937-venus
+
+  clocks:
+    maxItems: 4
+
+  clock-names:
+    items:
+      - const: core
+      - const: iface
+      - const: bus
+      - const: vcodec0_core
+
+  power-domains:
+    maxItems: 3
+
+  power-domain-names:
+    items:
+      - const: venus
+      - const: vcodec0
+      - const: cx
+
+  iommus:
+    maxItems: 1
+
+  interconnects:
+    maxItems: 2
+
+  interconnect-names:
+    items:
+      - const: video-mem
+      - const: cpu-cfg
+
+  operating-points-v2: true
+
+  opp-table:
+    type: object
+
+required:
+  - compatible
+  - power-domain-names
+  - iommus
+
+unevaluatedProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/clock/qcom,gcc-msm8917.h>
+    #include <dt-bindings/interrupt-controller/arm-gic.h>
+    #include <dt-bindings/power/qcom-rpmpd.h>
+
+    video-codec@1d00000 {
+        compatible = "qcom,msm8937-venus";
+        reg = <0x01d00000 0xff000>;
+        clocks = <&gcc GCC_VENUS0_VCODEC0_CLK>,
+                 <&gcc GCC_VENUS0_AHB_CLK>,
+                 <&gcc GCC_VENUS0_AXI_CLK>,
+                 <&gcc GCC_VENUS0_CORE0_VCODEC0_CLK>;
+        clock-names = "core",
+                      "iface",
+                      "bus",
+                      "vcodec0_core";
+        interrupts = <GIC_SPI 44 IRQ_TYPE_LEVEL_HIGH>;
+        power-domains = <&gcc VENUS_GDSC>,
+                        <&gcc VENUS_CORE0_GDSC>,
+                        <&rpmpd RPMPD_VDDCX>;
+        power-domain-names = "venus",
+                             "vcodec0",
+                             "cx";
+        iommus = <&apps_iommu 0x16>;
+        memory-region = <&venus_mem>;
+        operating-points-v2 = <&venus_opp_table>;
+
+        venus_opp_table: opp-table {
+            compatible = "operating-points-v2";
+
+            opp-166150000 {
+                opp-hz = /bits/ 64 <166150000>;
+                required-opps = <&rpmpd_opp_min_svs>;
+            };
+
+            opp-360000000 {
+                opp-hz = /bits/ 64 <360000000>;
+                required-opps = <&rpmpd_opp_turbo>;
+            };
+        };
+    };

-- 
2.56.1

