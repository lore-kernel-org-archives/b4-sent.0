From: Malcolm Macdonald <malcmacd@gmail.com>
Date: Tue, 08 Dec 2026 08:09:45 +1100
Subject: [PATCH 1/2] usb: dwc2: gadget: NAK OUT endpoints that have no
 request queued
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-dwc2-gadget-fixes-v1-1-1568b806b095@gmail.com>
References: <20261208-dwc2-gadget-fixes-v1-0-1568b806b095@gmail.com>
In-Reply-To: <20261208-dwc2-gadget-fixes-v1-0-1568b806b095@gmail.com>
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, Marek Szyprowski <m.szyprowski@samsung.com>, 
 Malcolm Macdonald <malcmacd@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796677788; l=3784;
 i=malcmacd@gmail.com; s=b4-relay; h=from:subject:message-id;
 bh=O+kWk710M2XrGf+10DAHyX3/20owJ9DA6JKVSr8N/KU=;
 b=ezm1ZWRnM6Jfl0uzxDJ06WK2LiCJZ8ImhUB0uH/4Po8vTAxYJY8PPP9E4uKLvh8YiCaeScH07
 wn7eOWdUI8gBclmnhMMyZTv53pOeBL+PZJ38sa2q1aF05mBrsZit6kx
X-Developer-Key: i=malcmacd@gmail.com; a=ed25519;
 pk=lNfzs8hyfkJEtisQEVZrLloLvayK2UW73syodewlHPE=
X-Endpoint-Received: by B4 Relay for malcmacd@gmail.com/b4-relay with auth_id=1785
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dwc2_hsotg_ep_enable() sets SNAK only for isochronous OUT endpoints,
and in descriptor DMA mode nothing sets it again when the last queued
request of an OUT endpoint completes. Such an endpoint accepts the
host's next packet although no buffer is programmed for it. The packet
stays in the RxFIFO that all OUT endpoints share, and in DMA mode
nothing pops it: RXFLVL stays set and every OUT endpoint, EP0 included,
stops until the core is reset. A USB reset from the host does not
clear it.

This happens whenever a function enables an OUT endpoint and queues
nothing for a while. u_serial queues no OUT request until its tty is
opened, and when the tty is closed it leaves the requests it had queued
and queues no more. With the gadget's tty closed, one byte written to
the host's ttyACM stopped the network of an ECM+ACM gadget (g_cdc), and
so did the 17th packet after the tty had been opened and closed once.
ModemManager writes such bytes by itself, as the port declares AT
commands.

Set SNAK on every OUT endpoint when it is enabled, and again when its
queue runs empty. dwc2_hsotg_start_req() already clears NAK when it
starts a request.

On a core without DCFG.EnDevOutNak (before 2.93a) in descriptor DMA
mode this still leaves a window: a packet that follows the last request
back to back can arrive before the driver's NAK. Buffer DMA sets NAK in
hardware after each OUT transfer.

Tested on an Apple A5 (iPad mini, DWC2 2.72a, out of tree) with g_cdc,
in buffer and descriptor DMA mode: one byte into the never-opened port
and 30 AT commands into a port opened and closed once are refused and
the link stays up (both stopped it before); refused bytes arrive once
the gadget opens the tty; ModemManager's probe, 200 MB of TCP each way
and repeated reconnects pass.

Also tested on a Raspberry Pi Zero 2 W (bcm2835 params, buffer DMA)
with the Raspberry Pi OS 6.18.60 kernel and an ECM+ACM configfs gadget:
one byte into the never-opened port stopped all host-to-device traffic
7 out of 7 times without this patch (built-in driver and a rebuild of
the same source) and 0 out of 5 times with it. ModemManager's probe
alone stopped it once on the built-in driver.

This change was developed with an AI coding assistant (Anthropic's
Claude, run through Hermes Agent): it traced the bug, wrote the fix and
this changelog, and ran the tests described above on the hardware.

Signed-off-by: Malcolm Macdonald <malcmacd@gmail.com>
---
 drivers/usb/dwc2/gadget.c | 15 ++++++++++++++-
 1 file changed, 14 insertions(+), 1 deletion(-)

diff --git a/drivers/usb/dwc2/gadget.c b/drivers/usb/dwc2/gadget.c
index 7ef704568..0744dcf33 100644
--- a/drivers/usb/dwc2/gadget.c
+++ b/drivers/usb/dwc2/gadget.c
@@ -1754,8 +1754,12 @@ static void dwc2_gadget_start_next_request(struct dwc2_hsotg_ep *hs_ep)
 		dwc2_hsotg_start_req(hsotg, hs_ep, hs_req, false);
 		return;
 	}
-	if (!hs_ep->isochronous)
+	if (!hs_ep->isochronous) {
+		/* Nothing queued: NAK until something is, see dwc2_hsotg_ep_enable() */
+		if (!dir_in && hs_ep->index)
+			dwc2_set_bit(hsotg, DOEPCTL(hs_ep->index), DXEPCTL_SNAK);
 		return;
+	}
 
 	if (dir_in) {
 		dev_dbg(hsotg->dev, "%s: No more ISOC-IN requests\n",
@@ -4295,6 +4299,15 @@ static int dwc2_hsotg_ep_enable(struct usb_ep *ep,
 			epctrl |= DXEPCTL_CNAK;
 	}
 
+	/*
+	 * An OUT endpoint must NAK while it has no request, or the core takes
+	 * the host's packet into the shared RxFIFO with nowhere to put it, and
+	 * in DMA mode that stops every OUT endpoint. dwc2_hsotg_start_req()
+	 * clears the NAK when it starts a request.
+	 */
+	if (!dir_in)
+		epctrl |= DXEPCTL_SNAK;
+
 	dev_dbg(hsotg->dev, "%s: write DxEPCTL=0x%08x\n",
 		__func__, epctrl);
 

-- 
2.56.1

