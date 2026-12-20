From: Cunhao Lu <1579567540@qq.com>
Subject: [PATCH v2 0/2] gpio: rockchip: Add RK3572 support
Date: Sun, 20 Dec 2026 03:45:09 +0000
Message-Id: <20261220-add-board-ok3572-c-gpio-2-v2-0-7a10394f32d8@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqDMBBA4avIrB0wozXFq0gX+Rl1LBhJ2iKId
 zfa5bd4b4fEUThBV+wQ+SdJwpJBZQFuMsvIKD4bqKJWkXqi8R5tMNFjeNcPTehwXCUgYWPJDrr
 WShuC3K+RB9nud//6O33tzO5zDeE4TiXb2599AAAA
X-Change-ID: 20261218-add-board-ok3572-c-gpio-2-4b2bf73717a2
To: Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: Ye Zhang <ye.zhang@rock-chips.com>, linux-gpio@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797738406; l=1931;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=6DMv3Mkkv8s+pzN3yUCw7bl4W0SlPZi3RemDkhAVM2Q=;
 b=pLb/3MNG1hfzdJsL6IfOyp2lhtsh320FkWAR14ncvanMNE2xtSglpHSEHSF47O3/vwmczyU0L
 MMx/Y3AGQxyDbNPNDdyGGBFuC7deqsJ68n/a/vW4J6jO9ng4CcEQViO
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is one of the subsystem submissions for RK3572 support.

This series adds support for the GPIO V2.7 controller on RK3572.
It uses the hardware version ID to select the debounce divider
calculation and supports interrupts routed to the primary IRQ
(group 0).

The GPIO binding [1] is in gpio/for-next. The RK3572 pinctrl
driver [2] is in the pinctrl tree.

GPIO testing was performed on the OK3572-C with Linux 7.4-rc7.

Passed functionality:

- All five GPIO banks probe successfully.
- GPIO0_B4 generates interrupts on both edges through the primary IRQ.

Parts of this series are derived from the Forlinx OK3572-C BSP Alpha1.
Thanks to Forlinx for their support.

Thanks also to Rockchip's David Wu, Elaine Zhang, Finley Xiao, Frank
Wang, William Wu, and Ye Zhang for providing the driver source files.

[1] https://lore.kernel.org/all/20261203-add-board-ok3572-c-gpio-v2-1-8198accf4fe8@qq.com/
[2] https://lore.kernel.org/all/20261022-add-board-ok3572-c-v1-8-0b0fd85a31ee@qq.com/

---
Changes in v2:
- Split GPIO support out of the original RK3572 series and move
  the shared bank structure change to a separate patch.
- Drop firmware queries and multiple parent IRQ support.
- Select the debounce calculation by hardware version ID and use
  64-bit division for the maximum interval.
- Link to v1:
  https://patch.msgid.link/20261022-add-board-ok3572-c-v1-0-0b0fd85a31ee@qq.com

---
Raw dmesg: see the v1 cover letter.

---
Cunhao Lu (2):
      pinctrl: rockchip: Add GPIO version ID to bank data
      gpio: rockchip: Add RK3572 support

 drivers/gpio/gpio-rockchip.c       | 24 +++++++++++++++++-------
 drivers/pinctrl/pinctrl-rockchip.h |  2 ++
 2 files changed, 19 insertions(+), 7 deletions(-)
---
base-commit: 7744d7b5ca3e2db8d51101af766cf5dcffb75028
change-id: 20261218-add-board-ok3572-c-gpio-2-4b2bf73717a2

Best regards,
--  
Cunhao Lu <1579567540@qq.com>

