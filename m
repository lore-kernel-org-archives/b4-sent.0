From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:51 +0530
Subject: [PATCH v2 5/5] usb: mtu3: Set the USB2 PHY mode with the role on
 MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-usb-v2-5-0ed499698d2f@yahoo.com>
References: <20261213-aries-usb-v2-0-0ed499698d2f@yahoo.com>
In-Reply-To: <20261213-aries-usb-v2-0-0ed499698d2f@yahoo.com>
To: Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Vinod Koul <vkoul@kernel.org>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Neill Kapron <nkapron@google.com>
Cc: linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-phy@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180646; l=6515;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Bp5iZCxDbV575CdmG1cBR8lkHnebsic0Wg0hj36QuR4=;
 b=jAw+BK5DzClQ3sCLLpsd9KLSHT9XDgmcAjsQUHqJq3vsVxz7JLK5ftGNT88CDQryL6iY/DVth
 zawCIvdUNSpC9VhuUN6IjJgK52Ara0g6ccoly79Ch/HMzjYoCZamaPL
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 XS-PHY needs its ID signal forced to match the role, and
with mediatek,force-vbus its session signals as well, which its
.set_mode() callback does.

On MT6983, set the PHY mode on each role switch request, including the
ones that don't change the controller role: OTG mode without a role, so
that the device MAC sees the end of the session, and host or device
mode otherwise. Also set it at probe when the controller has a single
role.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/usb/mtu3/mtu3.h      |  5 +++++
 drivers/usb/mtu3/mtu3_dr.c   | 19 +++++++++++++++++--
 drivers/usb/mtu3/mtu3_plat.c | 25 +++++++++++++++++++++++++
 3 files changed, 47 insertions(+), 2 deletions(-)

diff --git a/drivers/usb/mtu3/mtu3.h b/drivers/usb/mtu3/mtu3.h
index afb4822b211b..bf2b6ad00351 100644
--- a/drivers/usb/mtu3/mtu3.h
+++ b/drivers/usb/mtu3/mtu3.h
@@ -241,6 +241,7 @@ struct otg_switch_mtk {
  *		but when use dual-role mode, can't disable u2port0
  * @u3p_dis_msk: mask of disabling usb3 ports, for example, bit0==1 to
  *		disable u3port0, bit1==1 to disable u3port1,... etc
+ * @set_phy_mode: set the USB2 PHY mode with the role
  * @dbgfs_root: only used when supports manual dual-role switch via debugfs
  * @uwk_en: it's true when supports remote wakeup in host mode
  * @uwk: syscon including usb wakeup glue layer between SSUSB IP and SPM
@@ -266,6 +267,7 @@ struct ssusb_mtk {
 	int u3_ports;
 	int u2p_dis_msk;
 	int u3p_dis_msk;
+	bool set_phy_mode;
 	struct dentry *dbgfs_root;
 	/* usb wakeup for host mode */
 	bool uwk_en;
@@ -318,9 +320,11 @@ static inline struct ssusb_mtk *dev_to_ssusb(struct device *dev)
 /**
  * struct mtu3_platform_data - platform data for the driver.
  * @fifo_single_slot: the IP can handle only one buffer for bulk transfers
+ * @set_phy_mode: the USB2 PHY needs its mode set with the role
  */
 struct mtu3_platform_data {
 	bool fifo_single_slot;
+	bool set_phy_mode;
 };
 
 /**
@@ -433,6 +437,7 @@ static inline void mtu3_clrbits(void __iomem *base, u32 offset, u32 bits)
 }
 
 int ssusb_check_clocks(struct ssusb_mtk *ssusb, u32 ex_clks);
+void ssusb_set_phy_mode(struct ssusb_mtk *ssusb, enum phy_mode mode);
 struct usb_request *mtu3_alloc_request(struct usb_ep *ep, gfp_t gfp_flags);
 void mtu3_free_request(struct usb_ep *ep, struct usb_request *req);
 void mtu3_req_complete(struct mtu3_ep *mep,
diff --git a/drivers/usb/mtu3/mtu3_dr.c b/drivers/usb/mtu3/mtu3_dr.c
index 262922057b13..4b6b1a1a7139 100644
--- a/drivers/usb/mtu3/mtu3_dr.c
+++ b/drivers/usb/mtu3/mtu3_dr.c
@@ -136,6 +136,21 @@ static void ssusb_mode_sw_work(struct work_struct *work)
 
 	current_role = ssusb->is_host ? USB_ROLE_HOST : USB_ROLE_DEVICE;
 
+	if (pm_runtime_resume_and_get(ssusb->dev) < 0)
+		return;
+
+	/*
+	 * Without a role, put the PHY back in OTG mode. A PHY whose VBUS input
+	 * isn't wired then reports the end of the session, which the device MAC
+	 * sees as VBUS dropping.
+	 */
+	if (desired_role == USB_ROLE_NONE)
+		ssusb_set_phy_mode(ssusb, PHY_MODE_USB_OTG);
+	else if (desired_role == USB_ROLE_HOST)
+		ssusb_set_phy_mode(ssusb, PHY_MODE_USB_HOST);
+	else
+		ssusb_set_phy_mode(ssusb, PHY_MODE_USB_DEVICE);
+
 	if (desired_role == USB_ROLE_NONE) {
 		/* the default mode is host as probe does */
 		desired_role = USB_ROLE_HOST;
@@ -144,11 +159,10 @@ static void ssusb_mode_sw_work(struct work_struct *work)
 	}
 
 	if (current_role == desired_role)
-		return;
+		goto out;
 
 	dev_dbg(ssusb->dev, "set role : %s\n", usb_role_string(desired_role));
 	mtu3_dbg_trace(ssusb->dev, "set role : %s", usb_role_string(desired_role));
-	pm_runtime_get_sync(ssusb->dev);
 
 	switch (desired_role) {
 	case USB_ROLE_HOST:
@@ -169,6 +183,7 @@ static void ssusb_mode_sw_work(struct work_struct *work)
 	default:
 		dev_err(ssusb->dev, "invalid role\n");
 	}
+out:
 	pm_runtime_put(ssusb->dev);
 }
 
diff --git a/drivers/usb/mtu3/mtu3_plat.c b/drivers/usb/mtu3/mtu3_plat.c
index 3e8fc6064610..22d95e32c565 100644
--- a/drivers/usb/mtu3/mtu3_plat.c
+++ b/drivers/usb/mtu3/mtu3_plat.c
@@ -128,6 +128,19 @@ static void ssusb_phy_power_off(struct ssusb_mtk *ssusb)
 		phy_power_off(ssusb->phys[i]);
 }
 
+/* Set the mode of the USB2 PHY, on SoCs where it needs it */
+void ssusb_set_phy_mode(struct ssusb_mtk *ssusb, enum phy_mode mode)
+{
+	int ret;
+
+	if (!ssusb->set_phy_mode || !ssusb->num_phys)
+		return;
+
+	ret = phy_set_mode(ssusb->phys[0], mode);
+	if (ret)
+		dev_warn(ssusb->dev, "failed to set USB2 PHY mode: %d\n", ret);
+}
+
 static int ssusb_rscs_init(struct ssusb_mtk *ssusb)
 {
 	int ret = 0;
@@ -326,6 +339,7 @@ static int get_ssusb_rscs(struct platform_device *pdev, struct ssusb_mtk *ssusb)
 
 static int mtu3_probe(struct platform_device *pdev)
 {
+	const struct mtu3_platform_data *pdata;
 	struct device_node *node = pdev->dev.of_node;
 	struct device *dev = &pdev->dev;
 	struct ssusb_mtk *ssusb;
@@ -345,6 +359,9 @@ static int mtu3_probe(struct platform_device *pdev)
 	platform_set_drvdata(pdev, ssusb);
 	ssusb->dev = dev;
 
+	pdata = device_get_match_data(dev);
+	ssusb->set_phy_mode = pdata && pdata->set_phy_mode;
+
 	ret = get_ssusb_rscs(pdev, ssusb);
 	if (ret)
 		return ret;
@@ -392,6 +409,7 @@ static int mtu3_probe(struct platform_device *pdev)
 
 	switch (ssusb->dr_mode) {
 	case USB_DR_MODE_PERIPHERAL:
+		ssusb_set_phy_mode(ssusb, PHY_MODE_USB_DEVICE);
 		ret = ssusb_gadget_init(ssusb);
 		if (ret) {
 			dev_err(dev, "failed to initialize gadget\n");
@@ -399,6 +417,7 @@ static int mtu3_probe(struct platform_device *pdev)
 		}
 		break;
 	case USB_DR_MODE_HOST:
+		ssusb_set_phy_mode(ssusb, PHY_MODE_USB_HOST);
 		ret = ssusb_host_init(ssusb, node);
 		if (ret) {
 			dev_err(dev, "failed to initialize host\n");
@@ -620,8 +639,14 @@ static const struct mtu3_platform_data mt8173_platform_data = {
 	.fifo_single_slot = false,
 };
 
+static const struct mtu3_platform_data mt6983_platform_data = {
+	.fifo_single_slot = false,
+	.set_phy_mode = true,
+};
+
 static const struct of_device_id mtu3_of_match[] = {
 	{ .compatible = "mediatek,mt6595-mtu3", .data = &mt6595_platform_data },
+	{ .compatible = "mediatek,mt6983-mtu3", .data = &mt6983_platform_data },
 	{ .compatible = "mediatek,mt8173-mtu3", .data = &mt8173_platform_data },
 	{ .compatible = "mediatek,mtu3", .data = &mt8173_platform_data },
 	{},

-- 
2.56.1

