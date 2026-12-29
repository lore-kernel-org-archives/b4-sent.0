From: dingdang66686 <dingdang66686@gmail.com>
Date: Wed, 30 Dec 2026 02:29:30 +0800
Subject: [PATCH RFC 1/3] media: dt-bindings: ovti,ov5675: Document OV5678
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ov5678-v1-1-91feaab34ca3@gmail.com>
References: <20261230-ov5678-v1-0-91feaab34ca3@gmail.com>
In-Reply-To: <20261230-ov5678-v1-0-91feaab34ca3@gmail.com>
To: linux-media@vger.kernel.org
Cc: devicetree@vger.kernel.org, Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Dan Scally <dan.scally@ideasonboard.com>, Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Quentin Schulz <quentin.schulz@theobroma-systems.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798568987; l=1457;
 i=dingdang66686@gmail.com; s=ov5678; h=from:subject:message-id;
 bh=P1jVxNeFDj5m9dJfsl8/O8wpWAr+cZJobWd4fAcWv/0=;
 b=DAr1kKbg4bVv/CIJxgjeAYn4peAXZpF+kTrL48pNnoEfyyjg/rIuCjaWLhF0P9ZsV1TtanBca
 Mq8nO0cf9g4BngYBpIxTAqtNQMFgg1rmFpb88fLjOTST81wNnErxwFS
X-Developer-Key: i=dingdang66686@gmail.com; a=ed25519;
 pk=EQpZiCg1Nea/9BNwQR6rqssB9v/HaQ7bP4C+vk4NhBQ=
X-Endpoint-Received: by B4 Relay for dingdang66686@gmail.com/ov5678 with auth_id=2041
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OV5678 shares the OV5675 chip ID and CSI-2 interface but uses
a different pixel mosaic, PLL setup and frame timing. Give it a
distinct compatible without an OV5675 fallback.

Signed-off-by: dingdang66686 <dingdang66686@gmail.com>
---
 Documentation/devicetree/bindings/media/i2c/ovti,ov5675.yaml | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/media/i2c/ovti,ov5675.yaml b/Documentation/devicetree/bindings/media/i2c/ovti,ov5675.yaml
index 6df62fd..9dd0a57 100644
--- a/Documentation/devicetree/bindings/media/i2c/ovti,ov5675.yaml
+++ b/Documentation/devicetree/bindings/media/i2c/ovti,ov5675.yaml
@@ -5,7 +5,7 @@
 $id: http://devicetree.org/schemas/media/i2c/ovti,ov5675.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Omnivision OV5675 CMOS Sensor
+title: Omnivision OV5675 and OV5678 CMOS Sensors
 
 maintainers:
   - Quentin Schulz <quentin.schulz@theobroma-systems.com>
@@ -22,9 +22,14 @@ description: |
   This chip is programmable through I2C and two-wire SCCB. The sensor output
   is available via CSI-2 serial data output (up to 2-lane).
 
+  The OV5678 is an RGB-IR variant with a different PLL configuration and
+  frame timing. Both sensors report the same chip ID.
+
 properties:
   compatible:
-    const: ovti,ov5675
+    enum:
+      - ovti,ov5675
+      - ovti,ov5678
 
   reg:
     maxItems: 1

-- 
2.98.0

