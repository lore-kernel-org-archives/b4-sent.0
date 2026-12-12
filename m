From: Vasiliy Doylov <neko@altlinux.org>
Date: Sat, 12 Dec 2026 23:04:06 +0300
Subject: [PATCH 1/2] dt-bindings: media: i2c: Add ON Semiconductor LC89821x
 VCM
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-lc89821x-v1-1-6cf5f1e1f5e0@altlinux.org>
References: <20261212-lc89821x-v1-0-6cf5f1e1f5e0@altlinux.org>
In-Reply-To: <20261212-lc89821x-v1-0-6cf5f1e1f5e0@altlinux.org>
To: Frieder Hannenheim <git@fhannenheim.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>
Cc: Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 David Heidelberg <david@ixit.cz>, David Sultaniiazov <x1z53@altlinux.org>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 ~postmarketos/upstreaming@lists.sr.ht, Vasiliy Doylov <neko@altlinux.org>, 
 Vasiliy Doylov <nekocwd@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3090; i=neko@altlinux.org;
 h=from:subject:message-id; bh=ts8F5PzNetzvfS5QZste+awUOuwWQK7UvYNT+yPVB/U=;
 b=owEBiQJ2/ZANAwAIARqnoh2z/c/oAcsmYgBrHajC9CiOh9OiyL/NJHZGx4rCURejMxXQis1sE
 XtrKoebAWWJAk8EAAEIADkWIQSoUhUyqEiYsiHywZ4ap6Ids/3P6AUCax2owhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQGqeiHbP9z+iiXg//aq0h1HIcvnsJ5lfOtbkz8jha0hTVU0h
 EQcmBN9XPckVRa+rEV0I+FIbKMLbJNxf/BVibK+AHv+IJ8I7yPhbQrGJJdRet2SE5MU6n6OWxeo
 Py6lm6IqzPUSIQ1QY12vdbgk2Y9ZudBSlq82kPFcnLfy1x5qs3scPk3xd7xbknm3KtH/eZ9TYlk
 CJdLbh1pIgus73B4hQnWjcrtanWXkV6AVbITFZrpuBZSK+Dx02xKtrba/rBeb7FzDyC37Sj3Tst
 zOdTnSjNQGKnsMUwt0DciFqbCbTZ8rZy0eijFHy8s5B3qhE3Kr6QciiaTUnxfpN0ernYHKnlGYP
 gi51JZpeB8nnrIjpI7MY9SMce+Vo7zPed/fmHvD3bqFNKIPzy03vYzED4PCHp1w5lCmGUzPp3Hl
 qBqA+hGDrP6McWbRlJP52jlJsZLyljnGNHUttgsimkQPKiQYx32P7meRTSDrBdx61Fy9iTJGzY9
 9sXIjlwmaBhz7rT5nA1uYZTVK9DPpf5uEHU/06sb7nKrEzkY14qEMgmIvpq5kmlPg+aCPrdxpsW
 WLPRRnSoTzsfM/9nwvJhyCdxTVSDGfxTbdxtB0JU+lybx8qMUOTYHhF8UVl+hk9HD3I681dMWLK
 FhQug4ZPOtyUY1G5tImat5QB0Tv9B7f0G604YRoWCj1PgYRWcmh8=
X-Developer-Key: i=neko@altlinux.org; a=openpgp;
 fpr=A8521532A84898B221F2C19E1AA7A21DB3FDCFE8
X-Endpoint-Received: by B4 Relay for neko@altlinux.org/default with auth_id=966
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add devicetree bindings for the ON Semiconductor LC898217XC and
LC898219XI closed-loop autofocus voice coil motor controllers.

Signed-off-by: Vasiliy Doylov <nekocwd@mainlining.org>
Co-developed-by: Frieder Hannenheim <git@fhannenheim.net>
Signed-off-by: Frieder Hannenheim <git@fhannenheim.net>
Signed-off-by: David Heidelberg <david@ixit.cz>
---
 .../bindings/media/i2c/onnn,lc898217xc.yaml        | 59 ++++++++++++++++++++++
 MAINTAINERS                                        |  7 +++
 2 files changed, 66 insertions(+)

diff --git a/Documentation/devicetree/bindings/media/i2c/onnn,lc898217xc.yaml b/Documentation/devicetree/bindings/media/i2c/onnn,lc898217xc.yaml
new file mode 100644
index 0000000000000..2508f88313bc3
--- /dev/null
+++ b/Documentation/devicetree/bindings/media/i2c/onnn,lc898217xc.yaml
@@ -0,0 +1,59 @@
+# SPDX-License-Identifier: (GPL-2.0-only OR BSD-2-Clause)
+# Copyright 2025 Vasiliy Doylov <nekocwd@mainlining.org>
+%YAML 1.2
+---
+$id: http://devicetree.org/schemas/media/i2c/onnn,lc898217xc.yaml#
+$schema: http://devicetree.org/meta-schemas/core.yaml#
+
+title: ON Semiconductor LC89821x Voice Coil Motor (VCM) Lens
+
+maintainers:
+  - Vasiliy Doylov <nekocwd@mainlining.org>
+  - Frieder Hannenheim <git@fhannenheim.net>
+
+description: |
+  The ON Semiconductor LC898217XC and LC898219XI are closed-loop autofocus
+  voice coil motor (VCM) controllers for camera modules, controlled via an
+  I2C-compatible 2-wire serial interface at clock rates up to 1 MHz.
+
+  Both devices integrate Hall-effect position feedback, an A/D converter,
+  offset and bias D/A converters, a 128-byte calibration EEPROM, and a
+  constant-current coil driver (10-bit 110 mA on LC898217XC, 140 mA with
+  an integrated Hall element and temperature sensor on LC898219XI).
+
+properties:
+  compatible:
+    enum:
+      - onnn,lc898217xc
+      - onnn,lc898219xi
+
+  reg:
+    maxItems: 1
+
+  vdd-supply:
+    description:
+      Regulator providing the VDD supply (2.6 V to 3.3 V) for the controller
+      and voice coil driver.
+
+required:
+  - compatible
+  - reg
+  - vdd-supply
+
+additionalProperties: false
+
+examples:
+  - |
+    i2c {
+        #address-cells = <1>;
+        #size-cells = <0>;
+
+        camera-lens@74 {
+            compatible = "onnn,lc898217xc";
+            reg = <0x74>;
+
+            vdd-supply = <&mt6358_vcamio_reg>;
+        };
+    };
+
+...
diff --git a/MAINTAINERS b/MAINTAINERS
index a6474e59d1e5b..e9ec19b8c49d1 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -21321,6 +21321,13 @@ S:	Supported
 W:	http://www.onsemi.com
 F:	drivers/net/phy/ncn*
 
+ONSEMI LC89821X LENS VOICE COIL DRIVER
+M:	Vasiliy Doylov <nekocwd@mainlining.org>
+M:	Frieder Hannenheim <git@fhannenheim.net>
+L:	linux-media@vger.kernel.org
+S:	Maintained
+F:	Documentation/devicetree/bindings/media/i2c/onnn,lc898217xc.yaml
+
 OP-TEE DRIVER
 M:	Jens Wiklander <jenswi@kernel.org>
 L:	op-tee@lists.trustedfirmware.org (moderated for non-subscribers)

-- 
2.50.1

