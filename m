From: Cunhao Lu <1579567540@qq.com>
Date: Sun, 20 Dec 2026 03:45:10 +0000
Subject: [PATCH v2 1/2] pinctrl: rockchip: Add GPIO version ID to bank data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-add-board-ok3572-c-gpio-2-v2-1-7a10394f32d8@qq.com>
References: <20261220-add-board-ok3572-c-gpio-2-v2-0-7a10394f32d8@qq.com>
In-Reply-To: <20261220-add-board-ok3572-c-gpio-2-v2-0-7a10394f32d8@qq.com>
To: Bartosz Golaszewski <brgl@kernel.org>, 
 Linus Walleij <linusw@kernel.org>, Heiko Stuebner <heiko@sntech.de>
Cc: Ye Zhang <ye.zhang@rock-chips.com>, linux-gpio@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797738406; l=1120;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=V+Y3cPdgiR995LxNYutm9x9v5Muu7OEbnFmoPzv2Yms=;
 b=oGKbONECRod2pnLnGmxr3133TueuK1mWguRQVKuom9SxNbpnvOnyylZ06gtb3M74bMaAsfQW/
 pP+A/AVOvsBD48Ptq6dEU3YnGVtlv7vpgzzV3JMDRnVfcHzDdRKv5vO
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

GPIO revisions that share a register layout can use different
debounce clock rates. Keep the version ID separate from gpio_type.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
 drivers/pinctrl/pinctrl-rockchip.h | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/pinctrl/pinctrl-rockchip.h b/drivers/pinctrl/pinctrl-rockchip.h
index 950097699643..13abfd338c7b 100644
--- a/drivers/pinctrl/pinctrl-rockchip.h
+++ b/drivers/pinctrl/pinctrl-rockchip.h
@@ -317,6 +317,7 @@ struct rockchip_drv {
  * @gpio_chip: gpiolib chip
  * @grange: gpio range
  * @slock: spinlock for the gpio bank
+ * @version_id: raw GPIO hardware version ID
  * @toggle_edge_mode: bit mask to toggle (falling/rising) edge mode
  * @recalced_mask: bit mask to indicate a need to recalulate the mask
  * @route_mask: bits describing the routing pins of per bank
@@ -348,6 +349,7 @@ struct rockchip_pin_bank {
 	raw_spinlock_t			slock;
 	const struct rockchip_gpio_regs	*gpio_regs;
 	u32				gpio_type;
+	u32				version_id;
 	u32				toggle_edge_mode;
 	u32				recalced_mask;
 	u32				route_mask;

-- 
2.53.0

