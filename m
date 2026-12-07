From: Malcolm Macdonald <malcmacd@gmail.com>
Date: Tue, 08 Dec 2026 08:10:24 +1100
Subject: [PATCH] usb: gadget: u_ether: Clear stale is_suspend flag on
 connect
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-u_ether-stale-suspend-v1-1-b761db6bfda5@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBG4auQWTsJtIDGqxhjCvzAGFNJpzUmh
 LtbYfkt3ltJEQRK12KlgI+ovH1GdSqon52fwDJkkylNW5nywumBOCOwRvcCa9IFfmAL1M62jcV
 4ptwuAaN89+/tflhT90Qf/zPath8Szvm+eQAAAA==
X-Change-ID: 20261208-u_ether-stale-suspend-3ee4a3653ef7
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Neill Kapron <nkapron@google.com>
Cc: linux-usb@vger.kernel.org, Elson Roy Serrao <quic_eserrao@quicinc.com>, 
 stable@vger.kernel.org, Malcolm Macdonald <malcmacd@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796677826; l=3675;
 i=malcmacd@gmail.com; s=b4-relay; h=from:subject:message-id;
 bh=2Scqv89xOLVbxaTNEUgtVFAdl4/iVEeYTMNsK3LZLDA=;
 b=Oi8TK9MNzA4/AYOPmLK1KdPbkB9WiMtHQ29qK5L73Mlz2EDqMXCtgRpluK+5V3qJgYlNPdKJm
 88sMoXuowmeA7RyOO3zN/qVJgIQj1Lr7mOyNkeiqNTGcxeWDCpBnJ+H
X-Developer-Key: i=malcmacd@gmail.com; a=ed25519;
 pk=lNfzs8hyfkJEtisQEVZrLloLvayK2UW73syodewlHPE=
X-Endpoint-Received: by B4 Relay for malcmacd@gmail.com/b4-relay with auth_id=1785
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

gether_suspend() sets link->is_suspend on every bus suspend, also while
the link is down, and only gether_resume() and gether_disconnect() clear
it. f_ecm calls gether_disconnect() from ecm_disable() only when the
data endpoints are enabled, that is, only when the host had selected
alternate setting 1 of the data interface.

So if the bus suspends while the data interface is at alt 0, and the
host then resets the device instead of resuming it, the flag survives
the reset. When the host enumerates the device again and selects alt 1,
gether_connect() starts the link with is_suspend still set.
eth_start_xmit() then stops the queue and returns NETDEV_TX_BUSY for
the first packet, and the wakeup it requests cannot help because the
bus is not suspended: the gadget sends no network traffic until the
host happens to suspend and resume the bus.

This is the normal sequence when the host computer boots with the
gadget attached: the firmware enumerates the device without using the
network, the bus goes idle during the hand-over, and the OS resets the
device. It can also be reproduced on a running Linux host by unbinding
cdc_ether (which selects alt 0), letting the device runtime-suspend and
toggling the port's "disable" attribute.

The host selects the alternate setting with a control request, so the
bus is active whenever gether_connect() runs. Clear the flag there.

Tested on an out-of-tree board (Apple A5, dwc2 at high speed, ECM + ACM
composite gadget) running 6.12, whose u_ether code is the same in this
area: with the reproduction above, the network stayed dead (0 of 10
pings answered) until a bus suspend and resume; with this patch it
answered at once (10 of 10).

Also tested on a Raspberry Pi Zero 2 W (dwc2, ECM + ACM configfs gadget)
with the Raspberry Pi OS 6.18.60 kernel and the same reproduction: the
network stayed dead 4 out of 4 times without this patch (the kernel's own
module and a rebuild of the same source), and answered 3 out of 3 times
with it.

This change was developed with an AI coding assistant (Anthropic's
Claude, run through Hermes Agent): it traced the bug, wrote the fix and
this changelog, and ran the tests described above on the hardware.

Fixes: 0a1af6dfa077 ("usb: gadget: f_ecm: Add suspend/resume and remote wakeup support")
Cc: stable@vger.kernel.org
Signed-off-by: Malcolm Macdonald <malcmacd@gmail.com>
---
Not done: runtime tests were on 6.12 (Apple A5, out of tree) and
6.18.60 (Raspberry Pi OS on a Pi Zero 2 W), not on usb-next. On usb-next
(d6ed2c3c5bb6) the change was only compile-tested: x86_64, W=1, no new
warnings. USB 3 function suspend (func_suspended) is not tested: both
boards are high speed only.
---
 drivers/usb/gadget/function/u_ether.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/usb/gadget/function/u_ether.c b/drivers/usb/gadget/function/u_ether.c
index 1e93cbdfa..648a202ab 100644
--- a/drivers/usb/gadget/function/u_ether.c
+++ b/drivers/usb/gadget/function/u_ether.c
@@ -1179,6 +1179,12 @@ struct net_device *gether_connect(struct gether *link)
 
 		spin_lock(&dev->lock);
 		dev->port_usb = link;
+		/*
+		 * The host has just selected this link, so the bus is active:
+		 * drop an is_suspend left by a bus suspend that came while the
+		 * link was down and was followed by a reset, not a resume.
+		 */
+		link->is_suspend = false;
 		if (netif_running(dev->net)) {
 			if (link->open)
 				link->open(link);

---
base-commit: d6ed2c3c5bb60dc173b2edf38044695b6aefedd2
change-id: 20261208-u_ether-stale-suspend-3ee4a3653ef7

Best regards,
--  
Malcolm Macdonald <malcmacd@gmail.com>

