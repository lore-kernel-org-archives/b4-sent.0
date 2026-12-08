From: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
Subject: [PATCH v2 0/3] Add Rockchip RK3308 VOP and RGB LCDC display
 support
Date: Tue, 08 Dec 2026 11:55:31 +0800
Message-Id: <20261208-b4-rk3308-vop-v2-0-7697e1ae05c0@sakurapi.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALN/F2sC/yWM0Q6CMAxFf4X02SajIBF/xfiwziLTOEiLxITw7
 276eG7uORuYaBSDc7WByhotTikDHSoIo093wXjLDOSoq8l1yC3qs2ncCddpxtCTO/JQC/UtZGd
 WGeLn17tc/2xvfkhYSqQ82Jsgq09hLNPL2yIK+/4FLNCTDYoAAAA=
X-Change-ID: 20261206-b4-rk3308-vop-c9205bf1e294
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796702133; l=1367;
 i=thesnowfield@sakurapi.org; s=20261208; h=from:subject:message-id;
 bh=2A8LYGUYxlY6XlNPrvmX1bcfUAByPdj+DLMHp1xcTKI=;
 b=QRkoijXoFyFwaVqCP5kH4d9Hxw8PYTG9/EEFW94UTeqWjWuXo/cex7pY7Zq4TFBO3KCkGrIki
 FugiUVM6BSYDuWH5ox+PdEq7OFD/xXiLwI3p+za3+2LW1evf1G3EGyS
X-Developer-Key: i=thesnowfield@sakurapi.org; a=ed25519;
 pk=Dqfco+7n8ei1aHjpgdKFE7199peEjAWgpdn1VbeKKCI=
X-Endpoint-Received: by B4 Relay for thesnowfield@sakurapi.org/20261208 with auth_id=1787
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds Video Output Processor (VOP) and internal RGB LCDC display
support for the Rockchip RK3308 SoC:

- Patch 1 adds the "rockchip,rk3308-vop" compatible to the rockchip-vop
  devicetree binding.
- Patch 2 adds RK3308 VOP support to the drm/rockchip VOP driver, reusing
  the shared VOP 2.x (PX30) register and plane definitions.
- Patch 3 adds the display-subsystem, VOP controller, and LCDC RGB pinmux
  nodes to rk3308.dtsi.

Signed-off-by: Chiyuki Akatsuki <thesnowfield@sakurapi.org>
---
Changes in v2:
- Update RK3308 VOP max_output resolution from 1280x800 to 1920x1080
  per Chaoyi Chen's review feedback.
- Link to v1: https://lore.kernel.org/r/20261206-b4-rk3308-vop-v1-0-f686c327e0e7@sakurapi.org

---
Chiyuki Akatsuki (3):
      dt-bindings: display: rockchip-vop: Add RK3308 support
      drm/rockchip: vop: Add support for RK3308
      arm64: dts: rockchip: Add VOP and LCDC pinctrl to RK3308

 .../bindings/display/rockchip/rockchip-vop.yaml    |   1 +
 arch/arm64/boot/dts/rockchip/rk3308.dtsi           | 102 +++++++++++++++++++++
 drivers/gpu/drm/rockchip/rockchip_vop_reg.c        |  40 ++++++++
 3 files changed, 143 insertions(+)
---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-b4-rk3308-vop-c9205bf1e294

Best regards,
--  
Chiyuki Akatsuki <thesnowfield@sakurapi.org>

