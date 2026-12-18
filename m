From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Fri, 18 Dec 2026 22:31:05 +0700
Subject: [PATCH] ASoC: dt-bindings: nxp,tfa989x: Add TFA9887
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-tfa9887-binding-v1-1-4f0f3c6c4096@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQ6CMBAF0KtM/pomdJRSexXjAsoUxkU1LRoTw
 t0Nunybt6FKUakItKHIW6s+MgLZhhCXIc9idEIgcMvOsvVmTcPF+96MmifNs+EUHZ87cSfp0RC
 eRZJ+fuP19nd9jXeJ69Fg37/170rncwAAAA==
X-Change-ID: 20261218-tfa9887-binding-2fc6245e63e7
To: Stephan Gerhold <stephan@gerhold.net>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-sound@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-tegra@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797607864; l=1567;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=Ts26a7EPqTvoUG8h1LEPOXLPy76cDlGcC+ZbHllJNXQ=;
 b=CKiv+/wWxwK8nttM5Bz8TX9wXpdvmoqnP5gylcU9MdxySyfs9GvuVsUa1HZYZgMSEdWEGUb6y
 JkX1RMNQgtHDRf6v45GjvhU4NSKXMW9gjtb8pdrQ1Qtr4HwUqUBEMxm
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The two TFA9887 amplifiers on the NVIDIA SHIELD Portable report the same
revision as the TFA9895 (0x12) and play with its setup, so describe the
TFA9887 with a fallback to nxp,tfa9895.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
The NVIDIA SHIELD Portable (Tegra114, roth) drives its speakers with two
TFA9887. Tested there on v7.4-rc7 with the existing tfa989x driver through
the nxp,tfa9895 fallback: both amplifiers probe and play.

The board side depends on an upcoming Tegra series: a multi-codec link in
tegra_asoc_machine and the roth device tree.
---
 Documentation/devicetree/bindings/sound/nxp,tfa989x.yaml | 12 ++++++++----
 1 file changed, 8 insertions(+), 4 deletions(-)

diff --git a/Documentation/devicetree/bindings/sound/nxp,tfa989x.yaml b/Documentation/devicetree/bindings/sound/nxp,tfa989x.yaml
index fd2415e231eb..d3e2abd16037 100644
--- a/Documentation/devicetree/bindings/sound/nxp,tfa989x.yaml
+++ b/Documentation/devicetree/bindings/sound/nxp,tfa989x.yaml
@@ -14,10 +14,14 @@ allOf:
 
 properties:
   compatible:
-    enum:
-      - nxp,tfa9890
-      - nxp,tfa9895
-      - nxp,tfa9897
+    oneOf:
+      - enum:
+          - nxp,tfa9890
+          - nxp,tfa9895
+          - nxp,tfa9897
+      - items:
+          - const: nxp,tfa9887
+          - const: nxp,tfa9895
 
   reg:
     maxItems: 1

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261218-tfa9887-binding-2fc6245e63e7

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

