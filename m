From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:48:45 +0000
Subject: [PATCH 1/3] media: dt-bindings: dongwoon,dw9807-vcm: Add DW9808
 and supplies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-dw9808-v1-1-515c0f1545ce@enser.io>
References: <20261221-b4-dw9808-v1-0-515c0f1545ce@enser.io>
In-Reply-To: <20261221-b4-dw9808-v1-0-515c0f1545ce@enser.io>
To: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, linux-media@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839327; l=2323;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=Q+1E9CUh70dKVdGOfp4aQBTRljnWR41Iy6IBbukSW40=;
 b=EGxqz0OrNjhuSj+naZ5ZDNuGKm1fY+BbqodVqH2tyP62FscKoiilw0iEugYeh0npPUfdDkcji
 fBaZvycCnqIDph+9Q5QL9fH6vvk14y0eBheL/e8OcgBVFynfXCtAmgU
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DW9808 is a lens driver with the DW9807 register interface plus a
ring (SAC) drive mode. The driver has to know which part it is talking
to, so give it its own compatible rather than a fallback.

Also document the optional core and I/O supplies. On the Samsung Galaxy
Tab S6 they are switched, and they are off whenever the camera sensor
they are shared with is powered down.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
 .../bindings/media/i2c/dongwoon,dw9807-vcm.yaml    | 22 +++++++++++++++++++---
 1 file changed, 19 insertions(+), 3 deletions(-)

diff --git a/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml b/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml
index aae246ca3fcf..44665a70fa81 100644
--- a/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml
+++ b/Documentation/devicetree/bindings/media/i2c/dongwoon,dw9807-vcm.yaml
@@ -5,22 +5,31 @@
 $id: http://devicetree.org/schemas/media/i2c/dongwoon,dw9807-vcm.yaml#
 $schema: http://devicetree.org/meta-schemas/core.yaml#
 
-title: Dongwoon Anatech DW9807 voice coil lens driver
+title: Dongwoon Anatech DW9807 and DW9808 voice coil lens drivers
 
 maintainers:
   - Sakari Ailus <sakari.ailus@linux.intel.com>
 
 description: |
   DW9807 is a 10-bit DAC with current sink capability. It is intended for
-  controlling voice coil lenses.
+  controlling voice coil lenses. DW9808 has the same register interface and
+  adds a ring (SAC) drive mode.
 
 properties:
   compatible:
-    const: dongwoon,dw9807-vcm
+    enum:
+      - dongwoon,dw9807-vcm
+      - dongwoon,dw9808
 
   reg:
     maxItems: 1
 
+  vdd-supply:
+    description: Core supply.
+
+  vio-supply:
+    description: I2C I/O supply.
+
 required:
   - compatible
   - reg
@@ -37,5 +46,12 @@ examples:
             compatible = "dongwoon,dw9807-vcm";
             reg = <0x0e>;
         };
+
+        lens@c {
+            compatible = "dongwoon,dw9808";
+            reg = <0x0c>;
+            vdd-supply = <&vreg_cam_vana>;
+            vio-supply = <&vreg_cam_vio>;
+        };
     };
 ...

-- 
2.56.1

