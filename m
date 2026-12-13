From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:09 +0530
Subject: [PATCH 7/7] usb: mtu3: Set the USB2 PHY mode on role switches on
 MT6983
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-usb-v1-7-6760cea7bdb0@yahoo.com>
References: <20261213-aries-usb-v1-0-6760cea7bdb0@yahoo.com>
In-Reply-To: <20261213-aries-usb-v1-0-6760cea7bdb0@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150842; l=4775;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=p7qpUa7OTQuo5CRfXT0dTkhbq2meHwAE6JNwp8hyvYw=;
 b=PC6Bm2RVYHTtGtNYmCX6PAWC3r9T2vweWAoFwQXkZ/36WepD2pGGV1SrsqERHbrLbW7taKu4+
 Ujaj9S8eQIoDRqLJhEcBTHVEXbAY7KAbh5Jxbyo04dmCTZVSECnYAwA
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6983 XS-PHY needs its USB2 ID signal forced to match the current
role, which the PHY driver does in its .set_mode() callback.

Set the PHY mode on each role switch on MT6983.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/usb/mtu3/mtu3.h      |  4 ++++
 drivers/usb/mtu3/mtu3_dr.c   | 14 ++++++++++++++
 drivers/usb/mtu3/mtu3_plat.c | 11 +++++++++++
 3 files changed, 29 insertions(+)

diff --git a/drivers/usb/mtu3/mtu3.h b/drivers/usb/mtu3/mtu3.h
index 5efff8860d5e..b11c80fe8259 100644
--- a/drivers/usb/mtu3/mtu3.h
+++ b/drivers/usb/mtu3/mtu3.h
@@ -243,6 +243,7 @@ struct otg_switch_mtk {
  *		disable u3port0, bit1==1 to disable u3port1,... etc
  * @force_vbus: VBUS is not wired to the controller (e.g. sensed by a PMIC),
  *		force it valid in device mode
+ * @set_phy_mode: set the USB2 PHY mode on role switches
  * @dbgfs_root: only used when supports manual dual-role switch via debugfs
  * @uwk_en: it's true when supports remote wakeup in host mode
  * @uwk: syscon including usb wakeup glue layer between SSUSB IP and SPM
@@ -269,6 +270,7 @@ struct ssusb_mtk {
 	int u2p_dis_msk;
 	int u3p_dis_msk;
 	bool force_vbus;
+	bool set_phy_mode;
 	struct dentry *dbgfs_root;
 	/* usb wakeup for host mode */
 	bool uwk_en;
@@ -321,9 +323,11 @@ static inline struct ssusb_mtk *dev_to_ssusb(struct device *dev)
 /**
  * struct mtu3_platform_data - platform data for the driver.
  * @fifo_single_slot: the IP can handle only one buffer for bulk transfers
+ * @set_phy_mode: the USB2 PHY needs its mode set on role switches
  */
 struct mtu3_platform_data {
 	bool fifo_single_slot;
+	bool set_phy_mode;
 };
 
 /**
diff --git a/drivers/usb/mtu3/mtu3_dr.c b/drivers/usb/mtu3/mtu3_dr.c
index 2a257ba4f895..4ac237ab9479 100644
--- a/drivers/usb/mtu3/mtu3_dr.c
+++ b/drivers/usb/mtu3/mtu3_dr.c
@@ -7,6 +7,7 @@
  * Author: Chunfeng Yun <chunfeng.yun@mediatek.com>
  */
 
+#include <linux/phy/phy.h>
 #include <linux/string_choices.h>
 #include "mtu3.h"
 #include "mtu3_dr.h"
@@ -271,23 +272,36 @@ void ssusb_mode_switch(struct ssusb_mtk *ssusb, int to_host)
 void ssusb_set_force_mode(struct ssusb_mtk *ssusb,
 			  enum mtu3_dr_force_mode mode)
 {
+	enum phy_mode phy_mode;
 	u32 value;
 
 	value = mtu3_readl(ssusb->ippc_base, SSUSB_U2_CTRL(0));
 	switch (mode) {
 	case MTU3_DR_FORCE_DEVICE:
 		value |= SSUSB_U2_PORT_FORCE_IDDIG | SSUSB_U2_PORT_RG_IDDIG;
+		phy_mode = PHY_MODE_USB_DEVICE;
 		break;
 	case MTU3_DR_FORCE_HOST:
 		value |= SSUSB_U2_PORT_FORCE_IDDIG;
 		value &= ~SSUSB_U2_PORT_RG_IDDIG;
+		phy_mode = PHY_MODE_USB_HOST;
 		break;
 	case MTU3_DR_FORCE_NONE:
 		value &= ~(SSUSB_U2_PORT_FORCE_IDDIG | SSUSB_U2_PORT_RG_IDDIG);
+		phy_mode = PHY_MODE_USB_OTG;
 		break;
 	default:
 		return;
 	}
+
+	/* Some PHYs also need their USB2 ID signal forced. */
+	if (ssusb->set_phy_mode && ssusb->num_phys) {
+		int ret = phy_set_mode(ssusb->phys[0], phy_mode);
+
+		if (ret)
+			dev_warn(ssusb->dev, "failed to set USB2 PHY mode: %d\n", ret);
+	}
+
 	mtu3_writel(ssusb->ippc_base, SSUSB_U2_CTRL(0), value);
 }
 
diff --git a/drivers/usb/mtu3/mtu3_plat.c b/drivers/usb/mtu3/mtu3_plat.c
index cb4c9f320ae3..70fb0a6cfdb4 100644
--- a/drivers/usb/mtu3/mtu3_plat.c
+++ b/drivers/usb/mtu3/mtu3_plat.c
@@ -13,6 +13,7 @@
 #include <linux/of_irq.h>
 #include <linux/platform_device.h>
 #include <linux/pm_wakeirq.h>
+#include <linux/property.h>
 #include <linux/reset.h>
 
 #include "mtu3.h"
@@ -327,6 +328,7 @@ static int get_ssusb_rscs(struct platform_device *pdev, struct ssusb_mtk *ssusb)
 
 static int mtu3_probe(struct platform_device *pdev)
 {
+	const struct mtu3_platform_data *pdata;
 	struct device_node *node = pdev->dev.of_node;
 	struct device *dev = &pdev->dev;
 	struct ssusb_mtk *ssusb;
@@ -346,6 +348,9 @@ static int mtu3_probe(struct platform_device *pdev)
 	platform_set_drvdata(pdev, ssusb);
 	ssusb->dev = dev;
 
+	pdata = device_get_match_data(dev);
+	ssusb->set_phy_mode = pdata && pdata->set_phy_mode;
+
 	ret = get_ssusb_rscs(pdev, ssusb);
 	if (ret)
 		return ret;
@@ -621,8 +626,14 @@ static const struct mtu3_platform_data mt8173_platform_data = {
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

