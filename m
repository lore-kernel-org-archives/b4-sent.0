From: Rajan Yadav <rajanyadav0307@gmail.com>
Date: Tue, 15 Dec 2026 00:57:54 -0600
Subject: [PATCH v3 3/3] usb: musb: sunxi: Unregister the extcon notifier in
 sunxi_musb_exit()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-musb-sunxi-unbind-v3-3-b3c338e97f5f@gmail.com>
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
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797317872; l=3749;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=7a5w3xla9/fRG3hzkaGrJlLikxHDbrFvw4+8SrQl+gs=;
 b=kDd/2NmjyfIQjUtHeeiUtSpzRsIQWTgcCIyiVsKs5CrpjTT4lq3Clf1XlqrTioebCyNSKmjdd
 BAZeoWytL4YBI8ZAbnECcTWUq3rwLMiQ//kAEetXtRCqyQwqN1NHgOC
X-Developer-Key: i=rajanyadav0307@gmail.com; a=ed25519;
 pk=4ZPeiP5qrv2b44q/Obxi2koUS70Q6npbttJnpUoTlgg=
X-Endpoint-Received: by B4 Relay for rajanyadav0307@gmail.com/20261103 with auth_id=1391
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Binding the musb-hdrc child again after an unbind fails (v7.4-rc1,
KickPi K5C):

  notifier callback sunxi_musb_host_notifier already registered
  musb-hdrc musb-hdrc.1.auto: error -EEXIST: musb_init_controller failed

sunxi_musb_init() runs on every child bind, but it registers the extcon
notifier with devm on the glue device, so the notifier is never
unregistered when the child unbinds. While it stays registered, an event
can also queue glue->work after sunxi_musb_exit() has cancelled it.

Unregister the notifier in sunxi_musb_exit() and on the init error path,
before cancel_work_sync(). The error path also cancels the work, because
an event before a failing phy_init() can queue it, and glue may be freed
before it runs.

Tested with KASAN on the K5C, on top of the generic PHY fix earlier in
this series: three child unbind/bind cycles, no warning and no report.
With a test-only hook that forces the error path, KASAN reports a
use-after-free in sunxi_musb_work without the cancel, and nothing with
it. This patch was not tested without the generic PHY fix.

Fixes: bb1d1ce8c74e ("usb: musb: sunxi: Uses the resource-managed extcon API when registering extcon notifier")
Cc: stable@vger.kernel.org
Signed-off-by: Rajan Yadav <rajanyadav0307@gmail.com>
---
Changes in v3:
- No code changes. One context line in sunxi_musb_exit() differs,
  because the new patch 2 changes test_bit() to test_and_clear_bit()
  there.
- The test paragraph names the generic PHY fix, which is no longer the
  previous patch.

Changes in v2:
- Cancel glue->work on the sunxi_musb_init() error path too (Sashiko).
- Reworded the comment in sunxi_musb_exit().
- Rewrote the message and moved the AI note here.

I used Claude Code (Anthropic, Opus 5.5) on this patch.
It found the cause, wrote the fix and the tests, and ran the
error-path test on my K5C. I reviewed the code.
---
 drivers/usb/musb/sunxi.c | 22 ++++++++++++++++++----
 1 file changed, 18 insertions(+), 4 deletions(-)

diff --git a/drivers/usb/musb/sunxi.c b/drivers/usb/musb/sunxi.c
index c36e6a69f18f..0eae788934ea 100644
--- a/drivers/usb/musb/sunxi.c
+++ b/drivers/usb/musb/sunxi.c
@@ -246,15 +246,19 @@ static int sunxi_musb_init(struct musb *musb)
 
 	writeb(SUNXI_MUSB_VEND0_PIO_MODE, musb->mregs + SUNXI_MUSB_VEND0);
 
-	/* Register notifier before calling phy_init() */
-	ret = devm_extcon_register_notifier(glue->dev, glue->extcon,
-					EXTCON_USB_HOST, &glue->host_nb);
+	/*
+	 * Register notifier before calling phy_init(). It is unregistered in
+	 * sunxi_musb_exit(), as this runs again each time the musb-hdrc child
+	 * is bound.
+	 */
+	ret = extcon_register_notifier(glue->extcon, EXTCON_USB_HOST,
+				       &glue->host_nb);
 	if (ret)
 		goto error_reset_assert;
 
 	ret = phy_init(glue->phy);
 	if (ret)
-		goto error_reset_assert;
+		goto error_unregister_notifier;
 
 	musb->isr = sunxi_musb_interrupt;
 
@@ -263,6 +267,10 @@ static int sunxi_musb_init(struct musb *musb)
 
 	return 0;
 
+error_unregister_notifier:
+	extcon_unregister_notifier(glue->extcon, EXTCON_USB_HOST,
+				   &glue->host_nb);
+	cancel_work_sync(&glue->work);
 error_reset_assert:
 	if (test_bit(SUNXI_MUSB_FL_HAS_RESET, &glue->flags))
 		reset_control_assert(glue->rst);
@@ -280,6 +288,12 @@ static int sunxi_musb_exit(struct musb *musb)
 
 	pm_runtime_put(musb->controller);
 
+	/*
+	 * Before cancel_work_sync(), so new extcon events no longer queue
+	 * the work.
+	 */
+	extcon_unregister_notifier(glue->extcon, EXTCON_USB_HOST,
+				   &glue->host_nb);
 	cancel_work_sync(&glue->work);
 	if (test_and_clear_bit(SUNXI_MUSB_FL_PHY_ON, &glue->flags))
 		phy_power_off(glue->phy);

-- 
2.34.1

