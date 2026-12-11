From: Joseph Telaak <joseph@telaak.dev>
Date: Fri, 11 Dec 2026 02:03:14 -0500
Subject: [PATCH 2/2] usb: dwc2: Keep the PHY on for host suspend on the
 SF19A2890
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-dwc2-suspend-irq-v1-2-f1ef86da4a7d@telaak.dev>
References: <20261211-dwc2-suspend-irq-v1-0-f1ef86da4a7d@telaak.dev>
In-Reply-To: <20261211-dwc2-suspend-irq-v1-0-f1ef86da4a7d@telaak.dev>
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Chuanhong Guo <gch981213@gmail.com>, linux-usb@vger.kernel.org, 
 linux-mips@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Joseph Telaak <joseph@telaak.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972595; l=3794;
 i=joseph@telaak.dev; s=20261104; h=from:subject:message-id;
 bh=pJcQi2JbCmDWqVJNRf4/fDIwDKMOtOJPJ9nnzTbkxfY=;
 b=FBb4RUL9mq4qKgA1ptgZNKd3X2FyjOq2atqgS17kQTyBUXAqKrRQ9hqHFM3DLujFdcj71OsRL
 8+fY2mMpsaACWaViQpZOqD/QEEgqhvVmpYdOalxyMPBaa2ZYBnXFXJ1
X-Developer-Key: i=joseph@telaak.dev; a=ed25519;
 pk=oQI+UfddlZ0wK2ac4WKOGNjUl1ZEN8j9ZVFSqEDoNP0=
X-Endpoint-Received: by B4 Relay for joseph@telaak.dev/20261104 with auth_id=1404
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the system suspends in host mode, dwc2_suspend() powers the PHY
off unless a device below the root hub may wake the system. Powering
the SF19A2890's PHY off resets it, and the device on the port is lost:
after resume the port reads disconnected and at full speed. The USB
core then resets the device, and the first transfer after that fails
with -EPROTO until the PHY is power cycled again.

The PHY has to be reset whenever the core is, though. If the PHY stays
out of reset across a dwc2 unbind and bind, the core soft reset in
probe times out. The PHY driver cannot tell the two apart: suspend and
remove both go through __dwc2_lowlevel_hw_disable(), which powers the
PHY off and exits it.

Add a host_keep_phy_on parameter that keeps the PHY, and with it the
core clock, on in host-mode suspend, and set it for the SF19A2890.

On a GL.iNet GL-SFT1200 with a USB stick attached, the stick read back
the same after each of four suspends and after two unbinds and binds of
dwc2, where before it was lost after every suspend. With nothing
attached, five suspends and two unbinds and binds were clean as well.

Fixes: 53150bee132c ("usb: dwc2: Add Siflower SF19A2890 support")
Signed-off-by: Joseph Telaak <joseph@telaak.dev>
---
 drivers/usb/dwc2/core.h    | 7 +++++++
 drivers/usb/dwc2/debugfs.c | 1 +
 drivers/usb/dwc2/hcd.c     | 3 +++
 drivers/usb/dwc2/params.c  | 1 +
 4 files changed, 12 insertions(+)

diff --git a/drivers/usb/dwc2/core.h b/drivers/usb/dwc2/core.h
index 1495bc75447d..55a342fa2711 100644
--- a/drivers/usb/dwc2/core.h
+++ b/drivers/usb/dwc2/core.h
@@ -372,6 +372,12 @@ enum dwc2_ep0_state {
  *			has to be checked on every interrupt.
  *			0 - No
  *			1 - Yes
+ * @host_keep_phy_on:	Specifies whether to keep the PHY powered when the
+ *			system suspends in host mode, for PHYs whose power
+ *			off drops the device on the port.
+ *			0 - No (power it off unless a device may wake the
+ *			    system)
+ *			1 - Yes
  * @lpm:		Enable LPM support.
  *			0 - No
  *			1 - Yes
@@ -472,6 +478,7 @@ struct dwc2_core_params {
 #define DWC2_POWER_DOWN_PARAM_HIBERNATION	2
 	bool no_clock_gating;
 	bool otg_int_unflagged;
+	bool host_keep_phy_on;
 
 	bool lpm;
 	bool lpm_clock_gating;
diff --git a/drivers/usb/dwc2/debugfs.c b/drivers/usb/dwc2/debugfs.c
index 198d92d50f65..9a5a546fd812 100644
--- a/drivers/usb/dwc2/debugfs.c
+++ b/drivers/usb/dwc2/debugfs.c
@@ -704,6 +704,7 @@ static int params_show(struct seq_file *seq, void *v)
 	print_param(seq, p, external_id_pin_ctl);
 	print_param(seq, p, power_down);
 	print_param(seq, p, no_clock_gating);
+	print_param(seq, p, host_keep_phy_on);
 	print_param(seq, p, lpm);
 	print_param(seq, p, lpm_clock_gating);
 	print_param(seq, p, besl);
diff --git a/drivers/usb/dwc2/hcd.c b/drivers/usb/dwc2/hcd.c
index 2d1ae507f0ce..05ec15aa8ba4 100644
--- a/drivers/usb/dwc2/hcd.c
+++ b/drivers/usb/dwc2/hcd.c
@@ -5769,6 +5769,9 @@ bool dwc2_host_can_poweroff_phy(struct dwc2_hsotg *dwc2)
 {
 	struct usb_device *root_hub = dwc2_hsotg_to_hcd(dwc2)->self.root_hub;
 
+	if (dwc2->params.host_keep_phy_on)
+		return false;
+
 	/* If the controller isn't allowed to wakeup then we can power off. */
 	if (!device_may_wakeup(dwc2->dev))
 		return true;
diff --git a/drivers/usb/dwc2/params.c b/drivers/usb/dwc2/params.c
index 5d66b5d701eb..2e03ade12be0 100644
--- a/drivers/usb/dwc2/params.c
+++ b/drivers/usb/dwc2/params.c
@@ -247,6 +247,7 @@ static void dwc2_set_sf19a2890_params(struct dwc2_hsotg *hsotg)
 	p->otg_int_unflagged = true;
 	p->power_down = DWC2_POWER_DOWN_PARAM_NONE;
 	p->no_clock_gating = true;
+	p->host_keep_phy_on = true;
 }
 
 static void dwc2_set_stm32f4x9_fsotg_params(struct dwc2_hsotg *hsotg)

-- 
Git-155)

