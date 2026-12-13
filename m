From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:08 +0530
Subject: [PATCH 6/7] usb: mtu3: Support VBUS sensed outside the controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-usb-v1-6-6760cea7bdb0@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150842; l=12519;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=VZlZcWn/JgK9DsVMy5LXdAQTZgJwQ0oIlhE1MTlOEbc=;
 b=TAFBzZ2+gTw6oMOaz7ZpvLTYmBPkDSgH0qUjZh0B+FD05THuwWEa5+AKgCKy2RSXXEcVzL8vL
 Lt8o+tq3X84CeCOupo1BRlg1HOaH0NnAz55NQlU2CWXhGJifPcOarDi
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the OnePlus Pad (MT6983), VBUS isn't wired to the controller: the
MT6375 PMIC senses it, and its Type-C port controller reports the
attachment through the USB role switch. Without VBUS, the device MAC
never sees a session, and leaving it in device mode while nothing is
attached keeps the controller and its PHY powered.

With mediatek,force-vbus, force VBUS valid in the device MAC while it
works as a device, and start or stop the gadget session on the role
switch requests instead: USB_ROLE_NONE now really stops the device
controller, after the gadget driver has finished its disconnect, which
it may need the controller for. The role switch callback does this
synchronously, so TCPM can't use the connector again before the gadget
is detached, and the role starts as NONE until TCPM reports an
attachment.

Also skip the gadget suspend and resume handling while the device
controller is stopped.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/usb/mtu3/mtu3.h        |  5 +++
 drivers/usb/mtu3/mtu3_core.c   | 23 ++++++++---
 drivers/usb/mtu3/mtu3_dr.c     | 87 ++++++++++++++++++++++++++++++++----------
 drivers/usb/mtu3/mtu3_gadget.c | 35 ++++++++++++++++-
 drivers/usb/mtu3/mtu3_plat.c   |  1 +
 5 files changed, 124 insertions(+), 27 deletions(-)

diff --git a/drivers/usb/mtu3/mtu3.h b/drivers/usb/mtu3/mtu3.h
index afb4822b211b..5efff8860d5e 100644
--- a/drivers/usb/mtu3/mtu3.h
+++ b/drivers/usb/mtu3/mtu3.h
@@ -241,6 +241,8 @@ struct otg_switch_mtk {
  *		but when use dual-role mode, can't disable u2port0
  * @u3p_dis_msk: mask of disabling usb3 ports, for example, bit0==1 to
  *		disable u3port0, bit1==1 to disable u3port1,... etc
+ * @force_vbus: VBUS is not wired to the controller (e.g. sensed by a PMIC),
+ *		force it valid in device mode
  * @dbgfs_root: only used when supports manual dual-role switch via debugfs
  * @uwk_en: it's true when supports remote wakeup in host mode
  * @uwk: syscon including usb wakeup glue layer between SSUSB IP and SPM
@@ -266,6 +268,7 @@ struct ssusb_mtk {
 	int u3_ports;
 	int u2p_dis_msk;
 	int u3p_dis_msk;
+	bool force_vbus;
 	struct dentry *dbgfs_root;
 	/* usb wakeup for host mode */
 	bool uwk_en;
@@ -452,6 +455,8 @@ void mtu3_gadget_reset(struct mtu3 *mtu);
 void mtu3_gadget_suspend(struct mtu3 *mtu);
 void mtu3_gadget_resume(struct mtu3 *mtu);
 void mtu3_gadget_disconnect(struct mtu3 *mtu);
+void mtu3_gadget_start_session(struct mtu3 *mtu);
+void mtu3_gadget_stop_session(struct mtu3 *mtu);
 
 irqreturn_t mtu3_ep0_isr(struct mtu3 *mtu);
 extern const struct usb_ep_ops mtu3_ep0_ops;
diff --git a/drivers/usb/mtu3/mtu3_core.c b/drivers/usb/mtu3/mtu3_core.c
index f8ba8fa7736a..07247af2d4c5 100644
--- a/drivers/usb/mtu3/mtu3_core.c
+++ b/drivers/usb/mtu3/mtu3_core.c
@@ -150,12 +150,24 @@ static void mtu3_dev_power_on(struct mtu3 *mtu)
 		mtu3_clrbits(ibase, SSUSB_U3_CTRL(0), SSUSB_U3_PORT_PDN);
 
 	mtu3_clrbits(ibase, SSUSB_U2_CTRL(0), SSUSB_U2_PORT_PDN);
+
+	if (mtu->ssusb->force_vbus) {
+		/* Select the device MAC's forced VBUS instead of the OTG input. */
+		mtu3_clrbits(ibase, SSUSB_U2_CTRL(0), SSUSB_U2_PORT_OTG_SEL);
+		mtu3_setbits(mtu->mac_base, U3D_MISC_CTRL, VBUS_FRC_EN | VBUS_ON);
+	}
 }
 
 static void mtu3_dev_power_down(struct mtu3 *mtu)
 {
 	void __iomem *ibase = mtu->ippc_base;
 
+	if (mtu->ssusb->force_vbus) {
+		if (mtu->ssusb->dr_mode == USB_DR_MODE_OTG)
+			mtu3_setbits(ibase, SSUSB_U2_CTRL(0), SSUSB_U2_PORT_OTG_SEL);
+		mtu3_clrbits(mtu->mac_base, U3D_MISC_CTRL, VBUS_FRC_EN | VBUS_ON);
+	}
+
 	if (mtu->u3_capable)
 		mtu3_setbits(ibase, SSUSB_U3_CTRL(0), SSUSB_U3_PORT_PDN);
 
@@ -376,7 +388,7 @@ void mtu3_stop(struct mtu3 *mtu)
 
 	mtu3_intr_disable(mtu);
 
-	if (mtu->softconnect)
+	if (mtu->pullup)
 		mtu3_dev_on_off(mtu, 0);
 
 	mtu->is_active = 0;
@@ -660,7 +672,6 @@ static void mtu3_regs_init(struct mtu3 *mtu)
 
 	/* U2/U3 detected by HW */
 	mtu3_writel(mbase, U3D_DEVICE_CONF, 0);
-	/* vbus detected by HW */
 	mtu3_clrbits(mbase, U3D_MISC_CTRL, VBUS_FRC_EN | VBUS_ON);
 	/* use new QMU format when HW version >= 0x1003 */
 	if (mtu->gen2cp)
@@ -1020,11 +1031,11 @@ bool ssusb_gadget_ip_sleep_check(struct ssusb_mtk *ssusb)
 	struct mtu3 *mtu = ssusb->u3d;
 
 	/* host only, should wait for ip sleep */
-	if (!mtu)
+	if (!mtu || !mtu->is_active)
 		return true;
 
 	/* device is started and pullup D+, ip can sleep */
-	if (mtu->is_active && mtu->pullup)
+	if (mtu->pullup)
 		return true;
 
 	/* ip can't sleep if not pullup D+ when support device mode */
@@ -1035,7 +1046,7 @@ int ssusb_gadget_suspend(struct ssusb_mtk *ssusb, pm_message_t msg)
 {
 	struct mtu3 *mtu = ssusb->u3d;
 
-	if (!mtu->gadget_driver)
+	if (!mtu->gadget_driver || !mtu->is_active)
 		return 0;
 
 	/* Prevent runtime suspend when active connection exists */
@@ -1056,7 +1067,7 @@ int ssusb_gadget_resume(struct ssusb_mtk *ssusb, pm_message_t msg)
 {
 	struct mtu3 *mtu = ssusb->u3d;
 
-	if (!mtu->gadget_driver)
+	if (!mtu->gadget_driver || !mtu->is_active)
 		return 0;
 
 	mtu3_dev_resume(mtu);
diff --git a/drivers/usb/mtu3/mtu3_dr.c b/drivers/usb/mtu3/mtu3_dr.c
index 262922057b13..2a257ba4f895 100644
--- a/drivers/usb/mtu3/mtu3_dr.c
+++ b/drivers/usb/mtu3/mtu3_dr.c
@@ -125,18 +125,25 @@ int ssusb_set_vbus(struct otg_switch_mtk *otg_sx, int is_on)
 	return 0;
 }
 
-static void ssusb_mode_sw_work(struct work_struct *work)
+static enum usb_role ssusb_current_role(struct ssusb_mtk *ssusb)
 {
-	struct otg_switch_mtk *otg_sx =
-		container_of(work, struct otg_switch_mtk, dr_work);
-	struct ssusb_mtk *ssusb = otg_sx_to_ssusb(otg_sx);
-	struct mtu3 *mtu = ssusb->u3d;
-	enum usb_role desired_role = otg_sx->desired_role;
-	enum usb_role current_role;
+	if (ssusb->is_host)
+		return USB_ROLE_HOST;
+	if (ssusb->force_vbus && ssusb->otg_switch.role_sw_used &&
+	    !ssusb->u3d->is_active)
+		return USB_ROLE_NONE;
+	return USB_ROLE_DEVICE;
+}
 
-	current_role = ssusb->is_host ? USB_ROLE_HOST : USB_ROLE_DEVICE;
+static int ssusb_switch_role(struct ssusb_mtk *ssusb, enum usb_role desired_role)
+{
+	struct otg_switch_mtk *otg_sx = &ssusb->otg_switch;
+	struct mtu3 *mtu = ssusb->u3d;
+	enum usb_role current_role = ssusb_current_role(ssusb);
+	bool external_vbus = ssusb->force_vbus && otg_sx->role_sw_used;
+	int ret;
 
-	if (desired_role == USB_ROLE_NONE) {
+	if (desired_role == USB_ROLE_NONE && !external_vbus) {
 		/* the default mode is host as probe does */
 		desired_role = USB_ROLE_HOST;
 		if (otg_sx->default_role == USB_ROLE_DEVICE)
@@ -144,32 +151,58 @@ static void ssusb_mode_sw_work(struct work_struct *work)
 	}
 
 	if (current_role == desired_role)
-		return;
+		return 0;
 
 	dev_dbg(ssusb->dev, "set role : %s\n", usb_role_string(desired_role));
 	mtu3_dbg_trace(ssusb->dev, "set role : %s", usb_role_string(desired_role));
-	pm_runtime_get_sync(ssusb->dev);
+	ret = pm_runtime_resume_and_get(ssusb->dev);
+	if (ret < 0)
+		return ret;
+
+	if (external_vbus && current_role == USB_ROLE_DEVICE)
+		mtu3_gadget_stop_session(mtu);
 
 	switch (desired_role) {
 	case USB_ROLE_HOST:
 		ssusb_set_force_mode(ssusb, MTU3_DR_FORCE_HOST);
-		mtu3_stop(mtu);
+		if (!external_vbus)
+			mtu3_stop(mtu);
 		switch_port_to_host(ssusb);
 		ssusb_set_vbus(otg_sx, 1);
 		ssusb->is_host = true;
 		break;
 	case USB_ROLE_DEVICE:
-		ssusb_set_force_mode(ssusb, MTU3_DR_FORCE_DEVICE);
-		ssusb->is_host = false;
-		ssusb_set_vbus(otg_sx, 0);
-		switch_port_to_device(ssusb);
-		mtu3_start(mtu);
-		break;
 	case USB_ROLE_NONE:
+		if (current_role == USB_ROLE_HOST) {
+			ssusb_set_force_mode(ssusb, MTU3_DR_FORCE_DEVICE);
+			ssusb->is_host = false;
+			ssusb_set_vbus(otg_sx, 0);
+			if (external_vbus)
+				mtu3_clrbits(ssusb->mac_base, U3D_POWER_MANAGEMENT,
+					     SOFT_CONN);
+			switch_port_to_device(ssusb);
+			if (desired_role == USB_ROLE_NONE)
+				mtu3_stop(mtu);
+		}
+		if (desired_role == USB_ROLE_DEVICE && external_vbus)
+			mtu3_gadget_start_session(mtu);
+		else if (desired_role == USB_ROLE_DEVICE)
+			mtu3_start(mtu);
+		break;
 	default:
 		dev_err(ssusb->dev, "invalid role\n");
+		ret = -EINVAL;
 	}
 	pm_runtime_put(ssusb->dev);
+	return ret;
+}
+
+static void ssusb_mode_sw_work(struct work_struct *work)
+{
+	struct otg_switch_mtk *otg_sx =
+		container_of(work, struct otg_switch_mtk, dr_work);
+
+	ssusb_switch_role(otg_sx_to_ssusb(otg_sx), otg_sx->desired_role);
 }
 
 static void ssusb_set_mode(struct otg_switch_mtk *otg_sx, enum usb_role role)
@@ -263,6 +296,10 @@ static int ssusb_role_sw_set(struct usb_role_switch *sw, enum usb_role role)
 	struct ssusb_mtk *ssusb = usb_role_switch_get_drvdata(sw);
 	struct otg_switch_mtk *otg_sx = &ssusb->otg_switch;
 
+	/* Finish detaching the gadget before TCPM uses the connector again. */
+	if (ssusb->force_vbus)
+		return ssusb_switch_role(ssusb, role);
+
 	ssusb_set_mode(otg_sx, role);
 
 	return 0;
@@ -272,7 +309,7 @@ static enum usb_role ssusb_role_sw_get(struct usb_role_switch *sw)
 {
 	struct ssusb_mtk *ssusb = usb_role_switch_get_drvdata(sw);
 
-	return ssusb->is_host ? USB_ROLE_HOST : USB_ROLE_DEVICE;
+	return ssusb_current_role(ssusb);
 }
 
 static int ssusb_role_sw_register(struct otg_switch_mtk *otg_sx)
@@ -281,6 +318,7 @@ static int ssusb_role_sw_register(struct otg_switch_mtk *otg_sx)
 	struct ssusb_mtk *ssusb = otg_sx_to_ssusb(otg_sx);
 	struct device *dev = ssusb->dev;
 	enum usb_dr_mode mode;
+	int ret;
 
 	if (!otg_sx->role_sw_used)
 		return 0;
@@ -291,6 +329,14 @@ static int ssusb_role_sw_register(struct otg_switch_mtk *otg_sx)
 	else
 		otg_sx->default_role = USB_ROLE_HOST;
 
+	/* With externally sensed VBUS, wait for a real attach from TCPM. */
+	if (ssusb->force_vbus) {
+		usb_udc_vbus_handler_sync(&ssusb->u3d->g, false);
+		ret = ssusb_switch_role(ssusb, USB_ROLE_NONE);
+		if (ret)
+			return ret;
+	}
+
 	role_sx_desc.set = ssusb_role_sw_set;
 	role_sx_desc.get = ssusb_role_sw_get;
 	role_sx_desc.fwnode = dev_fwnode(dev);
@@ -300,7 +346,8 @@ static int ssusb_role_sw_register(struct otg_switch_mtk *otg_sx)
 	if (IS_ERR(otg_sx->role_sw))
 		return PTR_ERR(otg_sx->role_sw);
 
-	ssusb_set_mode(otg_sx, otg_sx->default_role);
+	if (!ssusb->force_vbus)
+		ssusb_set_mode(otg_sx, otg_sx->default_role);
 
 	return 0;
 }
diff --git a/drivers/usb/mtu3/mtu3_gadget.c b/drivers/usb/mtu3/mtu3_gadget.c
index 8ac244d40afd..4c008ad13d17 100644
--- a/drivers/usb/mtu3/mtu3_gadget.c
+++ b/drivers/usb/mtu3/mtu3_gadget.c
@@ -590,7 +590,9 @@ static int mtu3_gadget_stop(struct usb_gadget *g)
 
 	spin_lock_irqsave(&mtu->lock, flags);
 
-	stop_activity(mtu);
+	if (mtu->is_active)
+		stop_activity(mtu);
+	mtu->softconnect = 0;
 	mtu->gadget_driver = NULL;
 
 	if (mtu->ssusb->dr_mode == USB_DR_MODE_PERIPHERAL)
@@ -649,6 +651,37 @@ static void mtu3_state_reset(struct mtu3 *mtu)
 	mtu->test_mode = false;
 }
 
+void mtu3_gadget_start_session(struct mtu3 *mtu)
+{
+	unsigned long flags;
+
+	spin_lock_irqsave(&mtu->lock, flags);
+	mtu3_start(mtu);
+	spin_unlock_irqrestore(&mtu->lock, flags);
+
+	usb_udc_vbus_handler_sync(&mtu->g, true);
+}
+
+void mtu3_gadget_stop_session(struct mtu3 *mtu)
+{
+	unsigned long flags;
+
+	/* Gadget functions may disable endpoints in their disconnect callback. */
+	disable_irq(mtu->irq);
+	usb_udc_vbus_handler_sync(&mtu->g, false);
+
+	spin_lock_irqsave(&mtu->lock, flags);
+	mtu->connected = false;
+	mtu->g.speed = USB_SPEED_UNKNOWN;
+	stop_activity(mtu);
+	mtu3_state_reset(mtu);
+	usb_gadget_set_state(&mtu->g, USB_STATE_NOTATTACHED);
+	mtu3_stop(mtu);
+	spin_unlock_irqrestore(&mtu->lock, flags);
+
+	enable_irq(mtu->irq);
+}
+
 static void init_hw_ep(struct mtu3 *mtu, struct mtu3_ep *mep,
 		u32 epnum, u32 is_in)
 {
diff --git a/drivers/usb/mtu3/mtu3_plat.c b/drivers/usb/mtu3/mtu3_plat.c
index 3e8fc6064610..cb4c9f320ae3 100644
--- a/drivers/usb/mtu3/mtu3_plat.c
+++ b/drivers/usb/mtu3/mtu3_plat.c
@@ -272,6 +272,7 @@ static int get_ssusb_rscs(struct platform_device *pdev, struct ssusb_mtk *ssusb)
 		ssusb->dr_mode = USB_DR_MODE_OTG;
 
 	of_property_read_u32(node, "mediatek,u3p-dis-msk", &ssusb->u3p_dis_msk);
+	ssusb->force_vbus = of_property_read_bool(node, "mediatek,force-vbus");
 
 	if (ssusb->dr_mode == USB_DR_MODE_PERIPHERAL)
 		goto out;

-- 
2.56.1

