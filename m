From: Cunhao Lu <1579567540@qq.com>
Subject: [PATCH v2 0/2] thermal: rockchip: Add RK3572 support
Date: Thu, 03 Dec 2026 15:10:25 +0800
Message-Id: <20261203-add-board-ok3572-c-thermal-v2-0-2f1032e09890@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOEVEWsC/22NQQ6CMBAAv2L27Jp2EWw8+Q/DobSLVIVKi0RD+
 LsFrh4nmcxMEDk4jnDeTRB4dNH5LgHtd2Aa3d0YnU0MJKiQJDLU1mLldbDoH1l+IjQ4NBxa/US
 lzDGTXBeKckiBV+Dafdb4tdw4vqs7m2EpLkbj4uDDd72PcvG2kSD6NxolChSVqK3KdTrxpe8Px
 rdQzvP8A8W10bzLAAAA
X-Change-ID: 20261203-add-board-ok3572-c-thermal-88c431ef6825
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796281917; l=2021;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=VBMJ+YEYjBw7LWzvCQ4gIDKOy8Cp3u880e/WxZwWl54=;
 b=PHI8KcOFsmT4vmmLDg75h/Dzwjl0cnDnEQy8c23mUfgXNCp1r+ZBubxWxwOT9o0j7SkUV+T3z
 oAv9mvXE2DgBpTw7lR7b1xdm8/EM1UPoT2QJJ+hbvBSQ+V0dT9ER3/H
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is one of the subsystem submissions for RK3572 support.

This series documents the RK3572 TSADC compatible and enables temperature
monitoring for its five sensor channels.

The RK3572 SoC has eight CPU cores: two Cortex-A73 cores and six
Cortex-A53 cores. It also integrates an Arm Mali-G310V2 MC1 GPU.
The OK3572-C board provides two Gigabit Ethernet ports, three USB3 Type-A
ports, a Type-C dual-role port, eMMC, microSD, and UART.

Testing was performed with Debian 13 minimal and Linux 7.3 on the
OK3572-C with the FET3572-C module.

Some files in this series are derived from the Forlinx OK3572-C BSP
Alpha1. Thanks to Forlinx for their support.
Thanks also to Rockchip's David Wu, Elaine Zhang, Finley Xiao, Frank
Wang, William Wu, and Ye Zhang for providing the driver source files.

Raw dmesg: see the v1 cover letter.

To: "Rafael J. Wysocki" <rafael@kernel.org>
To: Daniel Lezcano <daniel.lezcano@kernel.org>
To: Zhang Rui <rui.zhang@intel.com>
To: Lukasz Luba <lukasz.luba@arm.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Heiko Stuebner <heiko@sntech.de>
Cc: linux-pm@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-rockchip@lists.infradead.org

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
Changes in v2:
- Split the original RK3572 support series by subsystem.
- Link to v1:
  https://patch.msgid.link/20261022-add-board-ok3572-c-v1-0-0b0fd85a31ee@qq.com

---
Cunhao Lu (2):
      dt-bindings: thermal: rockchip: Add RK3572
      thermal: rockchip: Add RK3572 support

 .../bindings/thermal/rockchip-thermal.yaml         |  2 ++
 drivers/thermal/rockchip_thermal.c                 | 28 ++++++++++++++++++++++
 2 files changed, 30 insertions(+)
---
base-commit: 52424a7805a05286743a5e9cb2dfe6548480b4af
change-id: 20261203-add-board-ok3572-c-thermal-88c431ef6825

Best regards,
--  
Cunhao Lu <1579567540@qq.com>

