From: Brad Fitzpatrick <brad@danga.com>
Subject: [PATCH 0/2] drm/rockchip: vop2 endpoint ids and NanoPi R3S HDMI
Date: Sun, 27 Dec 2026 15:29:50 +0000
Message-Id: <20261227-bradfitz-vop2-endpoint-interface-id-v1-0-e8f250e11f17@danga.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAO4uMWsC/yWNywrCMBBFf6XM2oFmsKb4K+Iij4mOiyQksYil/
 95UF3dx4HLOCpWLcIXrsELhRaqk2EGdBnBPEx+M4jsDjXRRRBptMT5I++KSMiFHn5PEhn1cgnH
 HH0c1nz3ZWU9aQzflwkE+v8rt/uf6ti927VDDtu0fm9mShwAAAA==
X-Change-ID: 20261227-bradfitz-vop2-endpoint-interface-id-0184d2b87577
To: devicetree@vger.kernel.org, Sandy Huang <hjc@rock-chips.com>, 
 =?utf-8?q?Heiko_St=C3=BCbner?= <heiko@sntech.de>, 
 Andy Yan <andyshrk@163.com>, Chaoyi Chen <chaoyi.chen@rock-chips.com>, 
 Damon Ding <damon.ding@rock-chips.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, devicetree@vger.kernel.org
Cc: Shawn Lin <shawn.lin@rock-chips.com>, dri-devel@lists.freedesktop.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 Shawn Lin <shawn.lin@rock-chips.com>, Brad Fitzpatrick <brad@danga.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798385390; l=1265;
 i=brad@danga.com; s=20261011; h=from:subject:message-id;
 bh=bUbgwuxJj1C9n/2N+OwGJXgWq5oiIA6yEbng5FGv0cY=;
 b=yANmMjeTtujm1bfdZp2bqkN6OpgmO1+OwmFjOFMwkWDUncOKMGx64v3oTPgv0DxBAC9R342tl
 L6FX4sntfPJBZqIplNz5BBrwmMuO7psSxtj51i1b+dJ1NkOc7UGEu2B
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

Patch 2 wires the R3S's HDMI output. My little SBC's HDMI video and
audio work on my TV now, both running current Linux master (after the
7.5 merge window opened, and on 6.18 with the in-tree dts)

Signed-off-by: Brad Fitzpatrick <brad@danga.com>
---
Brad Fitzpatrick (2):
      dt-bindings: display: vop2: require the output interface id in port endpoints
      arm64: dts: rockchip: enable HDMI on rk3566-nanopi-r3s

 .../bindings/display/rockchip/rockchip-vop2.yaml   | 18 +++++++++
 arch/arm64/boot/dts/rockchip/rk3566-nanopi-r3s.dts | 44 ++++++++++++++++++++++
 2 files changed, 62 insertions(+)
---
base-commit: 4dce97c6c265544342e716e62fd24bbb232590c5
change-id: 20261227-bradfitz-vop2-endpoint-interface-id-0184d2b87577

Best regards,
--  
Brad Fitzpatrick <brad@danga.com>

