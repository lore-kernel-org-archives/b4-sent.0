From: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
Date: Sat, 19 Dec 2026 01:12:13 +0200
Subject: [PATCH v16 47/70] dt-bindings: cpufreq: Add MSM8998 and
 SDM630/SDM660 CPUFREQ HW
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-cpr3-gfx-v16-47-34de6f321794@oss.qualcomm.com>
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
 linux-clk@vger.kernel.org, Krzysztof Kozlowski <krzk@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5898;
 i=dmitry.baryshkov@oss.qualcomm.com; h=from:subject:message-id;
 bh=9XCHt3ZMT6Ykocl8VMXWnQh2NQqj1hBuC9UDdf5uoB8=;
 b=owEBbQGS/pANAwAKAYs8ij4CKSjVAcsmYgBrJb289RcrEE2D82D9IcJNx1YHsScORsQYZbQH/
 MUCFIjtCRGJATMEAAEKAB0WIQRMcISVXLJjVvC4lX+LPIo+Aiko1QUCayW9vAAKCRCLPIo+Aiko
 1QE2B/9b0jvB1v2s0rB+5OOZa14ZcFcIh/uCrQGCr9sqqQdVtk4gHu+ovjJTEu+bx5zBV8B56v6
 zg4JjaCuo7px0DfXOMH/vfq2TqWfVt4Ub8cL2VAzLCx27vOcnCfdRxchaedAjWZ8QA3AGsagOOB
 4vB89cwotcufiVEj8jbmW87u3hpo7DeysRxpxwVCkFFQkFo7FfeePcW9E5nLV1gjBvfkt2O/g8/
 ailEhvsKX9vDdaqYqFJLTs4N+GAR7/9Zb0XLjZjS9O8eQJZprTocJ6bj6PSpzQRVOTQ0jce2qg2
 Q1zrPu8eb/ughDkw9JEHqdx3J5HZBPrK1MIom1z7o5SdqOAr
X-Developer-Key: i=dmitry.baryshkov@oss.qualcomm.com; a=openpgp;
 fpr=8F88381DD5C873E4AE487DA5199BF1243632046A
X-Endpoint-Received: by B4 Relay for dmitry.baryshkov@oss.qualcomm.com/default with auth_id=1899
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Konrad Dybcio <konrad.dybcio@linaro.org>

MSM8998, SDM630 and SDM660 carry the first iteration of the CPUFREQ HW
engine. Unlike the later ones, its Operating State Manager is not
programmed by the firmware, so the operating system has to program it
before requesting any performance state. That needs the OSM register
regions in addition to the frequency domains, a clock source for the
lowest lookup table entry, and the speed bin of the part.

The OSM also has to run from a 200 MHz clock for its timers to be
right, and the RCG feeding it is a register pair in the APCS that
nothing else describes, so it is listed as a register region as well.
Only MSM8998 has the ACD, so its regions come last and are required
there alone.

None of that fits the frequency-domain-only register layout the existing
schema describes, and merging the two would mean relaxing the register
constraints for every SoC only to tighten them again for all but these.
Describe them in a schema of their own instead.

Signed-off-by: Konrad Dybcio <konrad.dybcio@linaro.org>
[db: split into a separate schema, add the required speed bin nvmem
 cell, the OSM clock RCG and the SDM630/SDM660 compatibles, maintainers]
Signed-off-by: Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
---
 .../bindings/cpufreq/qcom,msm8998-cpufreq-hw.yaml  | 149 +++++++++++++++++++++
 1 file changed, 149 insertions(+)

diff --git a/Documentation/devicetree/bindings/cpufreq/qcom,msm8998-cpufreq-hw.yaml b/Documentation/devicetree/bindings/cpufreq/qcom,msm8998-cpufreq-hw.yaml
new file mode 100644
index 000000000000..118d00e1b183
--- /dev/null
+++ b/Documentation/devicetree/bindings/cpufreq/qcom,msm8998-cpufreq-hw.yaml
@@ -0,0 +1,149 @@
+# SPDX-License-Identifier: GPL-2.0-only OR BSD-2-Clause
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/cpufreq/qcom,msm8998-cpufreq-hw.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: Qualcomm Technologies, Inc. MSM8998 and SDM630/SDM660 CPUFREQ HW
+
+maintainers:
+  - Konrad Dybcio <konradybcio@kernel.org>
+  - Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>
+
+description: |
+  CPUFREQ HW is a hardware engine used by some Qualcomm Technologies, Inc.
+  (QTI) SoCs to manage frequency in hardware.
+
+  MSM8998, SDM630 and SDM660 carry the first iteration of the engine. Unlike
+  the later ones, its Operating State Manager (OSM) is not programmed by the
+  firmware, so the operating system has to program it before any performance
+  state can be requested. That needs the OSM register regions and the OSM
+  clock RCG (plus the ACD regions on MSM8998) in addition to the frequency
+  domains, a clock source for the lowest lookup table entry, and the speed bin
+  of the part, which selects the operating points it supports.
+
+properties:
+  compatible:
+    enum:
+      - qcom,msm8998-cpufreq-hw
+      - qcom,sdm630-cpufreq-hw
+      - qcom,sdm660-cpufreq-hw
+
+  reg:
+    minItems: 5
+    items:
+      - description: Frequency domain 0 register region
+      - description: Frequency domain 1 register region
+      - description: OSM domain 0 register region
+      - description: OSM domain 1 register region
+      - description: OSM core clock RCG
+      - description: OSM ACD 0 register region
+      - description: OSM ACD 1 register region
+
+  reg-names:
+    minItems: 5
+    items:
+      - const: freq-domain0
+      - const: freq-domain1
+      - const: osm-domain0
+      - const: osm-domain1
+      - const: osm-rcg
+      - const: osm-acd0
+      - const: osm-acd1
+
+  clocks:
+    items:
+      - description: XO Clock
+      - description: GPLL0 Clock
+
+  clock-names:
+    items:
+      - const: xo
+      - const: alternate
+
+  assigned-clocks:
+    items:
+      - description: 300MHz LUT[0] entry clock source (CPU SMUX clock)
+
+  assigned-clock-rates:
+    items:
+      - const: 300000000
+
+  nvmem-cells:
+    items:
+      - description: CPU speed bin fuse, selects the supported operating points
+
+  nvmem-cell-names:
+    items:
+      - const: speed_bin
+
+  '#freq-domain-cells':
+    const: 1
+
+  '#clock-cells':
+    const: 1
+
+required:
+  - compatible
+  - reg
+  - reg-names
+  - clocks
+  - clock-names
+  - assigned-clocks
+  - assigned-clock-rates
+  - nvmem-cells
+  - nvmem-cell-names
+  - '#freq-domain-cells'
+
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: qcom,msm8998-cpufreq-hw
+    then:
+      properties:
+        reg:
+          minItems: 7
+        reg-names:
+          minItems: 7
+    else:
+      properties:
+        reg:
+          maxItems: 5
+        reg-names:
+          maxItems: 5
+
+additionalProperties: false
+
+examples:
+  - |
+    #include <dt-bindings/clock/qcom,gcc-msm8998.h>
+    #include <dt-bindings/clock/qcom,rpmcc.h>
+
+    soc {
+        #address-cells = <1>;
+        #size-cells = <1>;
+
+        cpufreq@179c1000 {
+            compatible = "qcom,msm8998-cpufreq-hw";
+            reg = <0x179c1000 0x1000>, <0x179c3000 0x1000>,
+                  <0x179c0000 0x1000>, <0x179c2000 0x1000>,
+                  <0x179d112c 0x8>,
+                  <0x17914800 0x100>, <0x17814800 0x100>;
+            reg-names = "freq-domain0", "freq-domain1",
+                        "osm-domain0", "osm-domain1",
+                        "osm-rcg", "osm-acd0", "osm-acd1";
+
+            clocks = <&rpmcc RPM_SMD_XO_A_CLK_SRC>, <&gcc HMSS_GPLL0_CLK_SRC>;
+            clock-names = "xo", "alternate";
+
+            assigned-clocks = <&gcc HMSS_GPLL0_CLK_SRC>;
+            assigned-clock-rates = <300000000>;
+
+            nvmem-cells = <&cpr_efuse_speedbin>;
+            nvmem-cell-names = "speed_bin";
+
+            #freq-domain-cells = <1>;
+        };
+    };

-- 
2.47.3

