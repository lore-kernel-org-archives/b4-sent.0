From: Jing Lin <kayano050408@gmail.com>
Date: Fri, 25 Dec 2026 10:35:37 +0900
Subject: [PATCH v12 2/5] usb: gadget: gadgetfs: fix ep0 setup_abort
 tracking and reporting
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-gadgetfs-ep0-v12-2-91590e57938d@gmail.com>
References: <20261225-gadgetfs-ep0-v12-0-91590e57938d@gmail.com>
In-Reply-To: <20261225-gadgetfs-ep0-v12-0-91590e57938d@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Alan Stern <stern@rowland.harvard.edu>, linux-usb@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 syzbot+c73e1942197af9f54ca3@syzkaller.appspotmail.com, 
 stable@vger.kernel.org, Jing Lin <kayano050408@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798162565; l=8163;
 i=kayano050408@gmail.com; s=20261106-gadgetfs-gmail;
 h=from:subject:message-id; bh=A4D8nP5VE1WSts5gFMNkhFXsVnLhBTYFv85lHb58eKg=;
 b=zF61MpDc6xH5r++LBNEruMXCZyOaKTQvA+wp7b6oXXrmMT664lWP6TZ641d5JUYPJ6K0ulB5I
 K6Gxqy2uA/wDVD2WRjk4WV/RdLtBTNytJtcSUOzNqWa1PnWPgIVY7bw
X-Developer-Key: i=kayano050408@gmail.com; a=ed25519;
 pk=DtAI52kU3F0sVbAiS4n+5b4UKMnVF398eKHlj3H9KBY=
X-Endpoint-Received: by B4 Relay for kayano050408@gmail.com/20261106-gadgetfs-gmail with auth_id=1433
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Several ep0 state transitions lose setup_abort notifications or leave
dev->state stuck in STATE_DEV_SETUP:

1. ep0_poll() clears dev->setup_abort when reporting EPOLLHUP, so the
   following ep0_read() or ep0_write() never sees -EIDRM.  Returning
   bare EPOLLHUP without clearing it would break select(writefds) and
   busy-spin poll() loops waiting on POLLIN/POLLOUT.

2. gadgetfs_disconnect() sets dev->state to STATE_DEV_UNCONNECTED before
   calling next_event(GADGETFS_DISCONNECT), skipping the STATE_DEV_SETUP
   check that sets dev->setup_abort.

3. gadgetfs_suspend() leaves a queued GADGETFS_SETUP event in the queue
   and does not record setup_abort or leave STATE_DEV_SETUP.

4. gadgetfs_setup() clears dev->setup_abort on entry, leaves an
   uncollected GADGETFS_SETUP event queued when a non-delegated request
   supersedes it, and skips setting dev->setup_abort on early returns.

5. ep0_read() sleeping on event delivery or control-OUT completion does
   not wake on setup_abort and jumps straight to scan: without
   re-checking setup_abort or dev->state.

Report EPOLLIN | EPOLLOUT in ep0_poll() without clearing setup_abort
(matching ffs_ep0_poll()), consume setup_abort via ep0_check_abort() in
ep0_read() and ep0_write(), and discard stale GADGETFS_SETUP events and
record setup_abort in gadgetfs_setup(), gadgetfs_disconnect(), and
gadgetfs_suspend().

Fixes: 1da177e4c3f41 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Jing Lin <kayano050408@gmail.com>
---
 drivers/usb/gadget/legacy/inode.c | 90 ++++++++++++++++++++++++++++++---------
 1 file changed, 69 insertions(+), 21 deletions(-)

diff --git a/drivers/usb/gadget/legacy/inode.c b/drivers/usb/gadget/legacy/inode.c
index d172517fa..531c85f81 100644
--- a/drivers/usb/gadget/legacy/inode.c
+++ b/drivers/usb/gadget/legacy/inode.c
@@ -1074,6 +1074,23 @@ static void halt_ep0(struct dev_data *dev, unsigned long *flags)
 	--dev->udc_usage;
 }
 
+/*
+ * Consume a pending setup abort.  Called with dev->lock held.  Return to
+ * the connected state so that the next event read is not misinterpreted
+ * as a read of a control-OUT transfer buffer, but don't overwrite an
+ * UNCONNECTED or UNBOUND state.
+ */
+static bool ep0_check_abort(struct dev_data *dev)
+{
+	if (!dev->setup_abort)
+		return false;
+
+	dev->setup_abort = 0;
+	if (dev->state == STATE_DEV_SETUP)
+		dev->state = STATE_DEV_CONNECTED;
+	return true;
+}
+
 static ssize_t
 ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 {
@@ -1088,8 +1105,7 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 	}
 
 	/* report fd mode change before acting on it */
-	if (dev->setup_abort) {
-		dev->setup_abort = 0;
+	if (ep0_check_abort(dev)) {
 		retval = -EIDRM;
 		goto done;
 	}
@@ -1138,13 +1154,19 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 				goto done;
 			}
 			retval = wait_event_interruptible_lock_irq(dev->wait,
-					dev->setup_out_ready != 0 ||
+					dev->setup_out_ready ||
+					dev->setup_abort ||
 					dev->state != STATE_DEV_SETUP,
 					dev->lock);
 			if (retval)
 				goto done;
 
-			if (dev->state != STATE_DEV_SETUP) {
+			if (ep0_check_abort(dev)) {
+				retval = -EIDRM;
+				goto done;
+			}
+			if (dev->state != STATE_DEV_SETUP ||
+			    dev->setup_in || !dev->setup_out_ready) {
 				retval = -ECANCELED;
 				goto done;
 			}
@@ -1233,11 +1255,19 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 
 		/* wait for events */
 		retval = wait_event_interruptible_lock_irq(dev->wait,
-				dev->ev_next != 0 ||
+				dev->ev_next != 0 || dev->setup_abort ||
 				dev->state == STATE_DEV_UNBOUND,
 				dev->lock);
 		if (retval < 0)
 			goto done;
+		if (ep0_check_abort(dev)) {
+			retval = -EIDRM;
+			goto done;
+		}
+		if (dev->state == STATE_DEV_SETUP) {
+			retval = -ECANCELED;
+			goto done;
+		}
 		goto scan;
 	}
 
@@ -1281,8 +1311,12 @@ next_event (struct dev_data *dev, enum usb_gadgetfs_event_type type)
 	case GADGETFS_CONNECT:
 		dev->ev_next = 0;
 		break;
-	case GADGETFS_SETUP:		/* previous request timed out */
 	case GADGETFS_SUSPEND:		/* same effect */
+		if (dev->state == STATE_DEV_SETUP)
+			dev->setup_abort = 1;
+		ep0_discard_event(dev, GADGETFS_SETUP);
+		fallthrough;
+	case GADGETFS_SETUP:		/* previous request timed out */
 		/* these events can't be repeated */
 		ep0_discard_event(dev, type);
 		break;
@@ -1305,8 +1339,7 @@ ep0_write(struct file *fd, const char __user *buf, size_t len, loff_t *ptr,
 	ssize_t			retval = -ESRCH;
 
 	/* report fd mode change before acting on it */
-	if (dev->setup_abort) {
-		dev->setup_abort = 0;
+	if (ep0_check_abort(dev)) {
 		retval = -EIDRM;
 
 	/* data and/or status stage for control request */
@@ -1412,10 +1445,9 @@ ep0_poll (struct file *fd, poll_table *wait)
 
 	spin_lock_irq(&dev->lock);
 
-	/* report fd mode change before acting on it */
+	/* report fd mode change without consuming it before read/write */
 	if (dev->setup_abort) {
-		dev->setup_abort = 0;
-		mask = EPOLLHUP;
+		mask = EPOLLIN | EPOLLOUT;
 		goto out;
 	}
 
@@ -1552,6 +1584,24 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 	dev->setup_out_ready = 0;
 	dev->setup_out_error = 0;
 
+	/*
+	 * If userspace has not collected a previous GADGETFS_SETUP event,
+	 * this SETUP supersedes it; drop it before any early return or
+	 * in-kernel handling so ep0_read() cannot enter STATE_DEV_SETUP
+	 * for an abandoned transfer.
+	 */
+	ep0_discard_event(dev, GADGETFS_SETUP);
+
+	/*
+	 * Record abort of an active delegated transfer and return to the
+	 * connected state before any early return or in-kernel response.
+	 */
+	if (dev->state == STATE_DEV_SETUP) {
+		dev->setup_abort = 1;
+		dev->state = STATE_DEV_CONNECTED;
+		ep0_readable(dev);
+	}
+
 	if (w_length > RBUF_SIZE) {
 		if (ctrl->bRequestType & USB_DIR_IN) {
 			/* Cast away the const, we are going to overwrite on purpose. */
@@ -1565,7 +1615,6 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 		}
 	}
 
-	dev->setup_abort = 0;
 	if (dev->state == STATE_DEV_UNCONNECTED) {
 		if (gadget_is_dualspeed(gadget)
 				&& gadget->speed == USB_SPEED_HIGH
@@ -1581,14 +1630,7 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 		event = next_event (dev, GADGETFS_CONNECT);
 		event->u.speed = gadget->speed;
 		ep0_readable (dev);
-
-	/* host may have given up waiting for response.  we can miss control
-	 * requests handled lower down (device/endpoint status and features);
-	 * then ep0_{read,write} will report the wrong status. controller
-	 * driver will have aborted pending i/o.
-	 */
-	} else if (dev->state == STATE_DEV_SETUP)
-		dev->setup_abort = 1;
+	}
 
 	value = setup_req(gadget->ep0, req, 0);
 	if (value < 0) {
@@ -1971,10 +2013,10 @@ gadgetfs_disconnect (struct usb_gadget *gadget)
 	dev->setup_out_pending = 0;
 	dev->setup_out_ready = 0;
 	dev->setup_out_error = 0;
-	dev->state = STATE_DEV_UNCONNECTED;
 
 	INFO (dev, "disconnected\n");
 	next_event (dev, GADGETFS_DISCONNECT);
+	dev->state = STATE_DEV_UNCONNECTED;
 	ep0_readable (dev);
 exit:
 	spin_unlock_irqrestore (&dev->lock, flags);
@@ -1992,7 +2034,12 @@ gadgetfs_suspend (struct usb_gadget *gadget)
 	case STATE_DEV_SETUP:		// VERY odd... host died??
 	case STATE_DEV_CONNECTED:
 	case STATE_DEV_UNCONNECTED:
+		dev->setup_out_pending = 0;
+		dev->setup_out_ready = 0;
+		dev->setup_out_error = 0;
 		next_event (dev, GADGETFS_SUSPEND);
+		if (dev->state == STATE_DEV_SETUP)
+			dev->state = STATE_DEV_CONNECTED;
 		ep0_readable (dev);
 		fallthrough;
 	default:
@@ -2180,6 +2227,7 @@ gadget_dev_open (struct inode *inode, struct file *fd)
 	spin_lock_irq(&dev->lock);
 	if (dev->state == STATE_DEV_DISABLED) {
 		dev->ev_next = 0;
+		dev->setup_abort = 0;
 		dev->ep0_req_queued = 0;
 		dev->ep0_zlp_queued = 0;
 		dev->ep0_submitting = 0;

-- 
Git-155)

