From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
Subject: [PATCH 0/5] drm/rockchip: Add RK3126/RK3128 LVDS support
Date: Sun, 06 Dec 2026 04:08:31 +0100
Message-Id: <20261206-rk3128-lvds-v1-0-09543f8e1e9f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAK/RFGsC/yXMTQ5AMBBA4avIrDVpK6pcRSz8DAZBOohE3F2x/
 BbvXcDoCBmy4AKHBzEts4cKA6j7cu5QUOMNWmqjtDTCjZHSVkxHwyKySZyatrSxkuCL1WFL53f
 Li9+8VwPW27uA+34AEG3z6m8AAAA=
X-Change-ID: 20261206-rk3128-lvds-387596fa8510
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
 stable@vger.kernel.org, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <matemolnar88@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796526513; l=2383;
 i=matemolnar88@gmail.com; s=20261206; h=from:subject:message-id;
 bh=LYY8S8Sv0XsFJ+zsBIMuRX4mfXtNPb2c3ugxLN6wsUU=;
 b=tkgxyRoNP8lCXuUHWG2hR2AZvWhDBolKHbzA0ogpeVeYiPwz1SXfQDD3F7aUIvK/a+GplyblI
 U8leuTPedH7CdpIMTsfJckB+Xi/uMjsFkrCal6g0rRzce4kZKtBMfaY
X-Developer-Key: i=matemolnar88@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for matemolnar88@gmail.com/20261206 with auth_id=1759
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This adds LVDS output for the RK3126/RK3128. The LVDS serializer on
these SoCs is part of the shared MIPI/LVDS Inno D-PHY, which is already
supported for DSI, and the remaining setup is a few GRF bits, so the
encoder side is close to the PX30 one.

Patch 1 is a fix for the existing driver and is independent of the
rest: since the panel reference handling changed, rockchip_lvds keeps
overriding the panel bridge funcs while lvds->panel is NULL, so no one
powers the panel up any more. This affects the RK3288 and PX30 panels
too, hence the stable tag.

Patch 3 matters on its own as well: the RK3126 VOP has separate LVDS
output enable and dclk polarity bits, and driving LVDS through the RGB
bits leaves the LVDS dclk non-inverted. The panel then samples on the
wrong edge, which shows up as stray dark pixels at 0x7f/0x80
transitions.

Tested on next-20261201 on a Denver TAQ-10162 tablet (RK3126, 1024x600
LVDS panel, panel-lvds) with Phosh on top: without patch 1 the panel
supply is switched off as unused and the screen stays dark, with it the
picture is clean. The board DTS will follow in a separate series once
the remaining pieces (AXP192 bits, touchscreen) are ready.

I used an AI coding assistant (Claude) to find the panel bridge bug,
draft the patches and commit messages, and run the hardware tests; I
have reviewed and tested every patch myself.

---
Molnár Máté (5):
      drm/rockchip: lvds: Do not override the panel bridge funcs
      dt-bindings: display: rockchip,lvds: Add RK3128 LVDS
      drm/rockchip: vop: Use the RK3126 LVDS output bits for LVDS
      drm/rockchip: lvds: Add RK3128 support
      ARM: dts: rockchip: rk3128: Add LVDS node

 .../bindings/display/rockchip/rockchip,lvds.yaml   |  5 +-
 arch/arm/boot/dts/rockchip/rk3128.dtsi             | 31 +++++++
 drivers/gpu/drm/rockchip/rockchip_drm_vop.c        |  6 ++
 drivers/gpu/drm/rockchip/rockchip_drm_vop.h        |  2 +
 drivers/gpu/drm/rockchip/rockchip_lvds.c           | 99 ++++++++++++++--------
 drivers/gpu/drm/rockchip/rockchip_lvds.h           |  6 ++
 drivers/gpu/drm/rockchip/rockchip_vop_reg.c        |  2 +
 7 files changed, 114 insertions(+), 37 deletions(-)
---
base-commit: d138596e9f822033490b2e577ec2ea64f2aa246c
change-id: 20261206-rk3128-lvds-387596fa8510

Best regards,
--  
Molnár Máté <matemolnar88@gmail.com>

