From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
Date: Sun, 06 Dec 2026 04:08:33 +0100
Subject: [PATCH 2/5] dt-bindings: display: rockchip,lvds: Add RK3128 LVDS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261206-rk3128-lvds-v1-2-09543f8e1e9f@gmail.com>
References: <20261206-rk3128-lvds-v1-0-09543f8e1e9f@gmail.com>
In-Reply-To: <20261206-rk3128-lvds-v1-0-09543f8e1e9f@gmail.com>
To: Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: dri-devel@lists.freedesktop.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 Albert Esteve <aesteve@redhat.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796526513; l=1183;
 i=matemolnar88@gmail.com; s=20261206; h=from:subject:message-id;
 bh=q+jsdtQAJtiN7twADWxyjbS+vKUNTe7+uVFK2KJeCZM=;
 b=+DelCPyvdgisHHkjvYkoopNigcBxWqBHO3CUNkiv9w1I0JJvvkO/f6nz8veLLF80G1TxCD4sm
 RCWyy7G0ioOBrkkjHCzjAe2lWfb3YnD2ZS1x+YtTb0WkCh/KJcC3sz3
X-Developer-Key: i=matemolnar88@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for matemolnar88@gmail.com/20261206 with auth_id=1759
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RK3126/RK3128 LVDS transmitter is the shared MIPI/LVDS Inno D-PHY,
configured through the GRF, the same as on PX30. It has no register
block, clock or supplies of its own, so describe it like PX30.

Signed-off-by: Molnár Máté <matemolnar88@gmail.com>
---
 .../devicetree/bindings/display/rockchip/rockchip,lvds.yaml          | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/Documentation/devicetree/bindings/display/rockchip/rockchip,lvds.yaml b/Documentation/devicetree/bindings/display/rockchip/rockchip,lvds.yaml
index 03b002a05..249a7402f 100644
--- a/Documentation/devicetree/bindings/display/rockchip/rockchip,lvds.yaml
+++ b/Documentation/devicetree/bindings/display/rockchip/rockchip,lvds.yaml
@@ -14,6 +14,7 @@ properties:
   compatible:
     enum:
       - rockchip,px30-lvds
+      - rockchip,rk3128-lvds
       - rockchip,rk3288-lvds
 
   reg:
@@ -87,7 +88,9 @@ allOf:
       properties:
         compatible:
           contains:
-            const: rockchip,px30-lvds
+            enum:
+              - rockchip,px30-lvds
+              - rockchip,rk3128-lvds
 
     then:
       properties:

-- 
2.43.0

