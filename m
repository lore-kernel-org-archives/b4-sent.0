From: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
Date: Tue, 08 Dec 2026 11:55:32 +0800
Subject: [PATCH v2 1/3] dt-bindings: display: rockchip-vop: Add RK3308
 support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-b4-rk3308-vop-v2-1-7697e1ae05c0@sakurapi.org>
References: <20261208-b4-rk3308-vop-v2-0-7697e1ae05c0@sakurapi.org>
In-Reply-To: <20261208-b4-rk3308-vop-v2-0-7697e1ae05c0@sakurapi.org>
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
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Chiyuki Akatsuki <thesnowfield@sakurapi.org>, 
 Yuanpai Zhang <ssp97@sakurapi.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796702133; l=963;
 i=thesnowfield@sakurapi.org; s=20261208; h=from:subject:message-id;
 bh=hxkM/41UJoyU3KuKN6gqm0+4wSy07qL9xoiEFC/dpWQ=;
 b=JI2hYMaQo47LpWjeC55eFMutQV/KaX/V5bsIjX5vm5aIkGj+wZHRz5iLL8NBPCWRdXuc5D4q7
 CI+Egv1uBCfB4aZxnQa6Uql51rk7qZgiR0NnNkfFdKGW0fRPmQSzOcQ
X-Developer-Key: i=thesnowfield@sakurapi.org; a=ed25519;
 pk=Dqfco+7n8ei1aHjpgdKFE7199peEjAWgpdn1VbeKKCI=
X-Endpoint-Received: by B4 Relay for thesnowfield@sakurapi.org/20261208 with auth_id=1787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the compatible string for the Rockchip RK3308 Video Output
Processor (VOP).

Co-developed-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Yuanpai Zhang <ssp97@sakurapi.org>
Signed-off-by: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
---
 Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml | 1 +
 1 file changed, 1 insertion(+)

diff --git a/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml b/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml
index fdf4b1109..5dab85fc8 100644
--- a/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml
+++ b/Documentation/devicetree/bindings/display/rockchip/rockchip-vop.yaml
@@ -26,6 +26,7 @@ properties:
       - rockchip,rk3188-vop
       - rockchip,rk3228-vop
       - rockchip,rk3288-vop
+      - rockchip,rk3308-vop
       - rockchip,rk3328-vop
       - rockchip,rk3366-vop
       - rockchip,rk3368-vop

-- 
2.20.1

