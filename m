From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 16:46:29 +0000
Subject: [PATCH 6.6.y] net: usb: ipheth: fix carrier_work UAF on disconnect
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-iphwq-66-v1-1-d9736d638845@certik.com>
X-B4-Tracking: v=1; b=H4sIAGR6HWsC/zWMywrCMBAAf6Xs2VQTcSn+ivSQx8asSFKT+qL03
 00UjzMMs0ChzFTg2C2Q6cGFU6wgNx3YoOOZBLvKoHYKpZJK8BSeN4Eo9n5QB6dJ+gGh5lMmz6/
 v6gTYY/+G8afL3VzIzm3TQqMLCZN1tKGpQtHNKV1F89v/Htb1Ayx6nPecAAAA
X-Change-ID: 20261212-iphwq-66-3f825dae1f86
To: stable@vger.kernel.org
Cc: doruk@0sec.ai, kuba@kernel.org, netdev@vger.kernel.org, 
 linux-usb@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797093988; l=6621;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=KdF79yo7OEPca487f61SZ2tb1RBwDFA4TP6pbvrwpN4=;
 b=sSEHjTRSblZeCaXkONLf3xkWF2bI5yDotqc1+QWq06CSH3mgaS4ALolig9MDqDfypQSZhB4hw
 ta9kGwxpKcbB/6DQW+36siAaXpJlaKO1cx/oxi4z3svgSYC0QXDSJuL
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Doruk Tan Ozturk <doruk@0sec.ai>

commit fde39b8a521780391fb4e5bda2c0aa4928947f12 upstream.

ipheth_sndbulk_callback() re-arms the carrier-check work on any
non-zero URB status:

	else
		schedule_delayed_work(&dev->carrier_work, 0);

Nothing ties that to the interface being up, so the work can be armed
again after ipheth_close() has already drained it, and stay armed
until the netdev whose private area embeds it is freed.

On unplug with a TX URB in flight, ipheth_disconnect() drains the work
through unregister_netdev() -> ipheth_close() ->
cancel_delayed_work_sync() and only then calls ipheth_kill_urbs().
usb_kill_urb() completes the in-flight TX URB with -ENOENT, so
ipheth_sndbulk_callback() runs after the drain and re-arms
carrier_work.

The same completion also re-arms the work if the interface is only
brought down while a TX URB is in flight, and
ipheth_carrier_check_work() then keeps re-queueing itself once a
second. unregister_netdev() does not call ipheth_close() for an
already-down interface, so nothing drains it on the later unplug
either.

In both cases free_netdev() frees the netdev while carrier_work is
still pending, and ipheth_carrier_check_work() dereferences freed
memory.

Tie the work to the interface state instead of chasing the completion:
disable it in ipheth_close() and enable it in ipheth_open(), so a
schedule_delayed_work() from the URB completion is a no-op whenever
the interface is not up. disable_delayed_work_sync() also waits for a
running instance, so it fully replaces the cancel_delayed_work_sync()
it takes the place of. The work starts out disabled in ipheth_probe()
so the enable/disable counts balance from the first open.

Reproduced under KASAN on linux-next (next-20260731) with dummy_hcd and
raw-gadget standing in for the device, driving the second path above (the
interface is already down, so unregister_netdev() does not call
ipheth_close()): 15 of 15 unpatched boots report a slab-use-after-free in
__run_timers(), freed by ipheth_disconnect() and re-armed from
ipheth_sndbulk_callback() via queue_delayed_work_on(). The
same trigger on a kernel differing only by this patch reports 0 of 15,
and the carrier check still functions across open/close cycles.

The reproducer needs an attached USB device that stops draining bulk OUT,
plus a link down and unplug, driven as root. It is not a privilege
boundary crossing and no exploit primitive was developed.

Found by 0sec (https://0sec.ai).

Fixes: bb1b40c7cb86 ("usbnet: ipheth: prevent TX queue timeouts when device not ready")
Cc: stable@vger.kernel.org
Signed-off-by: Doruk Tan Ozturk <doruk@0sec.ai>
Link: https://patch.msgid.link/20260802120602.42595-1-doruk@0sec.ai
Signed-off-by: Jakub Kicinski <kuba@kernel.org>
[ adapted to 6.6.y: serialize TX rearming with close on old workqueues ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.6.y has no disable_delayed_work()/enable_delayed_work(), so this
keeps upstream's open/close gate with a flag under a spinlock instead:
ipheth_close() clears it before cancel_delayed_work_sync(),
ipheth_open() sets it before arming the work, and the TX error path
only re-arms the work while it is set. The flag starts cleared in the
zeroed netdev allocation.

Tested on v6.6.164: W=1 builds of drivers/net/usb/ipheth.o with
CONFIG_USB_IPHETH=y, base vs patched, no new warnings. Base and patched
kernels boot under QEMU/KVM with the driver registered; no device was
attached, so the disconnect race itself was not reproduced.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/net/usb/ipheth.c | 23 +++++++++++++++++++----
 1 file changed, 19 insertions(+), 4 deletions(-)

diff --git a/drivers/net/usb/ipheth.c b/drivers/net/usb/ipheth.c
index a19789b571905..b181425acc9f2 100644
--- a/drivers/net/usb/ipheth.c
+++ b/drivers/net/usb/ipheth.c
@@ -113,6 +113,8 @@ struct ipheth_device {
 	u8 bulk_in;
 	u8 bulk_out;
 	struct delayed_work carrier_work;
+	spinlock_t carrier_lock; /* protects carrier_work_enabled */
+	bool carrier_work_enabled;
 	bool confirmed_pairing;
 	int (*rcvbulk_callback)(struct urb *urb);
 	size_t rx_buf_len;
@@ -339,6 +341,7 @@ static void ipheth_rcvbulk_callback(struct urb *urb)
 static void ipheth_sndbulk_callback(struct urb *urb)
 {
 	struct ipheth_device *dev;
+	unsigned long flags;
 	int status = urb->status;
 
 	dev = urb->context;
@@ -352,11 +355,14 @@ static void ipheth_sndbulk_callback(struct urb *urb)
 		dev_err(&dev->intf->dev, "%s: urb status: %d\n",
 		__func__, status);
 
-	if (status == 0)
+	if (status == 0) {
 		netif_wake_queue(dev->net);
-	else
-		// on URB error, trigger immediate poll
-		schedule_delayed_work(&dev->carrier_work, 0);
+	} else {
+		spin_lock_irqsave(&dev->carrier_lock, flags);
+		if (dev->carrier_work_enabled)
+			schedule_delayed_work(&dev->carrier_work, 0);
+		spin_unlock_irqrestore(&dev->carrier_lock, flags);
+	}
 }
 
 static int ipheth_carrier_set(struct ipheth_device *dev)
@@ -478,6 +484,7 @@ static int ipheth_open(struct net_device *net)
 {
 	struct ipheth_device *dev = netdev_priv(net);
 	struct usb_device *udev = dev->udev;
+	unsigned long flags;
 	int retval = 0;
 
 	usb_set_interface(udev, IPHETH_INTFNUM, IPHETH_ALT_INTFNUM);
@@ -490,6 +497,9 @@ static int ipheth_open(struct net_device *net)
 	if (retval)
 		return retval;
 
+	spin_lock_irqsave(&dev->carrier_lock, flags);
+	dev->carrier_work_enabled = true;
+	spin_unlock_irqrestore(&dev->carrier_lock, flags);
 	schedule_delayed_work(&dev->carrier_work, IPHETH_CARRIER_CHECK_TIMEOUT);
 	return retval;
 }
@@ -497,8 +507,12 @@ static int ipheth_open(struct net_device *net)
 static int ipheth_close(struct net_device *net)
 {
 	struct ipheth_device *dev = netdev_priv(net);
+	unsigned long flags;
 
 	netif_stop_queue(net);
+	spin_lock_irqsave(&dev->carrier_lock, flags);
+	dev->carrier_work_enabled = false;
+	spin_unlock_irqrestore(&dev->carrier_lock, flags);
 	cancel_delayed_work_sync(&dev->carrier_work);
 	return 0;
 }
@@ -632,6 +646,7 @@ static int ipheth_probe(struct usb_interface *intf,
 		dev->rcvbulk_callback = ipheth_rcvbulk_callback_ncm;
 	}
 
+	spin_lock_init(&dev->carrier_lock);
 	INIT_DELAYED_WORK(&dev->carrier_work, ipheth_carrier_check_work);
 
 	retval = ipheth_alloc_urbs(dev);

---
base-commit: 5988c32aec6c8c13172e7cbec889a6f68e1baf6c
change-id: 20261212-iphwq-66-3f825dae1f86

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

