From: =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>
Date: Thu, 17 Dec 2026 15:00:54 +0100
Subject: [PATCH v12 08/15] can: peak_usb: register the netdevs only once
 all channels are set up
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-canfd_check_channel_idx-v12-8-adc1da3ca7b8@peak-system.fr>
References: <20261217-canfd_check_channel_idx-v12-0-adc1da3ca7b8@peak-system.fr>
In-Reply-To: <20261217-canfd_check_channel_idx-v12-0-adc1da3ca7b8@peak-system.fr>
To: Marc Kleine-Budde <mkl@pengutronix.de>, 
 Vincent Mailhol <mailhol@kernel.org>, 
 Wolfgang Grandegger <wg@grandegger.com>, 
 =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>, 
 Dan Carpenter <error27@gmail.com>, Lukas Magel <lukas.magel@posteo.net>
Cc: linux-can@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Tristan Madani <tristmd@gmail.com>, 
 Tristan Madani <tristan@talencesecurity.com>, 
 =?utf-8?q?Stefan_G=C3=BCnther?= <stefangun@pm.me>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797516061; l=18394;
 i=s.grosjean@peak-system.fr; s=20261020; h=from:subject:message-id;
 bh=Fl24CvNF7/r4IRVugE3yyzhReTn9sJJRLSV+oE2UfiI=;
 b=TSerX/9IKwheDAV21hR+lUAOEm2b+QkW+aWdAZgDVt3MdFt99inbgvk4cWZWBj0q2qXGwoe9S
 oz2XBGWZ4ulD8Ezuo/gtZqyxv/baYijPYB5hv0UvtBN6Pr0E8vs55CE
X-Developer-Key: i=s.grosjean@peak-system.fr; a=ed25519;
 pk=bP7QV2zvvAKAfConZlUOGKGEcXL64SNUpVUm++Ai+/c=
X-Endpoint-Received: by B4 Relay for s.grosjean@peak-system.fr/20261020 with auth_id=1250
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

peak_usb_create_dev() registers the netdev of a channel before calling
dev_init(), dev_set_bus() and dev_get_can_channel_id(). Userspace can
therefore open or configure the netdev while the channel is still being
initialized, outside of rtnl_lock():

- peak_usb_ndo_open() may run before dev_init() has set up the adapter
  private data, e.g. pdev->usb_if, which is then dereferenced while
  still NULL by pcan_usb_pro_start() or pcan_usb_fd_start();
- the commands sent by the open or bittiming callbacks may race with
  the ones sent by dev_init() on the same command buffer;
- dev_set_bus(dev, 0) may switch the controller off right after
  peak_usb_ndo_open() has started it.

On multi-channel adapters, the same applies to the channels already
created while a sibling is being initialized, since they share the
interface resources: on PCAN-USB Pro FD and PCAN-USB X6, the command
buffer and the firmware info used by the sibling init, and the
ctrlmode copied from the first channel.

Moreover, if dev_init() or dev_set_bus() fails, the adapter private
data is released before unregister_candev(), which closes the netdev
if it has been opened in the meantime, and then accesses the released
data (interface object and, on the CAN FD adapters, command buffer).

Register the netdevs in peak_usb_probe(), only once all the channels of
the interface have been initialized, and only unregister (and report as
removed) the registered ones in peak_usb_disconnect(). Since no netdev
is registered while the channels are being created, there is no RX to
stop anymore when creating a channel fails. If registering a netdev
fails, peak_usb_disconnect() still stops RX on the channels already
registered, which may have been opened in the meantime. Since the
channel id is now read before the netdev is registered, PCAN-USB reports
a failure to read it with dev_err() instead of netdev_err(). The command
helpers of the three adapters, used by dev_init(), dev_set_bus() and this
read, still log with netdev_err() and so print "(unnamed net_device)" if
they fail during probe: converting them is a cosmetic change left for a
separate linux-can-next patch.

Registering the netdevs only at the end exposes another window: all
the channels of an interface are now set up before the first netdev is
registered, so once that netdev is opened, its RX URBs may carry a
record for a sibling whose register_candev() is still running. The
PCAN-USB Pro and PCAN-USB FD decoders only check that the channel a
record is for has a device, so they would change the state and the
statistics of that netdev, or call can_bus_off() on it, while it is
being registered. The same check also misses a channel that has been
closed: a bus-off record decoded on the RX URBs of an open sibling calls
can_bus_off() on it, which re-arms restart_work after close_candev() has
cancelled it, and if the device is then unplugged, free_candev() frees
the netdev with the work still pending.

Ignore the records of a channel whose PCAN_USB_STATE_STARTED bit is
clear, as the RX callback already does for the channel that owns the
URB. peak_usb_ndo_stop() clears that bit first, and peak_usb_start() now
sets it only at the very end of a successful open, so after its
register_candev() has returned. It used to set it before switching the
bus on, and left it set if that failed: since ndo_stop is never called
for a netdev whose open failed, the decoders would then have handled the
records of a closed channel, the very case described above. The records
received between bus on and the end of peak_usb_start() are now dropped,
like the ones received before the open. To close the race with a
decoder that saw the bit still set, decode the RX URBs in an RCU
read-side critical section and make peak_usb_ndo_stop() wait for it with
synchronize_net() before close_candev(). peak_usb_start() sets the bit
after a full barrier and the readers use test_bit_acquire(), so that a
decoder that sees the channel started also sees what dev_start() did
(e.g. the cached error counters reset by pcan_usb_fd_start()) and the
CAN_STATE_ERROR_ACTIVE state.

peak_usb_ndo_stop() also kills the RX URBs of the channel right after
clearing the bit. The RX callback drops the URBs of a channel that is
not started, though on a multi-channel adapter they also carry the
records of its siblings: killing them at once keeps that window as short
as before, instead of letting it last the whole grace period.

Found by Sashiko AI review.

Tested with this series built against a 7.0 kernel, on a PCAN-USB X6 (3
devices), a PCAN-USB FD and a PCAN-USB Pro FD, with a PCAN-USB Pro as
sender, 0 BUG/WARN:
- each channel 0 receives 3000 frames while its sibling channel 1 is
  opened and closed 30 times: 27 frames lost over 480 closes in 4 runs,
  18 without the STARTED checks (2 to 10 per run either way), slowest
  close 3-5 ms;
- each channel 0 opened and closed 30 times with its sibling down, i.e.
  150 first opens of a device (time reference reset) under traffic;
- CAN and CAN FD data on all channels, rmmod with the interfaces up.
The races themselves were not reproduced: their windows are too small.
The failed open was tested with a test-only hook that fails the open of
every channel 1 (Pro FD and X6) with -EIO right after a successful bus
on, their channel 0 being up, and a PCAN-PCIe FD as sender: without the
fix, each closed channel 1 still got the 1000 frames sent on the bus and
its CAN state went to ERROR-ACTIVE; with it, it got none and stayed
STOPPED, then reopened normally.

Link: https://lore.kernel.org/r/179633953785.3146.2072007949033451924@kernel.org
Link: https://lore.kernel.org/r/sashiko-outbox-252922@kernel.org
Link: https://lore.kernel.org/r/179713761617.3133.10991727130789855106@kernel.org
Link: https://lore.kernel.org/r/179713761896.3133.14123232738441270694@kernel.org
Fixes: bb4785551f64 ("can: usb: PEAK-System Technik USB adapters driver core")
Fixes: 0a25e1f4f185 ("can: peak_usb: add support for PEAK new CANFD USB adapters")
Fixes: d8a199355f8f ("can: usb: PEAK-System Technik PCAN-USB Pro specific part")
Signed-off-by: Stéphane Grosjean <s.grosjean@peak-system.fr>
---
 drivers/net/can/usb/peak_usb/pcan_usb.c      |   8 +-
 drivers/net/can/usb/peak_usb/pcan_usb_core.c | 106 +++++++++++++++++++--------
 drivers/net/can/usb/peak_usb/pcan_usb_core.h |   1 +
 drivers/net/can/usb/peak_usb/pcan_usb_fd.c   |  24 ++++++
 drivers/net/can/usb/peak_usb/pcan_usb_pro.c  |  12 +++
 5 files changed, 118 insertions(+), 33 deletions(-)

diff --git a/drivers/net/can/usb/peak_usb/pcan_usb.c b/drivers/net/can/usb/peak_usb/pcan_usb.c
index 5dfc2292362d..479f75e1d2a2 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb.c
+++ b/drivers/net/can/usb/peak_usb/pcan_usb.c
@@ -390,9 +390,13 @@ static int pcan_usb_get_can_channel_id(struct peak_usb_device *dev, u32 *can_ch_
 	int err;
 
 	err = pcan_usb_wait_rsp(dev, PCAN_USB_CMD_DEVID, PCAN_USB_GET, args);
+	/* dev_err() rather than netdev_err() for this message: this is also
+	 * called during probe, before the netdev is registered (the command
+	 * helpers, e.g. pcan_usb_wait_rsp(), are not converted yet)
+	 */
 	if (err)
-		netdev_err(dev->netdev, "getting can channel id failure: %d\n", err);
-
+		dev_err(dev->netdev->dev.parent,
+			"getting can channel id failure: %d\n", err);
 	else
 		*can_ch_id = args[0];
 
diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_core.c b/drivers/net/can/usb/peak_usb/pcan_usb_core.c
index 4d508c68de2c..2b2ffa2f908f 100644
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
@@ -263,14 +264,21 @@ static void peak_usb_read_bulk_callback(struct urb *urb)
 
 	/* protect from any incoming empty msgs */
 	if ((urb->actual_length > 0) && (dev->adapter->dev_decode_buf)) {
-		/* handle these kinds of msgs only if _start callback called */
-		if (test_bit(PCAN_USB_STATE_STARTED, &dev->state)) {
+		/* handle these kinds of msgs only if _start callback called.
+		 * The decoders of the multi-channel adapters also check that
+		 * the channel each record is for is started, and
+		 * peak_usb_ndo_stop() waits for the end of this RCU read-side
+		 * section once its channel is no longer started.
+		 */
+		rcu_read_lock();
+		if (test_bit_acquire(PCAN_USB_STATE_STARTED, &dev->state)) {
 			err = dev->adapter->dev_decode_buf(dev, urb);
 			if (err)
 				pcan_dump_mem("received usb message",
 					      urb->transfer_buffer,
 					      urb->transfer_buffer_length);
 		}
+		rcu_read_unlock();
 	}
 
 resubmit_urb:
@@ -539,8 +547,6 @@ static int peak_usb_start(struct peak_usb_device *dev)
 			goto err_adapter;
 	}
 
-	set_bit(PCAN_USB_STATE_STARTED, &dev->state);
-
 	/* can set bus on now */
 	if (dev->adapter->dev_set_bus) {
 		err = dev->adapter->dev_set_bus(dev, 1);
@@ -550,6 +556,16 @@ static int peak_usb_start(struct peak_usb_device *dev)
 
 	dev->can.state = CAN_STATE_ERROR_ACTIVE;
 
+	/* mark the channel started only once its open can no longer fail,
+	 * so that the decoders never handle the records of a channel whose
+	 * open has failed (the records received until then are dropped, as
+	 * before the open). Make what dev_start() did and the state above
+	 * visible to the RX decoders before they see this channel started
+	 * (paired with test_bit_acquire()).
+	 */
+	smp_mb__before_atomic();
+	set_bit(PCAN_USB_STATE_STARTED, &dev->state);
+
 	return 0;
 
 err_adapter:
@@ -637,6 +653,20 @@ static int peak_usb_ndo_stop(struct net_device *netdev)
 	struct peak_usb_device *dev = netdev_priv(netdev);
 
 	clear_bit(PCAN_USB_STATE_STARTED, &dev->state);
+
+	/* the RX callback drops the URBs of a channel that is not started,
+	 * though on a multi-channel adapter they also carry the records of
+	 * the other channels: kill them right away
+	 */
+	usb_kill_anchored_urbs(&dev->rx_submitted);
+
+	/* the RX URBs of a sibling channel may be decoding a record for
+	 * this one: wait for them to see that it is no longer started, so
+	 * that no bus-off record re-arms the restart work after
+	 * close_candev() has cancelled it
+	 */
+	synchronize_net();
+
 	netif_stop_queue(netdev);
 
 	close_candev(netdev);
@@ -1007,15 +1037,6 @@ static int peak_usb_create_dev(const struct peak_usb_adapter *peak_usb_adapter,
 	SET_NETDEV_DEV(netdev, &intf->dev);
 	netdev->dev_id = ctrl_idx;
 
-	err = register_candev(netdev);
-	if (err) {
-		dev_err(&intf->dev, "couldn't register CAN device: %d\n", err);
-		goto lbl_restore_intf_data;
-	}
-
-	if (dev->prev_siblings)
-		(dev->prev_siblings)->next_siblings = dev;
-
 	/* keep hw revision into the netdevice */
 	tmp16 = le16_to_cpu(usb_dev->descriptor.bcdDevice);
 	dev->device_rev = tmp16 >> 8;
@@ -1023,7 +1044,7 @@ static int peak_usb_create_dev(const struct peak_usb_adapter *peak_usb_adapter,
 	if (dev->adapter->dev_init) {
 		err = dev->adapter->dev_init(dev);
 		if (err)
-			goto lbl_unregister_candev;
+			goto lbl_restore_intf_data;
 	}
 
 	/* set bus off */
@@ -1036,25 +1057,15 @@ static int peak_usb_create_dev(const struct peak_usb_adapter *peak_usb_adapter,
 	/* get CAN channel id early */
 	dev->adapter->dev_get_can_channel_id(dev, &dev->can_channel_id);
 
-	netdev_info(netdev, "attached to %s channel %u (device 0x%08X)\n",
-		    peak_usb_adapter->name, ctrl_idx, dev->can_channel_id);
+	if (dev->prev_siblings)
+		(dev->prev_siblings)->next_siblings = dev;
 
 	return 0;
 
 adap_dev_free:
-	/* the whole interface is released when probing a channel fails:
-	 * stop RX on this channel, which may already be open, and on the
-	 * channels already created, since their RX URBs may carry records
-	 * for this one.
-	 */
-	peak_usb_stop_rx(dev);
-
 	if (dev->adapter->dev_free)
 		dev->adapter->dev_free(dev);
 
-lbl_unregister_candev:
-	unregister_candev(netdev);
-
 lbl_restore_intf_data:
 	usb_set_intfdata(intf, dev->prev_siblings);
 	kfree(dev->cmd_buf);
@@ -1079,11 +1090,15 @@ static void peak_usb_disconnect(struct usb_interface *intf)
 	for (dev = usb_get_intfdata(intf); dev; dev = dev_prev_siblings) {
 		struct net_device *netdev = dev->netdev;
 		char name[IFNAMSIZ];
+		bool registered;
 
 		dev_prev_siblings = dev->prev_siblings;
 		strscpy(name, netdev->name, IFNAMSIZ);
 
-		unregister_candev(netdev);
+		/* on probe error, some netdevs may not be registered yet */
+		registered = test_bit(PCAN_USB_STATE_REGISTERED, &dev->state);
+		if (registered)
+			unregister_candev(netdev);
 
 		kfree(dev->cmd_buf);
 		dev->next_siblings = NULL;
@@ -1091,7 +1106,8 @@ static void peak_usb_disconnect(struct usb_interface *intf)
 			dev->adapter->dev_free(dev);
 
 		free_candev(netdev);
-		dev_info(&intf->dev, "%s removed\n", name);
+		if (registered)
+			dev_info(&intf->dev, "%s removed\n", name);
 	}
 
 	usb_set_intfdata(intf, NULL);
@@ -1104,6 +1120,7 @@ static int peak_usb_probe(struct usb_interface *intf,
 			  const struct usb_device_id *id)
 {
 	const struct peak_usb_adapter *peak_usb_adapter;
+	struct peak_usb_device *dev;
 	int i, err = -ENOMEM;
 
 	/* get corresponding PCAN-USB adapter */
@@ -1118,13 +1135,40 @@ static int peak_usb_probe(struct usb_interface *intf,
 
 	for (i = 0; i < peak_usb_adapter->ctrl_count; i++) {
 		err = peak_usb_create_dev(peak_usb_adapter, intf, i);
+		if (err)
+			goto lbl_disconnect;
+	}
+
+	/* register the netdevs only once all the channels are set up: the
+	 * channels of an interface share resources (command buffer, firmware
+	 * info, ctrlmode copied from the 1st channel...) that must not be
+	 * used through a netdev while a sibling is being initialized.
+	 */
+	for (dev = usb_get_intfdata(intf); dev->prev_siblings;
+	     dev = dev->prev_siblings)
+		;
+
+	for (; dev; dev = dev->next_siblings) {
+		err = register_candev(dev->netdev);
 		if (err) {
-			/* deregister already created devices */
-			peak_usb_disconnect(intf);
-			break;
+			dev_err(&intf->dev, "couldn't register CAN device: %d\n",
+				err);
+			goto lbl_disconnect;
 		}
+		set_bit(PCAN_USB_STATE_REGISTERED, &dev->state);
+
+		netdev_info(dev->netdev,
+			    "attached to %s channel %u (device 0x%08X)\n",
+			    peak_usb_adapter->name, dev->ctrl_idx,
+			    dev->can_channel_id);
 	}
 
+	return 0;
+
+lbl_disconnect:
+	/* unregister (if needed) and free already created devices */
+	peak_usb_disconnect(intf);
+
 	return err;
 }
 
diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_core.h b/drivers/net/can/usb/peak_usb/pcan_usb_core.h
index 234d20f81154..bed2b3c70f82 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb_core.h
+++ b/drivers/net/can/usb/peak_usb/pcan_usb_core.h
@@ -108,6 +108,7 @@ struct peak_tx_urb_context {
  */
 #define PCAN_USB_STATE_CONNECTED	0
 #define PCAN_USB_STATE_STARTED		1
+#define PCAN_USB_STATE_REGISTERED	2
 
 /* PEAK-System USB device */
 struct peak_usb_device {
diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_fd.c b/drivers/net/can/usb/peak_usb/pcan_usb_fd.c
index 43c16e743c15..1acc82b055a8 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb_fd.c
+++ b/drivers/net/can/usb/peak_usb/pcan_usb_fd.c
@@ -547,6 +547,12 @@ static int pcan_usb_fd_decode_canmsg(struct pcan_usb_fd_if *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit_acquire(PCAN_USB_STATE_STARTED, &dev->state))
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
+	if (!test_bit_acquire(PCAN_USB_STATE_STARTED, &dev->state))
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
+	if (!test_bit_acquire(PCAN_USB_STATE_STARTED, &dev->state))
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
+	if (!test_bit_acquire(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	netdev = dev->netdev;
 
 	/* allocate an skb to store the error frame */
diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_pro.c b/drivers/net/can/usb/peak_usb/pcan_usb_pro.c
index 9e2f48683a9d..a06d4b2aaa96 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb_pro.c
+++ b/drivers/net/can/usb/peak_usb/pcan_usb_pro.c
@@ -549,6 +549,12 @@ static int pcan_usb_pro_handle_canmsg(struct pcan_usb_pro_interface *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit_acquire(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	netdev = dev->netdev;
 
 	skb = alloc_can_skb(netdev, &can_frame);
@@ -601,6 +607,12 @@ static int pcan_usb_pro_handle_error(struct pcan_usb_pro_interface *usb_if,
 	if (!dev)
 		return -EINVAL;
 
+	/* ignore the records of a channel that is not started: not opened
+	 * yet (maybe not even registered) or already closed
+	 */
+	if (!test_bit_acquire(PCAN_USB_STATE_STARTED, &dev->state))
+		return 0;
+
 	netdev = dev->netdev;
 
 	/* nothing should be sent while in BUS_OFF state */

-- 
2.53.0

