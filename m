From: Jing Lin <kayano050408@gmail.com>
Date: Mon, 28 Dec 2026 20:32:56 +0900
Subject: [PATCH v13 3/5] usb: gadget: gadgetfs: NAK new setups while ep0
 buffer is in use
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-gadgetfs-ep0-v13-3-f8b718b57bc1@gmail.com>
References: <20261228-gadgetfs-ep0-v13-0-f8b718b57bc1@gmail.com>
In-Reply-To: <20261228-gadgetfs-ep0-v13-0-f8b718b57bc1@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Alan Stern <stern@rowland.harvard.edu>, linux-usb@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 syzbot+c73e1942197af9f54ca3@syzkaller.appspotmail.com, 
 stable@vger.kernel.org, Jing Lin <kayano050408@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798457604; l=20881;
 i=kayano050408@gmail.com; s=20261106-gadgetfs-gmail;
 h=from:subject:message-id; bh=v0WYZ5CQ3b58W3gKCl2i52Fq0pXhzBglM4jes6b4nOU=;
 b=E+RsO+LREuZpxTOaTJHXHRfU3DigAo/8ZnGcwd5KzoDbUvGbdJwp1Gaeov4pAgshBfvaokkhB
 nTq+MpWw/klC7qHY5MU6YaCGMdiMbHlaWbc4J4LV7r/XV/HL5cmM0rd
X-Developer-Key: i=kayano050408@gmail.com; a=ed25519;
 pk=DtAI52kU3F0sVbAiS4n+5b4UKMnVF398eKHlj3H9KBY=
X-Endpoint-Received: by B4 Relay for kayano050408@gmail.com/20261106-gadgetfs-gmail with auth_id=1433
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For a delegated 3-stage control-OUT transfer, gadgetfs_setup() submits
the data-stage request immediately and the controller acknowledges the
transfer to the host as soon as it completes, before userspace calls
ep0_read() to collect the payload.  If another control transfer arrives
in the meantime, aborting the earlier state erases the completed
transfer before userspace receives it, and reuses dev->req and dev->rbuf
while ep0_read() may be copying to userspace.  Similarly, ep0_write()
drops dev->lock while copying a delegated control-IN payload from
userspace into dev->rbuf, allowing a concurrent SETUP packet to point
dev->req->buf at a descriptor buffer or reuse dev->rbuf.

Save a newly arriving SETUP packet in dev->pending_setup and return
without submitting an ep0 request (so the controller NAKs the new
transfer) while an ep0 data request is active, while ep0_read() or
ep0_write() is copying to or from dev->rbuf, or while a completed
control-OUT payload has not yet been read by userspace.  Once the active
request completes or fails and any userspace copy finishes, replay
dev->pending_setup via ep0_replay_pending_setup() and stall ep0 with
halt_ep0() if the replayed setup fails without being superseded.  If a
new SETUP arrives while queue_ep0_status() is submitting dev->status_req
and the request remains queued, defer replay with ep0_zlp_defer_replay
until ep0_status_complete() runs so pending_setup is not replayed while
dev->status_req is still active on ep0.  From ep0_complete(),
ep0_status_complete(), and gadgetfs_setup(), schedule replay
asynchronously on gadgetfs_wq via dev->ep0_replay_work (cancelled with
cancel_work_sync() in gadgetfs_unbind()) to avoid UDC re-entrancy and
recursive UDC spinlock deadlocks (such as cdns2/cdns3 pending_status_wq
invoking ep0_status_complete() under the UDC lock).  (The narrow race
where userspace calls usb_ep_queue() after a new SETUP has already
arrived on the wire before gadgetfs_setup() acquires dev->lock remains
unavoidable without UDC changes.)

In ep0_write(), drop a control-IN response if a new SETUP, disconnect,
or unbind arrived during copy_from_user(), avoiding any extra per-write
buffer allocation.  In ep0_read(), check dev->setup_wLength == 0 for
zero-length status acknowledgments, report EPOLLIN in ep0_poll() for
readable control-OUT transfers, and clear dev->setup_pending on
disconnect and unbind.

Fixes: 1da177e4c3f41 ("Linux-2.6.12-rc2")
Suggested-by: Alan Stern <stern@rowland.harvard.edu>
Cc: stable@vger.kernel.org
Signed-off-by: Jing Lin <kayano050408@gmail.com>
---
 drivers/usb/gadget/legacy/inode.c | 280 ++++++++++++++++++++++++++++++--------
 1 file changed, 224 insertions(+), 56 deletions(-)

diff --git a/drivers/usb/gadget/legacy/inode.c b/drivers/usb/gadget/legacy/inode.c
index ccde61177..34c653bd3 100644
--- a/drivers/usb/gadget/legacy/inode.c
+++ b/drivers/usb/gadget/legacy/inode.c
@@ -131,6 +131,7 @@ struct dev_data {
 
 	/* drivers reading ep0 MUST handle control requests (SETUP)
 	 * reported that way; else the host will time out.
+	 * Userspace is expected not to issue concurrent accesses to ep0.
 	 */
 	unsigned			usermode_setup : 1,
 					setup_in : 1,
@@ -138,13 +139,21 @@ struct dev_data {
 					setup_out_pending : 1,
 					setup_out_ready : 1,
 					setup_out_error : 1,
+					ep0_copying : 1,
+					ep0_copy_aborted : 1,
+					setup_pending : 1,
+					ep0_setup_active : 1,
 					setup_abort : 1,
 					gadget_registered : 1,
 					ep0_req_queued : 1,
 					ep0_zlp_queued : 1,
+					ep0_zlp_defer_replay : 1,
 					ep0_submitting : 1;
 	unsigned			setup_wLength;
+	unsigned int			setup_out_len;
 	unsigned int			ep0_zlp_seq;
+	struct usb_ctrlrequest		pending_setup;
+	struct work_struct		ep0_replay_work;
 
 	/* the rest is basically write-once */
 	struct usb_config_descriptor	*config, *hs_config;
@@ -175,6 +184,8 @@ static void put_dev (struct dev_data *data)
 	kfree (data);
 }
 
+static void ep0_replay_work_fn(struct work_struct *work);
+
 static struct dev_data *dev_new (void)
 {
 	struct dev_data		*dev;
@@ -187,6 +198,7 @@ static struct dev_data *dev_new (void)
 	spin_lock_init (&dev->lock);
 	INIT_LIST_HEAD (&dev->epfiles);
 	init_waitqueue_head (&dev->wait);
+	INIT_WORK(&dev->ep0_replay_work, ep0_replay_work_fn);
 	return dev;
 }
 
@@ -990,6 +1002,23 @@ static inline void ep0_readable (struct dev_data *dev)
 	kill_fasync (&dev->fasync, SIGIO, POLL_IN);
 }
 
+static void ep0_replay_pending_setup(struct dev_data *dev,
+				     unsigned long *flags);
+
+/* Called with dev->lock held. */
+static void schedule_ep0_replay(struct dev_data *dev)
+{
+	if (dev->setup_pending &&
+	    (dev->state == STATE_DEV_CONNECTED ||
+	     dev->state == STATE_DEV_UNCONNECTED ||
+	     dev->state == STATE_DEV_SETUP) &&
+	    !dev->ep0_setup_active && !dev->ep0_req_queued &&
+	    !dev->ep0_submitting && !dev->ep0_copying &&
+	    !dev->ep0_zlp_defer_replay &&
+	    !(dev->setup_out_ready && !dev->setup_out_error))
+		queue_work(gadgetfs_wq, &dev->ep0_replay_work);
+}
+
 static void ep0_complete (struct usb_ep *ep, struct usb_request *req)
 {
 	struct dev_data		*dev = req->context;
@@ -1000,12 +1029,18 @@ static void ep0_complete (struct usb_ep *ep, struct usb_request *req)
 	dev->ep0_req_queued = 0;
 	if (dev->setup_out_pending) {
 		dev->setup_out_error = (req->status != 0);
+		if (dev->setup_out_error)
+			dev->setup_out_len = 0;
+		else
+			dev->setup_out_len = min_t(unsigned int, req->actual,
+						   sizeof(dev->rbuf));
 		dev->setup_out_pending = 0;
 		dev->setup_out_ready = 1;
 		ep0_readable (dev);
 	} else if (dev->state == STATE_DEV_UNBOUND) {
 		wake_up(&dev->wait);
 	}
+	schedule_ep0_replay(dev);
 	spin_unlock_irqrestore(&dev->lock, flags);
 }
 
@@ -1017,8 +1052,10 @@ static void ep0_status_complete(struct usb_ep *ep, struct usb_request *req)
 	spin_lock_irqsave(&dev->lock, flags);
 	dev->ep0_zlp_seq++;
 	dev->ep0_zlp_queued = 0;
+	dev->ep0_zlp_defer_replay = 0;
 	if (dev->state == STATE_DEV_UNBOUND)
 		wake_up(&dev->wait);
+	schedule_ep0_replay(dev);
 	spin_unlock_irqrestore(&dev->lock, flags);
 }
 
@@ -1027,7 +1064,7 @@ static int setup_req (struct usb_ep *ep, struct usb_request *req, u16 len)
 	struct dev_data	*dev = ep->driver_data;
 
 	if (dev->setup_out_ready || dev->ep0_req_queued ||
-	    dev->ep0_submitting) {
+	    dev->ep0_submitting || dev->ep0_copying) {
 		DBG (dev, "ep0 request busy!\n");
 		return -EBUSY;
 	}
@@ -1062,6 +1099,8 @@ static int queue_ep0_req(struct dev_data *dev, unsigned long *flags)
 		if (dev->state == STATE_DEV_UNBOUND)
 			wake_up(&dev->wait);
 	}
+	if (!dev->ep0_req_queued)
+		ep0_replay_pending_setup(dev, flags);
 	return ret;
 }
 
@@ -1103,6 +1142,18 @@ static int queue_ep0_status(struct dev_data *dev, unsigned long *flags)
 		 */
 		dev->ep0_zlp_queued = 1;
 	}
+	if (dev->ep0_zlp_queued) {
+		/*
+		 * Do not immediately replay a SETUP that arrived while
+		 * submitting dev->status_req while it is still queued on ep0;
+		 * let ep0_status_complete() schedule replay once it finishes.
+		 */
+		if (dev->setup_pending)
+			dev->ep0_zlp_defer_replay = 1;
+	} else {
+		dev->ep0_zlp_defer_replay = 0;
+		ep0_replay_pending_setup(dev, flags);
+	}
 	return ret;
 }
 
@@ -1135,6 +1186,57 @@ static bool ep0_check_abort(struct dev_data *dev)
 	return true;
 }
 
+static int gadgetfs_do_setup(struct dev_data *dev,
+			     const struct usb_ctrlrequest *ctrl,
+			     unsigned long *flags);
+
+/*
+ * Replay a SETUP packet that was NAKed while ep0 was busy or while
+ * userspace had not yet finished copying control data.  Called with
+ * dev->lock held.
+ */
+static void ep0_replay_pending_setup(struct dev_data *dev,
+				     unsigned long *flags)
+{
+	if (dev->ep0_setup_active)
+		return;
+
+	dev->ep0_setup_active = 1;
+	while (dev->setup_pending && !dev->ep0_req_queued &&
+	       !dev->ep0_submitting && !dev->ep0_copying &&
+	       !dev->ep0_zlp_defer_replay &&
+	       !(dev->setup_out_ready && !dev->setup_out_error)) {
+		struct usb_ctrlrequest	ctrl = dev->pending_setup;
+		int			status;
+
+		if (dev->state != STATE_DEV_CONNECTED &&
+		    dev->state != STATE_DEV_UNCONNECTED &&
+		    dev->state != STATE_DEV_SETUP) {
+			dev->setup_pending = 0;
+			break;
+		}
+		dev->setup_pending = 0;
+
+		status = gadgetfs_do_setup(dev, &ctrl, flags);
+		if (status < 0 && !dev->setup_pending &&
+		    (dev->state == STATE_DEV_CONNECTED ||
+		     dev->state == STATE_DEV_UNCONNECTED))
+			halt_ep0(dev, flags);
+	}
+	dev->ep0_setup_active = 0;
+}
+
+static void ep0_replay_work_fn(struct work_struct *work)
+{
+	struct dev_data		*dev = container_of(work, struct dev_data,
+						    ep0_replay_work);
+	unsigned long		flags;
+
+	spin_lock_irqsave(&dev->lock, flags);
+	ep0_replay_pending_setup(dev, &flags);
+	spin_unlock_irqrestore(&dev->lock, flags);
+}
+
 static ssize_t
 ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 {
@@ -1163,7 +1265,7 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 			halt_ep0(dev, &flags);
 			retval = -EL2HLT;
 
-		} else if (len == 0) {		/* ack SET_CONFIGURATION etc */
+		} else if (dev->setup_wLength == 0) {	/* ack SET_CONFIGURATION etc */
 			if (dev->ep0_submitting) {
 				retval = -EBUSY;
 				goto done;
@@ -1218,18 +1320,24 @@ ep0_read (struct file *fd, char __user *buf, size_t len, loff_t *ptr)
 			if (dev->setup_out_error) {
 				dev->setup_out_ready = 0;
 				dev->setup_out_error = 0;
+				dev->setup_out_len = 0;
+				ep0_replay_pending_setup(dev, &flags);
 				retval = -EIO;
 			} else {
-				len = min (len, (size_t)dev->req->actual);
-				++dev->udc_usage;
+				len = min_t(size_t, len, dev->setup_out_len);
+				dev->setup_out_ready = 0;
+				dev->setup_out_len = 0;
+				dev->ep0_copying = 1;
+				dev->ep0_copy_aborted = 0;
 				spin_unlock_irqrestore(&dev->lock, flags);
-				if (copy_to_user (buf, dev->req->buf, len))
+				if (copy_to_user(buf, dev->rbuf, len))
 					retval = -EFAULT;
 				else
 					retval = len;
 				spin_lock_irqsave(&dev->lock, flags);
-				--dev->udc_usage;
-				dev->setup_out_ready = 0;
+				dev->ep0_copying = 0;
+				dev->ep0_copy_aborted = 0;
+				ep0_replay_pending_setup(dev, &flags);
 				/* NOTE userspace can't yet choose to stall */
 			}
 		}
@@ -1396,28 +1504,44 @@ ep0_write(struct file *fd, const char __user *buf, size_t len, loff_t *ptr,
 			}
 			retval = setup_req(dev->gadget->ep0, dev->req, len);
 			if (retval == 0) {
+				bool aborted = false;
+
 				dev->state = STATE_DEV_CONNECTED;
-				++dev->udc_usage;
+				/*
+				 * Guard dev->rbuf while copying from userspace
+				 * so a new SETUP arriving in the meantime is
+				 * deferred instead of clobbering dev->req or
+				 * dev->rbuf.
+				 */
+				dev->ep0_copying = 1;
+				dev->ep0_copy_aborted = 0;
 				spin_unlock_irqrestore(&dev->lock, *flags);
-				if (copy_from_user (dev->req->buf, buf, len))
+				if (copy_from_user(dev->rbuf, buf, len))
 					retval = -EFAULT;
 				spin_lock_irqsave(&dev->lock, *flags);
-				--dev->udc_usage;
-				if (retval < 0)
+				dev->ep0_copying = 0;
+				aborted = dev->ep0_copy_aborted;
+				dev->ep0_copy_aborted = 0;
+				if (retval < 0) {
+					ep0_replay_pending_setup(dev, flags);
 					return retval;
+				}
+				if (dev->setup_pending) {
+					ep0_replay_pending_setup(dev, flags);
+					return -EIDRM;
+				}
 				if (dev->state != STATE_DEV_CONNECTED ||
-				    dev->ep0_req_queued ||
-				    dev->ep0_submitting ||
-				    dev->setup_out_ready ||
-				    dev->req->length != len)
+				    aborted) {
+					ep0_replay_pending_setup(dev, flags);
 					return -ECANCELED;
+				}
 				if (len < w_length)
 					dev->req->zero = 1;
 				retval = queue_ep0_req(dev, flags);
 				if (retval == 0)
 					retval = len;
-				return retval;
 			}
+			return retval;
 
 		/* can stall some OUT transfers */
 		} else if (dev->setup_can_stall) {
@@ -1508,6 +1632,9 @@ ep0_poll (struct file *fd, poll_table *wait)
 	if (dev->state == STATE_DEV_SETUP) {
 		if (dev->setup_in || dev->setup_can_stall)
 			mask = EPOLLOUT;
+		if (!dev->setup_in &&
+		    (dev->setup_wLength == 0 || dev->setup_out_ready))
+			mask |= EPOLLIN;
 	} else {
 		if (dev->ev_next != 0)
 			mask = EPOLLIN;
@@ -1599,36 +1726,22 @@ config_buf (struct dev_data *dev, u8 type, unsigned index)
 	return len;
 }
 
+/* Called with dev->lock held and dev->ep0_setup_active set. */
 static int
-gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
+gadgetfs_do_setup(struct dev_data *dev, const struct usb_ctrlrequest *ctrl,
+		  unsigned long *flags)
 {
-	struct dev_data			*dev = get_gadget_data (gadget);
-	struct usb_request		*req;
+	struct usb_gadget		*gadget = dev->gadget;
+	struct usb_request		*req = dev->req;
 	int				value = -EOPNOTSUPP;
 	struct usb_gadgetfs_event	*event;
-	unsigned long			flags;
 	u16				w_value = le16_to_cpu(ctrl->wValue);
 	u16				w_length = le16_to_cpu(ctrl->wLength);
 
-	spin_lock_irqsave(&dev->lock, flags);
-	if (dev->state == STATE_DEV_UNBOUND || !dev->req) {
-		spin_unlock_irqrestore(&dev->lock, flags);
-		return -ESHUTDOWN;
-	}
-	if (dev->ep0_req_queued || dev->ep0_submitting ||
-	    (dev->setup_out_ready && !dev->setup_out_error)) {
-		/*
-		 * An earlier ep0 request is still active or a completed
-		 * control-OUT payload has not yet been read; stall rather
-		 * than reusing dev->req or silently dropping the SETUP.
-		 */
-		spin_unlock_irqrestore(&dev->lock, flags);
-		return -EBUSY;
-	}
-	req = dev->req;
 	dev->setup_out_pending = 0;
 	dev->setup_out_ready = 0;
 	dev->setup_out_error = 0;
+	dev->setup_out_len = 0;
 
 	/*
 	 * If userspace has not collected a previous GADGETFS_SETUP event,
@@ -1656,7 +1769,6 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 			*temp = cpu_to_le16(RBUF_SIZE);
 			w_length = RBUF_SIZE;
 		} else {
-			spin_unlock_irqrestore(&dev->lock, flags);
 			return value;
 		}
 	}
@@ -1665,7 +1777,6 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 		if (gadget_is_dualspeed(gadget)
 				&& gadget->speed == USB_SPEED_HIGH
 				&& dev->hs_config == NULL) {
-			spin_unlock_irqrestore(&dev->lock, flags);
 			ERROR (dev, "no high speed config??\n");
 			return -EINVAL;
 		}
@@ -1679,10 +1790,8 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 	}
 
 	value = setup_req(gadget->ep0, req, 0);
-	if (value < 0) {
-		spin_unlock_irqrestore(&dev->lock, flags);
+	if (value < 0)
 		return value;
-	}
 	value = -EOPNOTSUPP;
 	switch (ctrl->bRequest) {
 
@@ -1792,6 +1901,7 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 			dev->setup_wLength = w_length;
 			dev->setup_out_ready = 0;
 			dev->setup_out_error = 0;
+			dev->setup_out_len = 0;
 
 			/* read DATA stage for OUT right away */
 			if (unlikely (!dev->setup_in && w_length)) {
@@ -1803,21 +1913,20 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 				/* we can't currently stall these */
 				dev->setup_can_stall = 0;
 				dev->setup_out_pending = 1;
-				value = queue_ep0_req(dev, &flags);
-				if (dev->state == STATE_DEV_UNCONNECTED ||
-				    dev->state == STATE_DEV_UNBOUND) {
-					spin_unlock_irqrestore(&dev->lock, flags);
+				value = queue_ep0_req(dev, flags);
+				if (dev->state != STATE_DEV_CONNECTED)
 					return 0;
-				}
 				if (value < 0)
 					break;
+				if (!dev->setup_out_pending &&
+				    !dev->setup_out_ready)
+					return 0;
 			}
 
 			/* state changes when reader collects event */
 			event = next_event (dev, GADGETFS_SETUP);
 			event->u.setup = *ctrl;
 			ep0_readable (dev);
-			spin_unlock_irqrestore(&dev->lock, flags);
 			/*
 			 * Return USB_GADGET_DELAYED_STATUS as a workaround to
 			 * stop some UDC drivers (e.g. dwc3) from automatically
@@ -1834,26 +1943,62 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 	/* proceed with data transfer and status phases? */
 	if (value >= 0) {
 		if (value == 0) {
-			value = queue_ep0_status(dev, &flags);
+			value = queue_ep0_status(dev, flags);
 		} else {
 			req->length = value;
 			req->zero = value < w_length;
-			value = queue_ep0_req(dev, &flags);
+			value = queue_ep0_req(dev, flags);
 		}
-		if (dev->state == STATE_DEV_UNCONNECTED ||
-		    dev->state == STATE_DEV_UNBOUND) {
-			spin_unlock_irqrestore(&dev->lock, flags);
+		if (dev->state != STATE_DEV_CONNECTED)
 			return 0;
-		}
 		if (value < 0) {
 			DBG (dev, "ep_queue --> %d\n", value);
 			req->status = 0;
 		}
-		spin_unlock_irqrestore(&dev->lock, flags);
 		return value;
 	}
 
 	/* device stalls when value < 0 */
+	return value;
+}
+
+static int
+gadgetfs_setup(struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
+{
+	struct dev_data		*dev = get_gadget_data(gadget);
+	unsigned long		flags;
+	u16			w_length = le16_to_cpu(ctrl->wLength);
+	int			value;
+
+	spin_lock_irqsave(&dev->lock, flags);
+	if (dev->state == STATE_DEV_UNBOUND || !dev->req) {
+		spin_unlock_irqrestore(&dev->lock, flags);
+		return -ESHUTDOWN;
+	}
+	/*
+	 * Do not clobber an active ep0 request, an in-progress userspace
+	 * copy on dev->rbuf, or a completed control-OUT payload waiting to
+	 * be read.  Save the SETUP packet and leave ep0 unqueued so the
+	 * controller NAKs until ep0 is idle and we can replay it.
+	 */
+	if (dev->ep0_setup_active || dev->ep0_req_queued ||
+	    dev->ep0_submitting || dev->ep0_copying ||
+	    (dev->setup_out_ready && !dev->setup_out_error)) {
+		dev->pending_setup = *ctrl;
+		dev->setup_pending = 1;
+		spin_unlock_irqrestore(&dev->lock, flags);
+		return w_length == 0 ? USB_GADGET_DELAYED_STATUS : 0;
+	}
+	dev->setup_pending = 0;
+	dev->ep0_zlp_defer_replay = 0;
+	dev->ep0_setup_active = 1;
+	value = gadgetfs_do_setup(dev, ctrl, &flags);
+	dev->ep0_setup_active = 0;
+	if (dev->setup_pending) {
+		schedule_ep0_replay(dev);
+		if (value < 0)
+			value = w_length == 0 ? USB_GADGET_DELAYED_STATUS : 0;
+	}
 	spin_unlock_irqrestore(&dev->lock, flags);
 	return value;
 }
@@ -1956,6 +2101,11 @@ gadgetfs_unbind (struct usb_gadget *gadget)
 	dev->setup_out_pending = 0;
 	dev->setup_out_ready = 0;
 	dev->setup_out_error = 0;
+	dev->setup_out_len = 0;
+	dev->setup_pending = 0;
+	dev->ep0_zlp_defer_replay = 0;
+	if (dev->ep0_copying)
+		dev->ep0_copy_aborted = 1;
 	ep0_discard_event(dev, GADGETFS_SETUP);
 	wake_up(&dev->wait);
 	while (dev->udc_usage > 0) {
@@ -1965,6 +2115,8 @@ gadgetfs_unbind (struct usb_gadget *gadget)
 	}
 	spin_unlock_irq (&dev->lock);
 
+	cancel_work_sync(&dev->ep0_replay_work);
+
 	destroy_ep_files (dev);
 
 	spin_lock_irq(&dev->lock);
@@ -2061,11 +2213,15 @@ static int gadgetfs_bind(struct usb_gadget *gadget,
 	dev->setup_abort = 0;
 	dev->ep0_req_queued = 0;
 	dev->ep0_zlp_queued = 0;
+	dev->ep0_zlp_defer_replay = 0;
 	dev->ep0_zlp_seq = 0;
 	dev->ep0_submitting = 0;
+	dev->ep0_setup_active = 0;
+	dev->setup_pending = 0;
 	dev->setup_out_pending = 0;
 	dev->setup_out_ready = 0;
 	dev->setup_out_error = 0;
+	dev->setup_out_len = 0;
 	dev->state = STATE_DEV_UNCONNECTED;
 	spin_unlock_irq(&dev->lock);
 	return 0;
@@ -2082,12 +2238,18 @@ gadgetfs_disconnect (struct usb_gadget *gadget)
 	unsigned long		flags;
 
 	spin_lock_irqsave (&dev->lock, flags);
-	if (dev->state == STATE_DEV_UNCONNECTED ||
-	    dev->state == STATE_DEV_UNBOUND)
+	if (dev->state == STATE_DEV_UNBOUND)
+		goto exit;
+	dev->setup_pending = 0;
+	dev->ep0_zlp_defer_replay = 0;
+	if (dev->ep0_copying)
+		dev->ep0_copy_aborted = 1;
+	if (dev->state == STATE_DEV_UNCONNECTED)
 		goto exit;
 	dev->setup_out_pending = 0;
 	dev->setup_out_ready = 0;
 	dev->setup_out_error = 0;
+	dev->setup_out_len = 0;
 
 	INFO (dev, "disconnected\n");
 	next_event (dev, GADGETFS_DISCONNECT);
@@ -2307,11 +2469,17 @@ gadget_dev_open (struct inode *inode, struct file *fd)
 		dev->setup_abort = 0;
 		dev->ep0_req_queued = 0;
 		dev->ep0_zlp_queued = 0;
+		dev->ep0_zlp_defer_replay = 0;
 		dev->ep0_zlp_seq = 0;
 		dev->ep0_submitting = 0;
+		dev->ep0_copying = 0;
+		dev->ep0_copy_aborted = 0;
+		dev->ep0_setup_active = 0;
+		dev->setup_pending = 0;
 		dev->setup_out_pending = 0;
 		dev->setup_out_ready = 0;
 		dev->setup_out_error = 0;
+		dev->setup_out_len = 0;
 		dev->state = STATE_DEV_OPENED;
 		fd->private_data = dev;
 		get_dev (dev);

-- 
Git-155)

