From: Rajan Yadav <rajanyadav0307@gmail.com>
Date: Mon, 07 Dec 2026 20:19:36 -0600
Subject: [PATCH v3 1/4] dt-bindings: vendor-prefixes: Add KickPi
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-k5c-dt-v1-v3-1-e133fc771748@gmail.com>
References: <20261207-k5c-dt-v1-v3-0-e133fc771748@gmail.com>
In-Reply-To: <20261207-k5c-dt-v1-v3-0-e133fc771748@gmail.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Maxime Ripard <mripard@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-sunxi@lists.linux.dev, 
 Andre Przywara <andre.przywara@arm.com>, 
 Paul Kocialkowski <paulk@sys-base.io>, 
 Rajan Yadav <rajanyadav0307@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796696376; l=1366;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=CCvlFMWtK4eB9/beyRJrMWd3DGFPFfUh1eDaYoyRres=;
 b=tdZWOk+3BzZqxFDk0txiGZLTPcVcWRPNsumhIaRBZ20w/ykzIojR0tGX5sYpaLm7vuQsoKL5g
 to0m1AVeqzfAP1qV4ZdxccBDsuwd+uGNkB5hlBCZxMo+aFro3Em7DKi
X-Developer-Key: i=rajanyadav0307@gmail.com; a=ed25519;
 pk=4ZPeiP5qrv2b44q/Obxi2koUS70Q6npbttJnpUoTlgg=
X-Endpoint-Received: by B4 Relay for rajanyadav0307@gmail.com/20261103 with auth_id=1391
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KickPi K5C with Allwinner A133 SoC is made by
Shenzhen Kickpi Digital Technology Co., Ltd.
Add a vendor prefix for them.

Link: https://www.kickpi.com/
Reviewed-by: Rob Herring (Arm) <robh@kernel.org>
Signed-off-by: Rajan Yadav <rajanyadav0307@gmail.com>
---
Changes in v2:
- rebased on next-20261127
- moved AI note from commit message below "---" line
- the trademark sentence dropped
- the subject shortened

Anthropic's Claude Code (Opus 5.5) added the 2 YAML lines in v1.
For v2 it rebased the patch onto next-20261127 and ran checkpatch,
dt_binding_check and dtbs_check.
I reviewed the code line by line, ensuring correctness and purpose
of change.
---
 Documentation/devicetree/bindings/vendor-prefixes.yaml | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/Documentation/devicetree/bindings/vendor-prefixes.yaml b/Documentation/devicetree/bindings/vendor-prefixes.yaml
index 5471a06f93f1..a67f9c1c8967 100644
--- a/Documentation/devicetree/bindings/vendor-prefixes.yaml
+++ b/Documentation/devicetree/bindings/vendor-prefixes.yaml
@@ -919,6 +919,8 @@ patternProperties:
     description: Keymile GmbH
   "^khadas,.*":
     description: Khadas
+  "^kickpi,.*":
+    description: Shenzhen Kickpi Digital Technology Co., Ltd.
   "^kiebackpeter,.*":
     description: Kieback & Peter GmbH
   "^kinetic,.*":

-- 
2.34.1

