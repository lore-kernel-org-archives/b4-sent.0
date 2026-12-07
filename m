From: Malcolm Macdonald <malcmacd@gmail.com>
Date: Tue, 08 Dec 2026 08:09:46 +1100
Subject: [PATCH 2/2] usb: dwc2: gadget: return to L0 on resume when no
 low-power state was entered
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-dwc2-gadget-fixes-v1-2-1568b806b095@gmail.com>
References: <20261208-dwc2-gadget-fixes-v1-0-1568b806b095@gmail.com>
In-Reply-To: <20261208-dwc2-gadget-fixes-v1-0-1568b806b095@gmail.com>
To: Thinh Nguyen <Thinh.Nguyen@synopsys.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, Marek Szyprowski <m.szyprowski@samsung.com>, 
 stable@vger.kernel.org, Malcolm Macdonald <malcmacd@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796677788; l=3012;
 i=malcmacd@gmail.com; s=b4-relay; h=from:subject:message-id;
 bh=3MWdi8EP8qJAuhUv7aPoVdKPkvykgVkiGRcg+g2Hj+8=;
 b=TUvTdbBtPEmMHt+k6Yjci8mCQMvEWEIswAfAlE5syg0pPhy7BWUiAdjLIcH8pEyyzeZXP1u3y
 rr0glSm+uBWAsmpltD87JdX6IvnXXeGjvKJjsILCOsTSJdH6eAJ+O/X
X-Developer-Key: i=malcmacd@gmail.com; a=ed25519;
 pk=lNfzs8hyfkJEtisQEVZrLloLvayK2UW73syodewlHPE=
X-Endpoint-Received: by B4 Relay for malcmacd@gmail.com/b4-relay with auth_id=1785
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit c4a0f7a6ab54 ("usb: dwc2: Skip clock gating on Samsung
SoCs"), a core with power_down = DWC2_POWER_DOWN_PARAM_NONE and
no_clock_gating set (the s3c6400, rk and socfpga-agilex params) enters
no low-power state on USB suspend: dwc2_handle_usb_suspend_intr() sets
lx_state to DWC2_L2 and calls the gadget's suspend, nothing more. But
the wakeup handler leaves L2 only by exiting partial power down or clock
gating, so on these cores lx_state stays DWC2_L2 after the host resumes
the bus, and the gadget's resume is never called.

In L2, dwc2_hsotg_ep_queue() refuses every request with -EAGAIN. The
reply to the GET_STATUS the host sends after the resume fails:

  dwc2_hsotg_send_reply: cannot queue req
  dwc2_hsotg_process_req_status: failed to send reply
  dwc2_hsotg_enqueue_setup: failed queue (-11)

and u_ether keeps its tx queue stopped: gether_suspend() set
is_suspend, which only gether_resume() clears. A Linux host recovers by
resetting the device after the failed GET_STATUS; a host that does not
reset is left with a gadget that does not work until it is reconnected.

When neither exit path ran, set lx_state to DWC2_L0 and call the
gadget's resume, in that order, so that the resume callback can queue
requests.

Reproduced on an Apple A5 (iPad mini, DWC2 2.72a, out of tree, with the
same params) by runtime-suspending its USB device from a Linux host.
Also reproduced on a Raspberry Pi Zero 2 W (bcm2835 params,
power_down NONE) with no_clock_gating forced on, Raspberry Pi OS 6.18.60
kernel: the errors above and a host reset after 3 out of 3 resumes
without this patch, none in 3 with it. With the board's own params,
which use clock gating, both pass.

This change was developed with an AI coding assistant (Anthropic's
Claude, run through Hermes Agent): it traced the bug, wrote the fix and
this changelog, and ran the tests described above on the hardware.

Fixes: c4a0f7a6ab54 ("usb: dwc2: Skip clock gating on Samsung SoCs")
Cc: stable@vger.kernel.org
Signed-off-by: Malcolm Macdonald <malcmacd@gmail.com>
---
 drivers/usb/dwc2/core_intr.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/usb/dwc2/core_intr.c b/drivers/usb/dwc2/core_intr.c
index e7bb9709c..6af790acc 100644
--- a/drivers/usb/dwc2/core_intr.c
+++ b/drivers/usb/dwc2/core_intr.c
@@ -447,6 +447,16 @@ static void dwc2_handle_wakeup_detected_intr(struct dwc2_hsotg *hsotg)
 			    DWC2_POWER_DOWN_PARAM_NONE && hsotg->bus_suspended &&
 			    !hsotg->params.no_clock_gating)
 				dwc2_gadget_exit_clock_gating(hsotg, 0);
+
+			/*
+			 * No low-power state was entered on suspend (power_down
+			 * NONE with no_clock_gating): leave L2 here, before the
+			 * gadget's resume, which may queue requests.
+			 */
+			if (hsotg->lx_state == DWC2_L2 && !hsotg->in_ppd) {
+				hsotg->lx_state = DWC2_L0;
+				call_gadget(hsotg, resume);
+			}
 		} else {
 			/* Change to L0 state */
 			hsotg->lx_state = DWC2_L0;

-- 
2.56.1

