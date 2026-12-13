From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:37 +0530
Subject: [PATCH v2] dt-bindings: cpufreq: mediatek-hw: Add MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-cpufreq-v2-1-f4e95be54491@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNwQ6DIBAFf8XsuTQuWEJ66n80HpAuhSYVBTU1h
 n+v2HOPk8ybt0Gi6CnBtdog0uKTD/0O/FSBcbp/EvOPnYHXXCJHwXTRmRlmG2lkVire6eYiFBr
 YN0Mk6z9H797+OM3di8xUIsVwPk0hrsfhgsX7116QIRM1WtmgUlLo26pdCGcT3tDmnL+V1r2Kv
 AAAAA==
X-Change-ID: 20261213-aries-cpufreq-f682ba45381c
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>, 
 Zhongqiu Han <zhongqiu.han@oss.qualcomm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Hector Yuan <hector.yuan@mediatek.com>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180636; l=2321;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=cHCTpLiHDK3fTzWxCiHvYUDWs84Q/cploEMEvbY/Voc=;
 b=UM9p58yoYRp63YDfZyecURFp57F5imRK6Mv2TJjacyQCizjZJ3vIDkVP90Z3c8NkAliLZez9I
 zmS1f62VjfbAWN+Jk8YLhC+60Vv4O/wsvciWN7RYuk1utxx9bhCv72h
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) has three CPU clusters, Cortex-A510,
Cortex-A710 and Cortex-X2, each with its own frequency domain and its
own register range in the CPUFREQ hardware.

Add a compatible for it, with the generic one as fallback, and allow it
three register ranges. The other SoCs keep at most two.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
I used an LLM-based coding assistant to help write and split this
patch. I reviewed every change and tested it on the OnePlus Pad.
---
Changes in v2:
- Add a mediatek,mt6983-cpufreq-hw compatible with the generic fallback,
  and allow the third performance domain for it only, instead of for all
  SoCs (Sashiko, Zhongqiu).
- Link to v1: https://patch.msgid.link/20261213-aries-cpufreq-v1-1-301f6418863a@yahoo.com
---
 .../bindings/cpufreq/cpufreq-mediatek-hw.yaml      | 23 ++++++++++++++++++++--
 1 file changed, 21 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml b/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml
index d0aecde2b89b..f595584be369 100644
--- a/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml
+++ b/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml
@@ -16,11 +16,15 @@ description:
 
 properties:
   compatible:
-    const: mediatek,cpufreq-hw
+    oneOf:
+      - const: mediatek,cpufreq-hw
+      - items:
+          - const: mediatek,mt6983-cpufreq-hw
+          - const: mediatek,cpufreq-hw
 
   reg:
     minItems: 1
-    maxItems: 2
+    maxItems: 3
     description:
       Addresses and sizes for the memory of the HW bases in
       each frequency domain. Each entry corresponds to
@@ -38,6 +42,21 @@ required:
   - reg
   - "#performance-domain-cells"
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          contains:
+            const: mediatek,mt6983-cpufreq-hw
+    then:
+      properties:
+        reg:
+          minItems: 3
+    else:
+      properties:
+        reg:
+          maxItems: 2
+
 additionalProperties: false
 
 examples:

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-cpufreq-f682ba45381c

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

