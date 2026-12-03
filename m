From: Cunhao Lu <1579567540@qq.com>
Date: Thu, 03 Dec 2026 10:32:48 +0800
Subject: [PATCH v2] dt-bindings: gpio: rockchip: Add RK3572 GPIO banks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-add-board-ok3572-c-gpio-v2-1-8198accf4fe8@qq.com>
X-B4-Tracking: v=1; b=H4sIAM/UEGsC/22Nyw6CMBBFf4XM2jF9yENX/odhUdoBRiOFFomG8
 O+CbF2e5N5zZogUmCJckhkCTRzZdyuoQwK2NV1DyG5lUEJlUgmNxjmsvAkO/UOnuUKLTc8edVG
 bc2Gy3KYnWN99oJrfP/Ot3Dm+qjvZcdNti5bj6MPnl57kttsrQql/lUmiQFGJ2hWp0ZLoOgxH6
 59QLsvyBR6imfDIAAAA
X-Change-ID: 20261203-add-board-ok3572-c-gpio-38fa98a67c54
To: Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: linux-gpio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796265169; l=2280;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=6midFJjSlceXCFehbqvssi4apJ/3PX8VD3BXe+emOhY=;
 b=I9ulbzh5sZUGPSyN+rSE9mBI6Alv+10i69OcMCtHK8/FI9QlQwrNLIK5MHhfgvvI5FKU2I8Fd
 6Pph6m67UgyAoRRm5wmOfFbuRTWpok1AoTth9uidmQtDOc9dbffzyWI
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

RK3572 GPIO banks have four parent interrupts and a separate debounce
clock.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
Reviewed-by: Rob Herring (Arm) <robh@kernel.org>
Reviewed-by: Linus Walleij <linusw@kernel.org>
---
This is one of the subsystem submissions for RK3572 support.

The Rockchip pinctrl driver in linux-next already matches
rockchip,rk3572-gpio-bank, which is absent from the GPIO binding. This
patch documents the compatible and describes the four parent interrupts
and separate debounce clock.
---
Changes in v2:
- Split the original RK3572 support series.
- Link to v1:
  https://patch.msgid.link/20261022-add-board-ok3572-c-v1-0-0b0fd85a31ee@qq.com
---
 .../bindings/gpio/rockchip,gpio-bank.yaml          | 24 +++++++++++++++++++++-
 1 file changed, 23 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/gpio/rockchip,gpio-bank.yaml b/Documentation/devicetree/bindings/gpio/rockchip,gpio-bank.yaml
index 774e9c7de606..8655854ac0a3 100644
--- a/Documentation/devicetree/bindings/gpio/rockchip,gpio-bank.yaml
+++ b/Documentation/devicetree/bindings/gpio/rockchip,gpio-bank.yaml
@@ -14,12 +14,14 @@ properties:
     enum:
       - rockchip,gpio-bank
       - rockchip,rk3188-gpio-bank0
+      - rockchip,rk3572-gpio-bank
 
   reg:
     maxItems: 1
 
   interrupts:
-    maxItems: 1
+    minItems: 1
+    maxItems: 4
 
   clocks:
     minItems: 1
@@ -51,6 +53,26 @@ properties:
       of this bank, on SoCs such as the RV1106 where each GPIO bank has
       its own IOC block.
 
+allOf:
+  - if:
+      properties:
+        compatible:
+          const: rockchip,rk3572-gpio-bank
+    then:
+      properties:
+        interrupts:
+          items:
+            - description: GPIO group 0
+            - description: GPIO group 1
+            - description: GPIO group 2
+            - description: GPIO group 3
+        clocks:
+          minItems: 2
+    else:
+      properties:
+        interrupts:
+          maxItems: 1
+
 patternProperties:
   "^.+-hog(-[0-9]+)?$":
     type: object

---
base-commit: 0e320f0c98b38bcea61b4ccda1bb1d929342b8f7
change-id: 20261203-add-board-ok3572-c-gpio-38fa98a67c54

Best regards,
--  
Cunhao Lu <1579567540@qq.com>

