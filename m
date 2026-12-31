From: Long Zhao <longzhao@ambarella.com>
Date: Thu, 31 Dec 2026 16:48:28 +0800
Subject: [PATCH 1/3] dt-bindings: pinctrl: ambarella: add CV75 SDIO IOMUX
 registers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-cv75-mmc-pinctrl-v1-1-0584847679f4@ambarella.com>
References: <20261231-b4-cv75-mmc-pinctrl-v1-0-0584847679f4@ambarella.com>
In-Reply-To: <20261231-b4-cv75-mmc-pinctrl-v1-0-0584847679f4@ambarella.com>
To: Linus Walleij <linusw@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, soc@lists.linux.dev, 
 Long Zhao <longzhao@ambarella.com>, Long Zhao <zl020895@163.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798706916; l=1741;
 i=longzhao@ambarella.com; s=20260730; h=from:subject:message-id;
 bh=AsWQeoiqDKPgvlpAC7zP4aBZOYNsCIUZ2G+kM2ZtJmo=;
 b=gtEIIpCiPC37UjR4qVNG0lJzvEoVvUFmcBNK8bl7MpGnLPSZ2vt2zl0HEWd1cKDLkwewEzcAc
 ntzzGsRLJN6CO5pnEkltSiNoRzlT//xpeGLN7Ajoxs/wIcPmt8TFjOD
X-Developer-Key: i=longzhao@ambarella.com; a=ed25519;
 pk=/xGhPTOX0/eYsyTWzyjjgAIW1Z/YD+IlnOnvcdRozow=
X-Endpoint-Received: by B4 Relay for longzhao@ambarella.com/20260730 with auth_id=903
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CV75 routes the SD/MMC pins through a separate SDIO IOMUX block at
0xe4011000. The block is write-only and only the SD pins are behind
it, so it is a second register window of the same pin controller.

Extend reg to two windows and add reg-names. The second window is
optional, so existing device trees keep validating and working.

Signed-off-by: Long Zhao <longzhao@ambarella.com>
---
 .../bindings/pinctrl/ambarella,cv75-pinctrl.yaml        | 17 ++++++++++++++---
 1 file changed, 14 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/pinctrl/ambarella,cv75-pinctrl.yaml b/Documentation/devicetree/bindings/pinctrl/ambarella,cv75-pinctrl.yaml
index ee464a0f80d9..6e8706cde100 100644
--- a/Documentation/devicetree/bindings/pinctrl/ambarella,cv75-pinctrl.yaml
+++ b/Documentation/devicetree/bindings/pinctrl/ambarella,cv75-pinctrl.yaml
@@ -23,8 +23,18 @@ properties:
     const: ambarella,cv75-pinctrl
 
   reg:
-    maxItems: 1
-    description: IOMUX registers
+    minItems: 1
+    maxItems: 2
+    description: |
+      IOMUX registers, optionally followed by the SDIO IOMUX registers.
+
+  reg-names:
+    minItems: 1
+    maxItems: 2
+    items:
+      enum:
+        - iomux
+        - sdio-iomux
 
   ambarella,drive-strength-syscon:
     $ref: /schemas/types.yaml#/definitions/phandle
@@ -224,7 +234,8 @@ examples:
   - |
     pinctrl: pinctrl@e4010000 {
         compatible = "ambarella,cv75-pinctrl";
-        reg = <0xe4010000 0x1000>;
+        reg = <0xe4010000 0x1000>, <0xe4011000 0x1000>;
+        reg-names = "iomux", "sdio-iomux";
         ambarella,drive-strength-syscon = <&rct>;
         ambarella,pull-syscon = <&scratchpad>;
 

-- 
2.34.1

