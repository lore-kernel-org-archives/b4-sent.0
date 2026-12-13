From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:29 +0530
Subject: [PATCH] dt-bindings: cpufreq: mediatek-hw: Allow three performance
 domains
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-cpufreq-v1-1-301f6418863a@yahoo.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSwqAIBSF4a3EHSekPZC2Eg3MrnUbmGlFEO09r
 eEH5/w3BPSEAdrsBo8nBVptBM8z0LOyEzIao0EUouGCl0ylOdPuMB43ZhopBlXVpeQa4sd5NHR
 9va7/HY5hQb2nCDzPC+xLL51xAAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150808; l=1188;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=u+Qv0YysBcWNapU55ArRpWiGeF3o9LtIo+VtX60qKQM=;
 b=pz+TDrPXAjVbyL66Cj6AnyT7fwxE5ffKeCMA4yDmn2y9psgAzEo5Jw/QLT7oyTdmeXjwZ4x4S
 x+vNo2A2J8rDIWz6OWUXJWaXa8k55qK3gAV8aoE2/NVfpV6zyssGtTh
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 (Dimensity 9000) has three CPU clusters, Cortex-A510,
Cortex-A710 and Cortex-X2, each with its own frequency domain and its
own register range in the CPUFREQ hardware.

Raise the maximum number of register ranges to three.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml b/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml
index d0aecde2b89b..3cb32c1a84b8 100644
--- a/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml
+++ b/Documentation/devicetree/bindings/cpufreq/cpufreq-mediatek-hw.yaml
@@ -20,7 +20,7 @@ properties:
 
   reg:
     minItems: 1
-    maxItems: 2
+    maxItems: 3
     description:
       Addresses and sizes for the memory of the HW bases in
       each frequency domain. Each entry corresponds to

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-cpufreq-f682ba45381c

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

