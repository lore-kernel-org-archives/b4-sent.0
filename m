From: Rajan Yadav <rajanyadav0307@gmail.com>
Date: Fri, 18 Dec 2026 01:32:37 -0600
Subject: [PATCH v4] usb: musb: sunxi: Unregister the generic PHY after
 dropping its reference
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-musb-sunxi-unbind-v4-1-4c3edb431010@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJThJGsC/33Nyw6CMBCF4VcxXVtDL5TqyvcwLnoZdIwUQ4FgC
 O9uwYXGEJd/cuabkURoECI5bEbSQI8R65BCbjfEXU24AEWfmvCMK8ZYRqsuWhq7MCDtgsXgKTd
 W+swr6wpF0t2jgRKHxTyd3x07ewPXztC8uGJs6+a5PO3ZvPvn94xm1GvOci1LJ408XiqD952rK
 zL7Pf8InMk1gSfBFEpY0OCVtr+C+BbyNUEkwQonhIZ9UebltzBN0wuxJ/nASAEAAA==
X-Change-ID: 20261110-musb-sunxi-unbind-2ab4d0d6bc76
To: Bin Liu <b-liu@ti.com>, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>
Cc: regressions@lists.linux.dev, Zijun Hu <zijun.hu@oss.qualcomm.com>, 
 Hans de Goede <hansg@kernel.org>, Chanwoo Choi <cw00.choi@samsung.com>, 
 Maxime Ripard <mripard@kernel.org>, linux-usb@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-sunxi@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Rajan Yadav <rajanyadav0307@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797579161; l=5846;
 i=rajanyadav0307@gmail.com; s=20261103; h=from:subject:message-id;
 bh=uNBNtapASZrWVAvju5Gxab2cK0jkYAC9drT3Kg+iEkM=;
 b=alSjyKcZ9gIFs3FYIm/NcLi/ErOtvjQQPnGLclrYM27d1dF3awcr54bOf4VmyEl1tCK+gnUIm
 5aTHzgYPRW2CwXZgO812uZpV4/cQibHu+FfHWNUIpsIgj/zgchuUeo/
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
probe error path for a failed musb-hdrc registration does the same. The
reference can't be dropped in exit() instead; see commit 498dbd9aea20
("usb: musb: sunxi: Fix accessing an released usb phy").

Let devres unregister the PHY, and add that action before
devm_usb_get_phy(), so the reference is dropped first. glue->usb_phy is
then only used in probe(), so make it a local variable.

Tested on v7.4-rc7 with KASAN on the K5C: 12 unbind/bind cycles, no
report. A test-only hook forcing the devm_usb_get_phy() and musb-hdrc
registration failures gave no report and left no generic PHY device
behind; without this patch, the musb-hdrc failure gives the
use-after-free.

Fixes: 744543c599c4 ("usb: musb: sunxi: Add support for the Allwinner sunxi musb controller")
Fixes: 498dbd9aea20 ("usb: musb: sunxi: Fix accessing an released usb phy")
Cc: stable@vger.kernel.org
Signed-off-by: Rajan Yadav <rajanyadav0307@gmail.com>
---
Changes in v4:
- Drop patches 2 and 3. They will follow as a separate series, with the
  state sync discussed on v3 3/3.
- Make glue->usb_phy a local variable in probe() (Sashiko), in this
  patch instead of a later cleanup.
- Add Fixes: 744543c599c4 for the probe error path (Sashiko).
- Commit message: name the one probe error path with the bug; describe
  the v7.4-rc7 tests, which now cover both probe error paths.
- Link to v3: https://patch.msgid.link/20261215-musb-sunxi-unbind-v3-0-b3c338e97f5f@gmail.com

Changes in v3:
- No changes.
- Link to v2: https://patch.msgid.link/20261214-musb-sunxi-unbind-v2-0-a763be8ed68b@gmail.com

Changes in v2:
- Rewrote the message and moved the AI note here; the code is unchanged.
- Link to v1: https://patch.msgid.link/20261110-musb-sunxi-unbind-v1-0-d821584fc4a4@gmail.com

Not tested: other sunxi SoCs (arm32 builds only), and glue unbind in
host mode or with traffic.

I used Claude Code (Anthropic, Opus 5.5) on this patch.
It found the cause, wrote the fix and the tests.
For v4 it made the code change, wrote the test-only hook, built the
kernels, ran the v7.4-rc7 tests on my K5C over the serial console,
and wrote this changelog.
I reviewed the code, ran the first v7.4-rc1 tests, flashed the SD card
and power cycled the board.
---
 drivers/usb/musb/sunxi.c | 35 ++++++++++++++++++++++-------------
 1 file changed, 22 insertions(+), 13 deletions(-)

diff --git a/drivers/usb/musb/sunxi.c b/drivers/usb/musb/sunxi.c
index a17b1c150626..381e2d52f90b 100644
--- a/drivers/usb/musb/sunxi.c
+++ b/drivers/usb/musb/sunxi.c
@@ -84,7 +84,6 @@ struct sunxi_glue {
 	struct clk		*clk;
 	struct reset_control	*rst;
 	struct phy		*phy;
-	struct platform_device	*usb_phy;
 	struct usb_phy		*xceiv;
 	enum phy_mode		phy_mode;
 	unsigned long		flags;
@@ -674,6 +673,11 @@ static const struct musb_hdrc_config sunxi_musb_hdrc_config_4eps = {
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
@@ -681,6 +685,7 @@ static int sunxi_musb_probe(struct platform_device *pdev)
 	struct sunxi_glue		*glue;
 	struct device_node		*np = pdev->dev.of_node;
 	const struct sunxi_musb_cfg	*cfg;
+	struct platform_device		*usb_phy;
 	int ret;
 
 	if (!np) {
@@ -761,18 +766,28 @@ static int sunxi_musb_probe(struct platform_device *pdev)
 		return dev_err_probe(&pdev->dev, PTR_ERR(glue->phy),
 				     "Error getting phy\n");
 
-	glue->usb_phy = usb_phy_generic_register();
-	if (IS_ERR(glue->usb_phy)) {
+	usb_phy = usb_phy_generic_register();
+	if (IS_ERR(usb_phy)) {
 		dev_err(&pdev->dev, "Error registering usb-phy %ld\n",
-			PTR_ERR(glue->usb_phy));
-		return PTR_ERR(glue->usb_phy);
+			PTR_ERR(usb_phy));
+		return PTR_ERR(usb_phy);
 	}
 
+	/*
+	 * Registered before devm_usb_get_phy(), so that devres drops the
+	 * reference to the PHY before the PHY device is unregistered.
+	 */
+	ret = devm_add_action_or_reset(&pdev->dev,
+				       sunxi_musb_unregister_usb_phy,
+				       usb_phy);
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

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261110-musb-sunxi-unbind-2ab4d0d6bc76

Best regards,
--  
Rajan Yadav <rajanyadav0307@gmail.com>

