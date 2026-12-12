From: Jing Lin <kayano050408@gmail.com>
Date: Sat, 12 Dec 2026 23:41:18 +0900
Subject: [PATCH v11 4/6] usb: gadget: gadgetfs: NAK new setups until
 control-OUT data is read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-gadgetfs-ep0-v11-4-a3b194680dd5@gmail.com>
References: <20261212-gadgetfs-ep0-v11-0-a3b194680dd5@gmail.com>
In-Reply-To: <20261212-gadgetfs-ep0-v11-0-a3b194680dd5@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Alan Stern <stern@rowland.harvard.edu>, linux-usb@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 syzbot+c73e1942197af9f54ca3@syzkaller.appspotmail.com, 
 stable@vger.kernel.org, Jing Lin <kayano050408@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797086475; l=15237;
 i=kayano050408@gmail.com; s=20261106-gadgetfs-gmail;
 h=from:subject:message-id; bh=9/zzo+F/WU1OQdmQzLLf6WnTwTwC4UGZ4WKoX5KLz5g=;
 b=SjCB1YB+Tjru7vo2pXskktUeMWU0RJDc+LwBvr4U8l5UcsIzXMb2lDnKCwiGF2vnOVlXJRkgl
 SyuAI8Tiy7vCBZ5Cs2XVPHNr/VXZtRte6i2z2Q+NgQ/wyNYB2kzV6PI
X-Developer-Key: i=kayano050408@gmail.com; a=ed25519;
 pk=DtAI52kU3F0sVbAiS4n+5b4UKMnVF398eKHlj3H9KBY=
X-Endpoint-Received: by B4 Relay for kayano050408@gmail.com/20261106-gadgetfs-gmail with auth_id=1433
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For a delegated 3-stage control-OUT transfer, gadgetfs_setup() submits
the data-stage request immediately and the controller acknowledges the
transfer to the host as soon as it completes, before userspace calls
ep0_read() to collect the payload.  If another control transfer arrives
in the meantime, aborting the earlier state erases the completed
transfer before userspace ever receives it, and reuses dev->req and
dev->rbuf while ep0_read() may be copying to userspace.

When a new setup packet arrives while a properly completed control-OUT
payload has not yet been read by userspace, or while an earlier ep0
request is still queued, save the setup packet in dev->pending_setup and
return without submitting an ep0 request so the controller NAKs the new
transfer.  Once dev->req is idle and any completed control-OUT payload
has been copied to userspace, replay dev->pending_setup and stall ep0
with usb_ep_set_halt() if it fails while still on that request.

Clear dev->setup_out_pending when a control-OUT transfer is superseded
or disconnected so ep0_complete() ignores stale completions, recheck
dev->state and dev->setup_generation after queue_ep0_req() re-acquires
dev->lock so stale GADGETFS_SETUP events are not queued, and check
dev->setup_wLength == 0 for zero-length status acknowledgments in
ep0_read().

Fixes: 1da177e4c3f41 ("Linux-2.6.12-rc2")
Suggested-by: Alan Stern <stern@rowland.harvard.edu>
Cc: stable@vger.kernel.org
Signed-off-by: Jing Lin <kayano050408@gmail.com>
---
 drivers/usb/gadget/legacy/inode.c | 211 +++++++++++++++++++++++++++++++-------
 1 file changed, 173 insertions(+), 38 deletions(-)

diff --git a/drivers/usb/gadget/legacy/inode.c b/drivers/usb/gadget/legacy/inode.c
index daeb3bb7b..11a15040e 100644
--- a/drivers/usb/gadget/legacy/inode.c
+++ b/drivers/usb/gadget/legacy/inode.c
@@ -138,12 +138,17 @@ struct dev_data {
 					setup_out_pending : 1,
 					setup_out_ready : 1,
 					setup_out_error : 1,
+					setup_out_copying : 1,
+					setup_pending : 1,
+					ep0_replaying : 1,
 					setup_abort : 1,
 					gadget_registered : 1,
 					ep0_req_queued : 1;
 	unsigned			setup_wLength;
 	void				*ep0_req_buf;
 	unsigned int			setup_generation;
+	unsigned int			setup_out_len;
+	struct usb_ctrlrequest		pending_setup;
 
 	/* the rest is basically write-once */
 	struct usb_config_descriptor	*config, *hs_config;
@@ -988,6 +993,8 @@ static inline void ep0_readable (struct dev_data *dev)
 	kill_fasync (&dev->fasync, SIGIO, POLL_IN);
 }
 
+static void ep0_process_pending_setup(struct dev_data *dev, bool process_ctx);
+
 static void clean_req(struct usb_request *req)
 {
 	struct dev_data		*dev = req->context;
@@ -1011,12 +1018,18 @@ static void ep0_complete (struct usb_ep *ep, struct usb_request *req)
 
 	/* for control OUT, data must still get to userspace */
 	spin_lock_irqsave(&dev->lock, flags);
-	if (dev->setup_out_pending) {
+	if ((dev->state == STATE_DEV_CONNECTED ||
+	     dev->state == STATE_DEV_SETUP) &&
+	    dev->setup_out_pending) {
 		dev->setup_out_error = (req->status != 0);
-		if (dev->setup_out_error)
+		if (dev->setup_out_error) {
+			dev->setup_out_len = 0;
 			clean_req(req);
-		else
+		} else {
 			dev->setup_out_pending = 0;
+			dev->setup_out_len = min_t(unsigned int, req->actual,
+						   sizeof(dev->rbuf));
+		}
 		dev->setup_out_ready = 1;
 		ep0_readable (dev);
 	} else {
@@ -1024,6 +1037,7 @@ static void ep0_complete (struct usb_ep *ep, struct usb_request *req)
 	}
 	dev->ep0_req_queued = 0;
 	wake_up(&dev->wait);
+	ep0_process_pending_setup(dev, false);
 	spin_unlock_irqrestore(&dev->lock, flags);
 }
 
@@ -1031,7 +1045,8 @@ static int setup_req (struct usb_ep *ep, struct usb_request *req, u16 len)
 {
 	struct dev_data	*dev = ep->driver_data;
 
-	if (dev->setup_out_ready || dev->ep0_req_queued) {
+	if (dev->setup_out_ready || dev->setup_out_copying ||
+	    dev->ep0_req_queued) {
 		DBG (dev, "ep0 request busy!\n");
 		return -EBUSY;
 	}
@@ -1072,6 +1087,7 @@ static int queue_ep0_req(struct dev_data *dev, bool process_ctx)
 		clean_req(req);
 		dev->ep0_req_queued = 0;
 		wake_up(&dev->wait);
+		ep0_process_pending_setup(dev, process_ctx);
 	}
 	return ret;
 }
@@ -1093,6 +1109,54 @@ static bool ep0_check_abort(struct dev_data *dev)
 	return true;
 }
 
+static int gadgetfs_do_setup(struct dev_data *dev,
+			     const struct usb_ctrlrequest *ctrl,
+			     bool process_ctx);
+
+/*
+ * Replay a SETUP packet that was NAKed while an earlier ep0 request was
+ * queued or while userspace had not yet read a completed control-OUT data
+ * stage.  Called with dev->lock held.
+ */
+static void ep0_process_pending_setup(struct dev_data *dev, bool process_ctx)
+{
+	if (dev->ep0_replaying)
+		return;
+
+	dev->ep0_replaying = 1;
+	while (dev->setup_pending && !dev->ep0_req_queued &&
+	       !(dev->setup_out_ready && !dev->setup_out_error) &&
+	       !dev->setup_out_copying) {
+		struct usb_ctrlrequest	ctrl = dev->pending_setup;
+		unsigned int		expected_gen;
+		int			status;
+
+		dev->setup_pending = 0;
+		if (dev->state != STATE_DEV_CONNECTED &&
+		    dev->state != STATE_DEV_UNCONNECTED)
+			break;
+
+		expected_gen = dev->setup_generation + 1;
+		status = gadgetfs_do_setup(dev, &ctrl, process_ctx);
+		if (status < 0 && dev->setup_generation == expected_gen &&
+		    (dev->state == STATE_DEV_CONNECTED ||
+		     dev->state == STATE_DEV_UNCONNECTED)) {
+			++dev->udc_usage;
+			if (process_ctx)
+				spin_unlock_irq(&dev->lock);
+			else
+				spin_unlock(&dev->lock);
+			(void)usb_ep_set_halt(dev->gadget->ep0);
+			if (process_ctx)
+				spin_lock_irq(&dev->lock);
+			else
+				spin_lock(&dev->lock);
+			--dev->udc_usage;
+		}
+	}
+	dev->ep0_replaying = 0;
+}
+
 static ssize_t
 ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 {
@@ -1121,14 +1185,15 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 			retval = -EL2HLT;
 			dev->state = STATE_DEV_CONNECTED;
 
-		} else if (len == 0) {		/* ack SET_CONFIGURATION etc */
+		} else if (dev->setup_wLength == 0) {	/* ack SET_CONFIGURATION etc */
 			struct usb_ep		*ep = dev->gadget->ep0;
 			struct usb_request	*req = dev->req;
 
 			retval = setup_req(ep, req, 0);
+			if (retval < 0)
+				goto done;
 			dev->state = STATE_DEV_CONNECTED;
-			if (retval == 0)
-				retval = queue_ep0_req(dev, true);
+			retval = queue_ep0_req(dev, true);
 
 			/* assume that was SET_CONFIGURATION */
 			if (dev->current_config) {
@@ -1144,6 +1209,8 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 			}
 
 		} else {			/* collect OUT data */
+			unsigned int generation = dev->setup_generation;
+
 			if ((fd->f_flags & O_NONBLOCK) != 0
 					&& !dev->setup_out_ready) {
 				retval = -EAGAIN;
@@ -1151,32 +1218,49 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 			}
 			spin_unlock_irq (&dev->lock);
 			retval = wait_event_interruptible (dev->wait,
-					dev->setup_out_ready != 0);
+					dev->setup_out_ready ||
+					dev->setup_abort ||
+					dev->setup_generation != generation ||
+					dev->state != STATE_DEV_SETUP);
 
-			/* FIXME state could change from under us */
 			spin_lock_irq (&dev->lock);
 			if (retval)
 				goto done;
 
-			if (dev->state != STATE_DEV_SETUP) {
+			if (ep0_check_abort(dev)) {
+				retval = -EIDRM;
+				goto done;
+			}
+			if (dev->state != STATE_DEV_SETUP ||
+			    dev->setup_generation != generation ||
+			    dev->setup_in || !dev->setup_out_ready) {
 				retval = -ECANCELED;
 				goto done;
 			}
 			dev->state = STATE_DEV_CONNECTED;
 
-			if (dev->setup_out_error)
+			if (dev->setup_out_error) {
+				dev->setup_out_ready = 0;
+				dev->setup_out_error = 0;
+				dev->setup_out_len = 0;
 				retval = -EIO;
-			else {
-				len = min (len, (size_t)dev->req->actual);
+			} else {
+				len = min_t(size_t, len, dev->setup_out_len);
+				dev->setup_out_ready = 0;
+				dev->setup_out_len = 0;
+				dev->setup_out_copying = 1;
 				++dev->udc_usage;
 				spin_unlock_irq(&dev->lock);
-				if (copy_to_user (buf, dev->req->buf, len))
+				if (copy_to_user(buf, dev->rbuf, len))
 					retval = -EFAULT;
 				else
 					retval = len;
 				spin_lock_irq(&dev->lock);
 				--dev->udc_usage;
-				clean_req(dev->req);
+				dev->setup_out_copying = 0;
+				if (dev->req)
+					clean_req(dev->req);
+				ep0_process_pending_setup(dev, true);
 				/* NOTE userspace can't yet choose to stall */
 			}
 		}
@@ -1452,6 +1536,8 @@ ep0_poll (struct file *fd, poll_table *wait)
 	if (dev->state == STATE_DEV_SETUP) {
 		if (dev->setup_in || dev->setup_can_stall)
 			mask = EPOLLOUT;
+		else if (dev->setup_out_ready)
+			mask = EPOLLIN;
 	} else {
 		if (dev->ev_next != 0)
 			mask = EPOLLIN;
@@ -1543,19 +1629,25 @@ config_buf (struct dev_data *dev, u8 type, unsigned index)
 	return len;
 }
 
+/* Called with dev->lock held. */
 static int
-gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
+gadgetfs_do_setup(struct dev_data *dev, const struct usb_ctrlrequest *ctrl,
+		  bool process_ctx)
 {
-	struct dev_data			*dev = get_gadget_data (gadget);
+	struct usb_gadget		*gadget = dev->gadget;
 	struct usb_request		*req = dev->req;
 	int				value = -EOPNOTSUPP;
 	struct usb_gadgetfs_event	*event;
 	u16				w_value = le16_to_cpu(ctrl->wValue);
 	u16				w_length = le16_to_cpu(ctrl->wLength);
+	unsigned int			generation;
 
-	spin_lock(&dev->lock);
 	/* invalidate userspace copies started for an older control request */
-	dev->setup_generation++;
+	generation = ++dev->setup_generation;
+	dev->setup_out_pending = 0;
+	dev->setup_out_ready = 0;
+	dev->setup_out_error = 0;
+	dev->setup_out_len = 0;
 
 	/*
 	 * If userspace has not collected a previous GADGETFS_SETUP event,
@@ -1583,25 +1675,14 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 			*temp = cpu_to_le16(RBUF_SIZE);
 			w_length = RBUF_SIZE;
 		} else {
-			spin_unlock(&dev->lock);
 			return value;
 		}
 	}
 
-	if (dev->ep0_req_queued) {
-		/*
-		 * An earlier ep0 request is still being submitted or
-		 * completing; leave ep0 unqueued so the controller NAKs
-		 * rather than reusing dev->req or halting the endpoint.
-		 */
-		spin_unlock(&dev->lock);
-		return w_length == 0 ? USB_GADGET_DELAYED_STATUS : 0;
-	}
 	if (dev->state == STATE_DEV_UNCONNECTED) {
 		if (gadget_is_dualspeed(gadget)
 				&& gadget->speed == USB_SPEED_HIGH
 				&& dev->hs_config == NULL) {
-			spin_unlock(&dev->lock);
 			ERROR (dev, "no high speed config??\n");
 			return -EINVAL;
 		}
@@ -1723,6 +1804,7 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 			dev->setup_wLength = w_length;
 			dev->setup_out_ready = 0;
 			dev->setup_out_error = 0;
+			dev->setup_out_len = 0;
 
 			/* read DATA stage for OUT right away */
 			if (unlikely (!dev->setup_in && w_length)) {
@@ -1731,20 +1813,22 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 				if (value < 0)
 					break;
 
+				/* we can't currently stall these */
+				dev->setup_can_stall = 0;
 				dev->setup_out_pending = 1;
-				value = queue_ep0_req(dev, false);
+
+				value = queue_ep0_req(dev, process_ctx);
+				if (dev->state != STATE_DEV_CONNECTED ||
+				    dev->setup_generation != generation)
+					return 0;
 				if (value < 0)
 					break;
-
-				/* we can't currently stall these */
-				dev->setup_can_stall = 0;
 			}
 
 			/* state changes when reader collects event */
 			event = next_event (dev, GADGETFS_SETUP);
 			event->u.setup = *ctrl;
 			ep0_readable (dev);
-			spin_unlock (&dev->lock);
 			/*
 			 * Return USB_GADGET_DELAYED_STATUS as a workaround to
 			 * stop some UDC drivers (e.g. dwc3) from automatically
@@ -1763,18 +1847,50 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 		req->length = value;
 		req->zero = value < w_length;
 
-		value = queue_ep0_req(dev, false);
+		value = queue_ep0_req(dev, process_ctx);
+		if (dev->state != STATE_DEV_CONNECTED ||
+		    dev->setup_generation != generation)
+			return 0;
 		if (value < 0) {
 			DBG (dev, "ep_queue --> %d\n", value);
 			req->status = 0;
 		}
-		spin_unlock(&dev->lock);
 		return value;
 	}
 
 	/* device stalls when value < 0 */
 	req->buf = dev->rbuf;
-	spin_unlock (&dev->lock);
+	return value;
+}
+
+static int
+gadgetfs_setup(struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
+{
+	struct dev_data		*dev = get_gadget_data(gadget);
+	u16			w_length = le16_to_cpu(ctrl->wLength);
+	int			value;
+
+	spin_lock(&dev->lock);
+	/*
+	 * A properly completed control-OUT transfer has already been
+	 * acknowledged to the host; do not let a new SETUP erase it
+	 * before userspace reads the payload.  Likewise, defer a new
+	 * SETUP while an earlier ep0 request is still queued.  Leave ep0
+	 * without a queued request so the controller NAKs the new
+	 * transfer until dev->req is idle and any completed OUT data
+	 * has been collected.
+	 */
+	if (dev->ep0_req_queued ||
+	    (dev->setup_out_ready && !dev->setup_out_error) ||
+	    dev->setup_out_copying) {
+		dev->pending_setup = *ctrl;
+		dev->setup_pending = 1;
+		spin_unlock(&dev->lock);
+		return w_length == 0 ? USB_GADGET_DELAYED_STATUS : 0;
+	}
+	dev->setup_pending = 0;
+	value = gadgetfs_do_setup(dev, ctrl, false);
+	spin_unlock(&dev->lock);
 	return value;
 }
 
@@ -1873,6 +1989,12 @@ gadgetfs_unbind (struct usb_gadget *gadget)
 
 	spin_lock_irq (&dev->lock);
 	dev->state = STATE_DEV_UNBOUND;
+	dev->setup_generation++;
+	dev->setup_out_pending = 0;
+	dev->setup_out_ready = 0;
+	dev->setup_out_error = 0;
+	dev->setup_out_len = 0;
+	dev->setup_pending = 0;
 	while (dev->udc_usage > 0) {
 		spin_unlock_irq(&dev->lock);
 		usleep_range(1000, 2000);
@@ -1947,6 +2069,8 @@ static int gadgetfs_bind(struct usb_gadget *gadget,
 	spin_lock_irq(&dev->lock);
 	dev->ep0_req_queued = 0;
 	dev->setup_out_pending = 0;
+	dev->setup_pending = 0;
+	dev->ep0_replaying = 0;
 	dev->state = STATE_DEV_UNCONNECTED;
 	spin_unlock_irq(&dev->lock);
 	return 0;
@@ -1968,6 +2092,12 @@ gadgetfs_disconnect (struct usb_gadget *gadget)
 		goto exit;
 
 	INFO (dev, "disconnected\n");
+	dev->setup_generation++;
+	dev->setup_out_pending = 0;
+	dev->setup_out_ready = 0;
+	dev->setup_out_error = 0;
+	dev->setup_out_len = 0;
+	dev->setup_pending = 0;
 	next_event (dev, GADGETFS_DISCONNECT);
 	dev->state = STATE_DEV_UNCONNECTED;
 	ep0_readable (dev);
@@ -2173,6 +2303,11 @@ gadget_dev_open (struct inode *inode, struct file *fd)
 	if (dev->state == STATE_DEV_DISABLED) {
 		dev->ev_next = 0;
 		dev->setup_abort = 0;
+		dev->setup_out_pending = 0;
+		dev->setup_out_ready = 0;
+		dev->setup_out_error = 0;
+		dev->setup_out_len = 0;
+		dev->setup_pending = 0;
 		dev->state = STATE_DEV_OPENED;
 		fd->private_data = dev;
 		get_dev (dev);

-- 
Git-155)

