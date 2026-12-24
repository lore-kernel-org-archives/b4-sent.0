From: Aaron Kling <webgeek1234@gmail.com>
Date: Thu, 24 Dec 2026 02:47:18 -0600
Subject: [PATCH 1/5] dt-bindings: display: himax,hx83112a: Add Retroid
 Pocket Duo Lite top panel
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-duolite-top-panel-v1-1-a06d7cbf8022@gmail.com>
References: <20261224-duolite-top-panel-v1-0-a06d7cbf8022@gmail.com>
In-Reply-To: <20261224-duolite-top-panel-v1-0-a06d7cbf8022@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Luca Weiss <luca.weiss@fairphone.com>
Cc: dri-devel@lists.freedesktop.org, devicetree@vger.kernel.org, 
 Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798102059; l=1400;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=mRLLgh1uzUTsPojOKkszf2s0drB2hvGBLOtCYslYE/c=;
 b=6+S4FNIo28kPoYJrTg92+NhSqJy37LCmqHxxM7PIxxeCZoKHALP6ZdSS+AVFdZRYUZ95gpmxy
 WiY1GAtUvTSCJRGXlqRy+7uwmu0fTnlzHv5A/r60asEByEC7Vbgd6Bi
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The hx83112a is a display driver integrated circuit, a common chip used
for various panels. One such panel is used in the Retroid Pocket Duo
Lite.

This panel lists six different regulators on downstream. Add the three
extra regulators as optional. The panel is rotation 270 degrees to
natural, so also add rotation as an allowed property.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 .../devicetree/bindings/display/panel/himax,hx83112a.yaml     | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/Documentation/devicetree/bindings/display/panel/himax,hx83112a.yaml b/Documentation/devicetree/bindings/display/panel/himax,hx83112a.yaml
index 008a94608c424..9036dadd7f64f 100644
--- a/Documentation/devicetree/bindings/display/panel/himax,hx83112a.yaml
+++ b/Documentation/devicetree/bindings/display/panel/himax,hx83112a.yaml
@@ -18,8 +18,11 @@ allOf:
 
 properties:
   compatible:
-    contains:
-      const: djn,9a-3r063-1102b
+    oneOf:
+      - const: djn,9a-3r063-1102b
+      - items:
+          - const: retroidpocket,duolite-panel-top
+          - const: himax,hx83112a
 
   reg:
     maxItems: 1
@@ -33,6 +36,10 @@ properties:
   vsp-supply:
     description: Negative source voltage rail
 
+  vci-supply: true
+  vdd-supply: true
+  vddio-supply: true
+
 required:
   - compatible
   - reg

-- 
2.56.1

