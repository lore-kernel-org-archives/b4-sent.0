From: Rajan Yadav <rajanyadav0307@gmail.com>
Date: Tue, 15 Dec 2026 00:57:53 -0600
Subject: [PATCH v3 2/3] usb: musb: sunxi: Clear the PHY_ON flag in
 sunxi_musb_exit()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-musb-sunxi-unbind-v3-2-b3c338e97f5f@gmail.com>
References: <20261215-musb-sunxi-unbind-v3-0-b3c338e97f5f@gmail.com>
In-Reply-To: <20261215-musb-sunxi-unbind-v3-0-b3c338e97f5f@gmail.com>
To: Bin Liu <b-liu@ti.com>, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: regressions@lists.linux.dev, Zijun Hu <zijun.hu@oss.qualcomm.com>, 
 Chanwoo Choi <cw00.choi@samsung.com>, Maxime Ripard <mripard@kernel.org>, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Rajan Yadav <rajanyadav0307@gmail.com>, Hans de Goede <hansg@kernel.org>, 
 stable@vger.kernel.org, Sashiko <sashiko-bot@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797317872; l=2553;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=GENd+J7L8TkYOrjHCOQNDfS9JAYucBtHQfw9FxPEviw=;
 b=U/rtDCumfSqjMbu7vwCCfbM2d4uFYRf22HOFg5DBAkRo9WAHz4XXEurVw7Dz1wOgu9lt5nLbf
 hVNJwZS1A8/DWqja21DQjWPFTKbge3Yo74DgSPIe6qgvceK1kjP2lmp
X-Developer-Key: i=rajanyadav0307@gmail.com; a=ed25519;
 pk=4ZPeiP5qrv2b44q/Obxi2koUS70Q6npbttJnpUoTlgg=
X-Endpoint-Received: by B4 Relay for rajanyadav0307@gmail.com/20261103 with auth_id=1391
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the musb-hdrc child is unbound while the PHY is powered on (host
mode), and bound again when the port is no longer in host mode (VBUS
off), the PHY's power count drops below the required value. When the
glue is the PHY's only user, the count goes to -1 and host mode never
powers the PHY on again. phy_power_off() does not warn about this.

glue->flags belongs to the parent device, so it survives a child
unbind. sunxi_musb_exit() powers the PHY off, but leaves
SUNXI_MUSB_FL_PHY_ON set. After the rebind, sunxi_musb_work() trusts
the stale flag and calls phy_power_off() a second time.

Use test_and_clear_bit() in sunxi_musb_exit(), so the flag matches the
PHY again.

Tested on a KickPi K5C with v7.4-rc7 and KASAN, with the whole series
applied (without the next patch the child cannot be bound again). Test
DT: USB-C port in OTG mode with a dummy VBUS regulator, Gadget Zero,
host mode switched through sysfs, 3 unbind/bind cycles. Without the
fix, the PHY power count went negative and the PHY stayed off in host
mode after a rebind. With the fix, the count never went negative and
the PHY was on after every host switch. With EHCI0/OHCI0 also enabled
in the test DT (PHY 0 shared), the PHY was switched off while they used
it without the fix, and stayed on with it. Not tested: the ID pin, real
VBUS, a real board that shares PHY 0.

Fixes: 744543c599c4 ("usb: musb: sunxi: Add support for the Allwinner sunxi musb controller")
Cc: stable@vger.kernel.org
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/sashiko-outbox-269121@kernel.org/
Signed-off-by: Rajan Yadav <rajanyadav0307@gmail.com>
---
Changes in v3:
- New patch, for the issue Sashiko reported on v2.

I used Claude Code (Anthropic, Opus 5.5) on this patch.
Sashiko found the issue and suggested test_and_clear_bit().
Claude traced the code, made the change, and wrote and ran the tests
on my K5C. I reviewed the code.
---
 drivers/usb/musb/sunxi.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/usb/musb/sunxi.c b/drivers/usb/musb/sunxi.c
index 285bb7d510a7..c36e6a69f18f 100644
--- a/drivers/usb/musb/sunxi.c
+++ b/drivers/usb/musb/sunxi.c
@@ -281,7 +281,7 @@ static int sunxi_musb_exit(struct musb *musb)
 	pm_runtime_put(musb->controller);
 
 	cancel_work_sync(&glue->work);
-	if (test_bit(SUNXI_MUSB_FL_PHY_ON, &glue->flags))
+	if (test_and_clear_bit(SUNXI_MUSB_FL_PHY_ON, &glue->flags))
 		phy_power_off(glue->phy);
 
 	phy_exit(glue->phy);

-- 
2.34.1

