From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:11:43 +0200
Subject: [PATCH v16 17/70] dt-bindings: soc: qcom: cpr3: add the MSM8996
 CPU CPR3 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-17-34de6f321794@oss.qualcomm.com>
References: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
In-Reply-To: <20261219-cpr3-gfx-v16-0-34de6f321794@oss.qualcomm.com>
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, Oleksij Rempel <o.rempel@pengutronix.de>, 
 Jon Hunter <jonathanh@nvidia.com>, 
 Romain Gantois <romain.gantois@bootlin.com>, 
 Robert Marko <robimarko@gmail.com>, Bjorn Andersson <andersson@kernel.org>, 
 Lee Jones <lee@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Ulf Hansson <ulfh@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, 
 Ilia Lin <ilia.lin@kernel.org>, Harry Austen <hpausten@protonmail.com>, 
 Yassine Oudjana <y.oudjana@protonmail.com>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-pm@vger.kernel.org, mfd@lists.linux.dev, 
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=8217;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=jvZ+yQ4ZAOKRwoi7kztlSzBAK9MMP93IeLrgMc7hiao=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb2s0iK5st9o6VJ5UZxgLb90UDisV6UbGdcZK
 7SrgjApCN+JATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9rAAKCRCLPIo+Aiko
 1YT4B/9bRHYaglvPfdidveqOqGFASvlpVoVA0cNxixUV+Y5t0ZwHu9BurcuwSQ+A1Rha5Qw+Ywj
 O07ZOTIy3mAetax94yYgbPftTJCrn9apLs5H26TpDL8zJNUFLSia/UASEChe4wbJ//m+79NDvjg
 RekdTH1LSSr8Tw2rJUFNoEk+kNl3DLi10/KInGki6iLUeotbUbBEnwHMxPaZOjrURB0ab8H0Mja
 1C5FS2RghL1LX8YgcvtH4SoqI8Dppma/vIaeEPmfiygf4neKrsYgE3/bAZJJh3WvIL8pWOODROT
 3ml7HPJjloejvzO4eo9vXXkzICwySOgKT0Q61tSAyk1CITid
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On MSM8996 a two-thread CPR3 controller measures both CPU clusters and
the CPU bus fabric, which share one rail, VDD_APCC, in a software closed
loop. It switches the array power mux and the memory accelerator in the
APCC global block, and each cluster can run from its own LDO instead of
from the rail. Each thread fuses the ring oscillators, initial voltages,
target quotients and quotient offsets of five fuse corners, which some
parts carry at a redundant location, and the initial difference of the
aging sensor is fused too.

MSM8996Pro has the same controller with its own corner tables, and also
fuses voltage offsets for the CPU bus fabric, split over several fuse
rows, so it gets its own compatible and more cells.

Describe both. The LDO supplies are optional, as a cluster can always
stay on the rail.

Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 .../devicetree/bindings/soc/qcom/qcom,cpr3.yaml    | 166 ++++++++++++++++++++-
 1 file changed, 164 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/soc/qcom/qcom,cpr3.yaml b/Documentation/devicetree/bindings/soc/qcom/qcom,cpr3.yaml
index 0c5462898a12..d678c3f6a313 100644
--- a/Documentation/devicetree/bindings/soc/qcom/qcom,cpr3.yaml
+++ b/Documentation/devicetree/bindings/soc/qcom/qcom,cpr3.yaml
@@ -23,6 +23,8 @@ properties:
       - enum:
           - qcom,msm8996-cpr3-gfx
           - qcom,msm8996pro-cpr3-gfx
+          - qcom,msm8996-cpr3-cpu
+          - qcom,msm8996pro-cpr3-cpu
           - qcom,msm8998-cpr4-gfx
           - qcom,sdm630-cpr4-gfx
           - qcom,msm8998-cprh
@@ -59,14 +61,21 @@ properties:
     $ref: /schemas/types.yaml#/definitions/phandle
     description: phandle to syscon for writing ACC settings
 
+  pwrcl-ldo-supply:
+    description: LDO which can supply the power CPU cluster from the CPU rail
+
+  perfcl-ldo-supply:
+    description:
+      LDO which can supply the performance CPU cluster from the CPU rail
+
   nvmem-cells:
     description: Cells containing the fuse corners and revision data
     minItems: 6
-    maxItems: 40
+    maxItems: 88
 
   nvmem-cell-names:
     minItems: 6
-    maxItems: 40
+    maxItems: 88
 
   operating-points-v2: true
 
@@ -106,6 +115,18 @@ allOf:
       properties:
         '#power-domain-cells':
           const: 1
+  - if:
+      not:
+        properties:
+          compatible:
+            contains:
+              enum:
+                - qcom,msm8996-cpr3-cpu
+                - qcom,msm8996pro-cpr3-cpu
+    then:
+      properties:
+        pwrcl-ldo-supply: false
+        perfcl-ldo-supply: false
   - if:
       properties:
         compatible:
@@ -113,6 +134,8 @@ allOf:
             enum:
               - qcom,msm8996-cpr3-gfx
               - qcom,msm8996pro-cpr3-gfx
+              - qcom,msm8996-cpr3-cpu
+              - qcom,msm8996pro-cpr3-cpu
               - qcom,msm8998-cpr4-gfx
               - qcom,sdm630-cpr4-gfx
     then:
@@ -161,6 +184,145 @@ allOf:
         - interrupts
         - vdd-supply
         - acc-syscon
+  - if:
+      properties:
+        compatible:
+          contains:
+            enum:
+              - qcom,msm8996-cpr3-cpu
+              - qcom,msm8996pro-cpr3-cpu
+    then:
+      properties:
+        clocks:
+          items:
+            - description: CPR core reference clock
+        clock-names:
+          items:
+            - const: core
+        acc-syscon:
+          description:
+            the APCC global block holding the memory accelerator and the
+            array power mux selectors
+        nvmem-cell-names:
+          minItems: 78
+          items:
+            - const: cpr_speed_bin
+            - const: cpr_fuse_revision
+            - const: cpr_limitation
+            - const: cpr_partial_binning
+            - const: cpr_redundant
+            - const: cpr0_quotient1
+            - const: cpr0_quotient2
+            - const: cpr0_quotient3
+            - const: cpr0_quotient4
+            - const: cpr0_quotient5
+            - const: cpr0_quotient_offset3
+            - const: cpr0_quotient_offset4
+            - const: cpr0_quotient_offset5
+            - const: cpr0_init_voltage1
+            - const: cpr0_init_voltage2
+            - const: cpr0_init_voltage3
+            - const: cpr0_init_voltage4
+            - const: cpr0_init_voltage5
+            - const: cpr0_ring_osc1
+            - const: cpr0_ring_osc2
+            - const: cpr0_ring_osc3
+            - const: cpr0_ring_osc4
+            - const: cpr0_ring_osc5
+            - const: cpr1_quotient1
+            - const: cpr1_quotient2
+            - const: cpr1_quotient3
+            - const: cpr1_quotient4
+            - const: cpr1_quotient5
+            - const: cpr1_quotient_offset3
+            - const: cpr1_quotient_offset4
+            - const: cpr1_quotient_offset5
+            - const: cpr1_init_voltage1
+            - const: cpr1_init_voltage2
+            - const: cpr1_init_voltage3
+            - const: cpr1_init_voltage4
+            - const: cpr1_init_voltage5
+            - const: cpr1_ring_osc1
+            - const: cpr1_ring_osc2
+            - const: cpr1_ring_osc3
+            - const: cpr1_ring_osc4
+            - const: cpr1_ring_osc5
+            - const: cpr0_quotient1_redun
+            - const: cpr0_quotient2_redun
+            - const: cpr0_quotient3_redun
+            - const: cpr0_quotient4_redun
+            - const: cpr0_quotient5_redun
+            - const: cpr0_quotient_offset3_redun
+            - const: cpr0_quotient_offset4_redun
+            - const: cpr0_quotient_offset5_redun
+            - const: cpr0_init_voltage1_redun
+            - const: cpr0_init_voltage2_redun
+            - const: cpr0_init_voltage3_redun
+            - const: cpr0_init_voltage4_redun
+            - const: cpr0_init_voltage5_redun
+            - const: cpr0_ring_osc1_redun
+            - const: cpr0_ring_osc2_redun
+            - const: cpr0_ring_osc3_redun
+            - const: cpr0_ring_osc4_redun
+            - const: cpr0_ring_osc5_redun
+            - const: cpr1_quotient1_redun
+            - const: cpr1_quotient2_redun
+            - const: cpr1_quotient3_redun
+            - const: cpr1_quotient4_redun
+            - const: cpr1_quotient5_redun
+            - const: cpr1_quotient_offset3_redun
+            - const: cpr1_quotient_offset4_redun
+            - const: cpr1_quotient_offset5_redun
+            - const: cpr1_init_voltage1_redun
+            - const: cpr1_init_voltage2_redun
+            - const: cpr1_init_voltage3_redun
+            - const: cpr1_init_voltage4_redun
+            - const: cpr1_init_voltage5_redun
+            - const: cpr1_ring_osc1_redun
+            - const: cpr1_ring_osc2_redun
+            - const: cpr1_ring_osc3_redun
+            - const: cpr1_ring_osc4_redun
+            - const: cpr1_ring_osc5_redun
+            - const: cpr_aging_quot_diff
+            - const: cpr_voltage_offset1_0
+            - const: cpr_voltage_offset1_1
+            - const: cpr_voltage_offset2_0
+            - const: cpr_voltage_offset2_1
+            - const: cpr_voltage_offset2_2
+            - const: cpr_voltage_offset3_0
+            - const: cpr_voltage_offset3_1
+            - const: cpr_voltage_offset4_0
+            - const: cpr_voltage_offset4_1
+            - const: cpr_voltage_offset5_0
+      required:
+        - interrupts
+        - vdd-supply
+        - acc-syscon
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,msm8996-cpr3-cpu
+    then:
+      properties:
+        nvmem-cells:
+          maxItems: 78
+        nvmem-cell-names:
+          maxItems: 78
+
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,msm8996pro-cpr3-cpu
+    then:
+      properties:
+        nvmem-cells:
+          minItems: 88
+        nvmem-cell-names:
+          minItems: 88
+
   - if:
       properties:
         compatible:

-- 
2.47.3

