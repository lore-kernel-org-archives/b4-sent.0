From: Brad Fitzpatrick <brad@danga.com>
Subject: [PATCH v5 0/3] drm/rockchip: vop2 endpoint ids and NanoPi R3S HDMI
Date: Wed, 30 Dec 2026 16:14:59 +0000
Message-Id: <20261230-bradfitz-vop2-endpoint-interface-id-v5-0-b5e00755bbb9@danga.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAMuNWsC/53OPW4DIRAF4KtY1MFiWFhIqtwjcsHPEBMpywo2y
 Im1dzfYzcqVnWKKJz19b86kYI5YyNvuTDLWWGKaWpAvO+KOZvpEGn3LhDM+AueK2mx8iMsfrWn
 mFCc/pzgttB3mYFzvUwZaeG61kkqRJs0ZQzxdVz4Ot1x+7Be6pdO9cYxlSfn3+kaF3ntusQJlF
 HXgkiFAAPXu2/Nm79I36YuV/8PkzZSWobbBKAdwbw5bUz9mDs1UAFoZYdkw6ntTbM3Xx0zRzFF
 De9R7K+SwNdd1vQCEZJNw5AEAAA==
X-Change-ID: 20261227-bradfitz-vop2-endpoint-interface-id-0184d2b87577
To: devicetree@vger.kernel.org, Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Shawn Lin <shawn.lin@rock-chips.com>, dri-devel@lists.freedesktop.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 Brad Fitzpatrick <brad@danga.com>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798647300; l=3158;
 i=brad@danga.com; s=20261011; h=from:subject:message-id;
 bh=ZJySYPT3Y/dbGwy8Tamc0sJA5JBOCwA15CfrlTh6FrY=;
 b=dkHA6FC+hiPDKRoXvmLPiw5vK8oaGVBcWZwHmcZROtzQpzoAGfggFx1XdPSiAMceM09dqjP1K
 3zFjgYMnwURBMtPBQL0bPIWXh68nidKIEPcHdQACL+QqTxgwglYiNEV
X-Developer-Key: i=brad@danga.com; a=ed25519;
 pk=RL25YdOUenVJzQaiZDrw/Aqu9ZEwUQBon30yMHGsIKY=
X-Endpoint-Received: by B4 Relay for brad@danga.com/20261011 with auth_id=2018
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two related pieces from bringing up HDMI on a NanoPi R3S (RK3566),
whose board dts ships the port disabled with no endpoints.

Patch 1 makes the vop2 binding require the output interface id on
video port endpoints, so an accidentally miswritten zero reg fails
dtbs_check at build time. (Which is what bit me while trying to write
an overlay until I wrote patch 2 in the series, leading to mysterious
port mux timeouts that look like a VOP2 timing bug.)

Patch 2 adds a new NanoPi R3S-LTS board dts, because the
original R3S has no HDMI port at all: only the LTS revision does,
per FriendlyELEC's own revision comparison. The shared dts is left
untouched. HDMI video and audio from the LTS wiring are verified on
hardware.

To: devicetree@vger.kernel.org
Cc: Shawn Lin <shawn.lin@rock-chips.com>
To: Sandy Huang <hjc@rock-chips.com>
To: Heiko Stübner <heiko@sntech.de>
To: Andy Yan <andyshrk@163.com>
To: Chaoyi Chen <chaoyi.chen@rock-chips.com>
To: Damon Ding <damon.ding@rock-chips.com>
To: David Airlie <airlied@gmail.com>
To: Simona Vetter <simona@ffwll.ch>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>
To: Maxime Ripard <mripard@kernel.org>
To: Thomas Zimmermann <tzimmermann@suse.de>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: devicetree@vger.kernel.org
Cc: dri-devel@lists.freedesktop.org
Cc: linux-rockchip@lists.infradead.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: Shawn Lin <shawn.lin@rock-chips.com>
Changes in v2:
- Reworked the NanoPi R3S HDMI patch into a new NanoPi R3S-LTS board
  dts, after review pointed out that the original R3S has no HDMI
  port: only the LTS revision does, per FriendlyELEC's own revision
  comparison. The shared rk3566-nanopi-r3s dts is now untouched.
- Added a rockchip.yaml compatible entry for the LTS board.

Changes in v3:
- Dropped the verbose explanation of incorrect endpoint reg values
  from the vop2 binding description, per review.

Changes in v4:
- Restored the Signed-off-by dropped from patch 1 during the v3
  rework.
- Carried Krzysztof's Acked-by for the rockchip.yaml patch.

Changes in v5:
- Reworded the endpoint reg description to describe the VOP2-side
  hardware port, and dropped the dtbs_check verification note from
  the schema patch's commit message, per review.

Signed-off-by: Brad Fitzpatrick <brad@danga.com>
---
Brad Fitzpatrick (3):
      dt-bindings: display: vop2: require the output interface id in port endpoints
      dt-bindings: arm: rockchip: add NanoPi R3S-LTS board
      arm64: dts: rockchip: add NanoPi R3S-LTS board

 .../devicetree/bindings/arm/rockchip.yaml          |  5 ++
 .../bindings/display/rockchip/rockchip-vop2.yaml   | 13 +++++
 arch/arm64/boot/dts/rockchip/Makefile              |  1 +
 .../boot/dts/rockchip/rk3566-nanopi-r3s-lts.dts    | 66 ++++++++++++++++++++++
 4 files changed, 85 insertions(+)
---
base-commit: 4dce97c6c265544342e716e62fd24bbb232590c5
change-id: 20261227-bradfitz-vop2-endpoint-interface-id-0184d2b87577

Best regards,
--  
Brad Fitzpatrick <brad@danga.com>

