From: Rajan Yadav <rajanyadav0307@gmail.com>
Date: Mon, 14 Dec 2026 10:47:07 -0600
Subject: [PATCH v2 1/2] usb: musb: sunxi: Unregister the generic PHY after
 dropping its reference
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-musb-sunxi-unbind-v2-1-a763be8ed68b@gmail.com>
References: <20261214-musb-sunxi-unbind-v2-0-a763be8ed68b@gmail.com>
In-Reply-To: <20261214-musb-sunxi-unbind-v2-0-a763be8ed68b@gmail.com>
To: Bin Liu <b-liu@ti.com>, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: regressions@lists.linux.dev, Zijun Hu <zijun.hu@oss.qualcomm.com>, 
 Chanwoo Choi <cw00.choi@samsung.com>, Maxime Ripard <mripard@kernel.org>, 
 linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Rajan Yadav <rajanyadav0307@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797266827; l=3359;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=uN4O6mxA8VsX8VjBquiAGvrEEkO9tyzr9ao2TZSzS10=;
 b=3m7JNarSNxMxON67LXTQHt4nl561trQ80Cv+VG+kN4/XAWeAHucy+uctYCIJbCxSwqer7I5Pm
 rjKRXdLs0tSBhIQsgJxgFtV9QUhGe/pmOv7CLQSXgdk9IwUHJCqhENP
X-Developer-Key: i=rajanyadav0307@gmail.com; a=ed25519;
 pk=4ZPeiP5qrv2b44q/Obxi2koUS70Q6npbttJnpUoTlgg=
X-Endpoint-Received: by B4 Relay for rajanyadav0307@gmail.com/20261103 with auth_id=1391
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Unbinding musb-sunxi gives a use-after-free (v7.4-rc1, KickPi K5C):

  BUG: KASAN: slab-use-after-free in devm_usb_phy_release+0x2c/0x68
  Freed by task 329: ... usb_phy_generic_unregister+0x10/0x1c
                         sunxi_musb_remove+0x44/0x54
  Unable to handle kernel NULL pointer dereference at virtual address 0000000000000010

remove() unregisters the generic PHY before devres drops the
devm_usb_get_phy() reference, so usb_put_phy() reads freed memory. The
probe error paths do the same. The reference can't be dropped in exit()
instead; see commit 498dbd9aea20 ("usb: musb: sunxi: Fix accessing an
released usb phy").

Let devres unregister the PHY, and add that action before
devm_usb_get_phy(), so the reference is dropped first.

Tested with KASAN on the K5C: 11 unbind/bind cycles, no report. The
probe error paths were not tested.

Fixes: 498dbd9aea20 ("usb: musb: sunxi: Fix accessing an released usb phy")
Cc: stable@vger.kernel.org
Signed-off-by: Rajan Yadav <rajanyadav0307@gmail.com>
---
Changes in v2:
- Rewrote the message and moved the AI note here; the code is unchanged.

I used Claude Code (Anthropic, Opus 5.5) on this patch.
It found the cause, wrote the fix and the tests.
I reviewed the code and ran the tests on my K5C.
---
 drivers/usb/musb/sunxi.c | 25 +++++++++++++++++--------
 1 file changed, 17 insertions(+), 8 deletions(-)

diff --git a/drivers/usb/musb/sunxi.c b/drivers/usb/musb/sunxi.c
index a17b1c150626..285bb7d510a7 100644
--- a/drivers/usb/musb/sunxi.c
+++ b/drivers/usb/musb/sunxi.c
@@ -674,6 +674,11 @@ static const struct musb_hdrc_config sunxi_musb_hdrc_config_4eps = {
 	.ram_bits	= SUNXI_MUSB_RAM_BITS,
 };
 
+static void sunxi_musb_unregister_usb_phy(void *usb_phy)
+{
+	usb_phy_generic_unregister(usb_phy);
+}
+
 static int sunxi_musb_probe(struct platform_device *pdev)
 {
 	struct musb_hdrc_platform_data	pdata;
@@ -768,11 +773,21 @@ static int sunxi_musb_probe(struct platform_device *pdev)
 		return PTR_ERR(glue->usb_phy);
 	}
 
+	/*
+	 * Registered before devm_usb_get_phy(), so that devres drops the
+	 * reference to the PHY before the PHY device is unregistered.
+	 */
+	ret = devm_add_action_or_reset(&pdev->dev,
+				       sunxi_musb_unregister_usb_phy,
+				       glue->usb_phy);
+	if (ret)
+		return ret;
+
 	glue->xceiv = devm_usb_get_phy(&pdev->dev, USB_PHY_TYPE_USB2);
 	if (IS_ERR(glue->xceiv)) {
 		ret = PTR_ERR(glue->xceiv);
 		dev_err(&pdev->dev, "Error getting usb-phy %d\n", ret);
-		goto err_unregister_usb_phy;
+		return ret;
 	}
 
 	platform_set_drvdata(pdev, glue);
@@ -792,23 +807,17 @@ static int sunxi_musb_probe(struct platform_device *pdev)
 	if (IS_ERR(glue->musb_pdev)) {
 		ret = PTR_ERR(glue->musb_pdev);
 		dev_err(&pdev->dev, "Error registering musb dev: %d\n", ret);
-		goto err_unregister_usb_phy;
+		return ret;
 	}
 
 	return 0;
-
-err_unregister_usb_phy:
-	usb_phy_generic_unregister(glue->usb_phy);
-	return ret;
 }
 
 static void sunxi_musb_remove(struct platform_device *pdev)
 {
 	struct sunxi_glue *glue = platform_get_drvdata(pdev);
-	struct platform_device *usb_phy = glue->usb_phy;
 
 	platform_device_unregister(glue->musb_pdev);
-	usb_phy_generic_unregister(usb_phy);
 }
 
 static const struct sunxi_musb_cfg sun4i_a10_musb_cfg = {

-- 
2.34.1

