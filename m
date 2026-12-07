From: =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>
Date: Mon, 07 Dec 2026 16:51:56 +0100
Subject: [PATCH] can: peak_usb: ignore the records of a channel that is not
 started
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-peak_usb_not_started-v1-1-ba95ea384ee9@peak-system.fr>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QqEIBBA0V+JeU5Qg1X6lQjRmnZnAwvHIoj+P
 dt9PA/3nsCYCBna6oSEOzEtsUDVFQwfH98oaCwGLfVLaWnEin52GwcXl+w4+5RxFJMy3hprlWw
 ClHRNONHx23b937yFLw75ecF13YZOr4Z4AAAA
X-Change-ID: 20261207-peak_usb_not_started-f17a8788103b
To: Marc Kleine-Budde <mkl@pengutronix.de>, 
 Vincent Mailhol <mailhol@kernel.org>, 
 PEAK-System Linux support <socketcan@peak-system.fr>, 
 Oliver Hartkopp <socketcan@hartkopp.net>, 
 Andri Yngvason <andri.yngvason@marel.com>, 
 Wolfgang Grandegger <wg@grandegger.com>
Cc: linux-can@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796658741; l=10131;
 i=s.grosjean@peak-system.fr; s=20261020; h=from:subject:message-id;
 bh=G27ZVlr/bZTX4hrq0uh4m5djk1eGyvPThV1ObrHK3+8=;
 b=S9KQNl2Re1/kF/eXFk3kv4wpd2r2yd9egac6GoA7//brqs3EwQJOhUNE4axBhnx5Cfhvw12hx
 97T/yuHW/xMDkMjR7DDcT1J01Ll0Ur1oXWIBJmo+2caur7JZS6mVUBF
X-Developer-Key: i=s.grosjean@peak-system.fr; a=ed25519;
 pk=bP7QV2zvvAKAfConZlUOGKGEcXL64SNUpVUm++Ai+/c=
X-Endpoint-Received: by B4 Relay for s.grosjean@peak-system.fr/20261020 with auth_id=1250
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PCAN-USB Pro and PCAN-USB FD decoders only check that the channel a
record is for has a device. They still handle the records of a channel
that is set up but not started:

- since commit fb9ef2260256 ("can: peak_usb: register the netdevs only
  once all channels are set up"), all the channels of an interface are
  set up before any netdev is registered. Once the first netdev is
  registered and opened, its RX URBs may carry a record for a sibling
  whose register_candev() is still running: the decoder then changes the
  state and the statistics of that netdev, or calls can_bus_off() on it,
  while it is being registered;

- after a channel is closed, a bus-off record decoded on the RX URBs of
  an open sibling calls can_bus_off() on it, which re-arms restart_work
  after close_candev() has cancelled it. If the device is then
  unplugged, free_candev() frees the netdev with the work still pending.

Ignore the records of a channel whose PCAN_USB_STATE_STARTED bit is
clear, as the RX callback already does for the channel that owns the
URB. peak_usb_start() sets that bit when the channel is opened, so after
its register_candev() has returned, and peak_usb_ndo_stop() clears it
first. To close the race with a decoder that saw the bit still set,
decode the RX URBs in an RCU read-side critical section and make
peak_usb_ndo_stop() wait for it with synchronize_rcu() before
close_candev().

That wait widens the window, from clear_bit() to the kill of the RX
URBs, in which the RX callback drops whole URBs of the channel being
closed, records of its siblings included: with a sibling receiving 500
frames/s, each close lost about 3 of its frames. As the decoders of the
multi-channel adapters now check the channel of each record, decode
their URBs whatever the state of the channel that owns them, and keep
the owner check for the single-channel adapters.

Found by Sashiko AI review.

Tested on a PCAN-USB Pro FD, a PCAN-USB X6 and a PCAN-USB FD, with a
PCAN-USB Pro (used as sender only): every channel 0 receives 3000 frames
while every channel 1 is opened and closed 30 times. Each channel 0 gets
2998 to 3000 frames, as without this patch (about 2900 without the last
change above). CAN/CAN FD traffic and rmmod with the interfaces up are
OK. These devices could not be made to send records for a channel that
is not started: even the channels left bus-on by another driver send
nothing once peak_usb has probed them.

Link: https://lore.kernel.org/r/179633953785.3146.2072007949033451924@kernel.org
Link: https://lore.kernel.org/r/sashiko-outbox-252922@kernel.org
Fixes: fb9ef2260256 ("can: peak_usb: register the netdevs only once all channels are set up")
Fixes: 0a25e1f4f185 ("can: peak_usb: add support for PEAK new CANFD USB adapters")
Fixes: d8a199355f8f ("can: usb: PEAK-System Technik PCAN-USB Pro specific part")
Signed-off-by: Stéphane Grosjean <s.grosjean@peak-system.fr>
---
This is the separate fix announced in my replies to the Sashiko reviews
of the linux-can-next pull requests of 2026-12-03 (15/23) [1] and
2026-12-06 (17/24) [2]. It applies on top of the tag
linux-can-next-for-7.5-20261206, as the first Fixes: commit is only
there so far.

A correction to [2]: I wrote there that I saw a real adapter send the
records of a channel left bus-on by another driver. That was a wrong
conclusion drawn from another test, where all the channels were opened.
Tested since (see the commit message): once peak_usb has probed the
device, such channels send nothing until they are opened. So the 17/24
case needs a misbehaving device, while the close case of 15/23 does not.

The fix also goes further than announced in [2]: peak_usb_ndo_stop()
waits for the decoders that may still be handling a record for the
channel (synchronize_rcu()), and the RX URBs of the multi-channel
adapters are decoded whatever the state of the channel that owns them,
else that wait made a sibling lose frames on each close.

[1] https://lore.kernel.org/r/20261204092058.21192-2-stephane.grosjean@free.fr
[2] https://lore.kernel.org/r/20261207144535.1551729-1-stephane.grosjean@free.fr

An LLM-based coding assistant was used to analyze the Sashiko reports
and to write this patch and the test scripts. I reviewed the code,
built it and tested it on hardware as described in the commit message,
and I take full responsibility for it.
---
 drivers/net/can/usb/peak_usb/pcan_usb_core.c | 25 +++++++++++++++++++++++--
 drivers/net/can/usb/peak_usb/pcan_usb_fd.c   | 24 ++++++++++++++++++++++++
 drivers/net/can/usb/peak_usb/pcan_usb_pro.c  | 12 ++++++++++++
 3 files changed, 59 insertions(+), 2 deletions(-)

diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_core.c b/drivers/net/can/usb/peak_usb/pcan_usb_core.c
index 95c1454b4116..47e5356d8755 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb_core.c
+++ b/drivers/net/can/usb/peak_usb/pcan_usb_core.c
@@ -13,6 +13,7 @@
 #include <linux/init.h>
 #include <linux/module.h>
 #include <linux/netdevice.h>
+#include <linux/rcupdate.h>
 #include <linux/rtnetlink.h>
 #include <linux/signal.h>
 #include <linux/slab.h>
@@ -263,14 +264,26 @@ static void peak_usb_read_bulk_callback(struct urb *urb)
 
 	/* protect from any incoming empty msgs */
 	if ((urb->actual_length > 0) && (dev->adapter->dev_decode_buf)) {
-		/* handle these kinds of msgs only if _start callback called */
-		if (test_bit(PCAN_USB_STATE_STARTED, &dev->state)) {
+		/* handle these kinds of msgs only if _start callback called.
+		 * The RX URBs of a multi-channel adapter also carry the
+		 * records of the other channels, and its decoders check that
+		 * the channel each record is for is started: decode them
+		 * whatever the state of the channel that owns the URB, else
+		 * the records of its siblings would be dropped while it is
+		 * being opened or closed. peak_usb_ndo_stop() waits for the
+		 * end of this RCU read-side section once its channel is no
+		 * longer started.
+		 */
+		rcu_read_lock();
+		if (dev->adapter->ctrl_count > 1 ||
+		    test_bit(PCAN_USB_STATE_STARTED, &dev->state)) {
 			err = dev->adapter->dev_decode_buf(dev, urb);
 			if (err && net_ratelimit())
 				pcan_dump_mem("received usb message",
 					      urb->transfer_buffer,
 					      urb->actual_length);
 		}
+		rcu_read_unlock();
 	}
 
 resubmit_urb:
@@ -636,6 +649,14 @@ static int peak_usb_ndo_stop(struct net_device *netdev)
 	struct peak_usb_device *dev = netdev_priv(netdev);
 
 	clear_bit(PCAN_USB_STATE_STARTED, &dev->state);
+
+	/* the RX URBs of a sibling channel may be decoding a record for
+	 * this one: wait for them to see that it is no longer started, so
+	 * that no bus-off record re-arms the restart work after
+	 * close_candev() has cancelled it
+	 */
+	synchronize_rcu();
+
 	netif_stop_queue(netdev);
 
 	close_candev(netdev);
diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_fd.c b/drivers/net/can/usb/peak_usb/pcan_usb_fd.c
index cb5c457756da..8a4253ebb8aa 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb_fd.c
+++ b/drivers/net/can/usb/peak_usb/pcan_usb_fd.c
@@ -547,6 +547,12 @@ static int pcan_usb_fd_decode_canmsg(struct pcan_usb_fd_if *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	netdev = dev->netdev;
 
 	if (rx_msg_flags & PUCAN_MSG_EXT_DATA_LEN) {
@@ -622,6 +628,12 @@ static int pcan_usb_fd_decode_status(struct pcan_usb_fd_if *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	pdev = container_of(dev, struct pcan_usb_fd_device, dev);
 	netdev = dev->netdev;
 
@@ -685,6 +697,12 @@ static int pcan_usb_fd_decode_error(struct pcan_usb_fd_if *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	pdev = container_of(dev, struct pcan_usb_fd_device, dev);
 
 	/* keep a trace of tx and rx error counters for later use */
@@ -714,6 +732,12 @@ static int pcan_usb_fd_decode_overrun(struct pcan_usb_fd_if *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	netdev = dev->netdev;
 
 	/* allocate an skb to store the error frame */
diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_pro.c b/drivers/net/can/usb/peak_usb/pcan_usb_pro.c
index 0d014f4c08a7..c85bf7b3cbbb 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb_pro.c
+++ b/drivers/net/can/usb/peak_usb/pcan_usb_pro.c
@@ -561,6 +561,12 @@ static int pcan_usb_pro_handle_canmsg(struct pcan_usb_pro_interface *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	netdev = dev->netdev;
 
 	skb = alloc_can_skb(netdev, &can_frame);
@@ -613,6 +619,12 @@ static int pcan_usb_pro_handle_error(struct pcan_usb_pro_interface *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	netdev = dev->netdev;
 
 	/* nothing should be sent while in BUS_OFF state */

---
base-commit: b5c4c80905a134969ed0170dd6365704ea7bb9b2
change-id: 20261207-peak_usb_not_started-f17a8788103b

Best regards,
-- 
Stéphane Grosjean <s.grosjean@peak-system.fr>

