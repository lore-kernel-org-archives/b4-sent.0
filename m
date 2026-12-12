From: Jing Lin <kayano050408@gmail.com>
Date: Sat, 12 Dec 2026 23:41:16 +0900
Subject: [PATCH v11 2/6] usb: gadget: gadgetfs: isolate ep0_write() buffer
 and reduce setup race
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-gadgetfs-ep0-v11-2-a3b194680dd5@gmail.com>
References: <20261212-gadgetfs-ep0-v11-0-a3b194680dd5@gmail.com>
In-Reply-To: <20261212-gadgetfs-ep0-v11-0-a3b194680dd5@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Alan Stern <stern@rowland.harvard.edu>, linux-usb@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 syzbot+c73e1942197af9f54ca3@syzkaller.appspotmail.com, 
 stable@vger.kernel.org, Jing Lin <kayano050408@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797086475; l=4520;
 i=kayano050408@gmail.com; s=20261106-gadgetfs-gmail;
 h=from:subject:message-id; bh=nXNADiB0/xUNmv7prJUHX/sjX9q/B3+2hhxj0oF8wOE=;
 b=2E3+r2mZP8khlFR0h9Yw5RkgxCYDEOjBqstrfvw6WS3vDhIp3c0kCNVi+hU0AD6Q0t+er29rC
 4fFh1o1CJu2AP7ygsWYiei9ukghTVwEp9qrBYKUJDmiokrlE2ruPDYV
X-Developer-Key: i=kayano050408@gmail.com; a=ed25519;
 pk=DtAI52kU3F0sVbAiS4n+5b4UKMnVF398eKHlj3H9KBY=
X-Endpoint-Received: by B4 Relay for kayano050408@gmail.com/20261106-gadgetfs-gmail with auth_id=1433
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For a delegated control-IN request, ep0_write() prepares dev->req and
copies the response from userspace with copy_from_user() after dropping
dev->lock.  A control request that arrives during that unlocked copy can
point req->buf at dev->dev or dev->config, letting copy_from_user()
overwrite a descriptor buffer, or supersede the transfer that userspace
is responding to.

Copy non-empty control-IN payloads from userspace into a private buffer
with memdup_user() before calling setup_req() or leaving STATE_DEV_SETUP,
and count setup callbacks in dev->setup_generation so ep0_write() can
discard a superseded response after retaking dev->lock.  This eliminates
the copy_from_user() race window, leaving only the unavoidable window
after dev->lock is dropped to call usb_ep_queue().

Fixes: 1da177e4c3f41 ("Linux-2.6.12-rc2")
Suggested-by: Alan Stern <stern@rowland.harvard.edu>
Cc: stable@vger.kernel.org
Signed-off-by: Jing Lin <kayano050408@gmail.com>
---
 drivers/usb/gadget/legacy/inode.c | 69 +++++++++++++++++++++++++++++----------
 1 file changed, 51 insertions(+), 18 deletions(-)

diff --git a/drivers/usb/gadget/legacy/inode.c b/drivers/usb/gadget/legacy/inode.c
index f2047e9c0..024bae89f 100644
--- a/drivers/usb/gadget/legacy/inode.c
+++ b/drivers/usb/gadget/legacy/inode.c
@@ -143,6 +143,7 @@ struct dev_data {
 					ep0_req_queued : 1;
 	unsigned			setup_wLength;
 	void				*ep0_req_buf;
+	unsigned int			setup_generation;
 
 	/* the rest is basically write-once */
 	struct usb_config_descriptor	*config, *hs_config;
@@ -1299,27 +1300,55 @@ ep0_write (struct file *fd, const char __user *buf, size_t len, loff_t *ptr)
 
 		len = min_t(size_t, len, dev->setup_wLength);
 		if (dev->setup_in) {
-			retval = setup_req (dev->gadget->ep0, dev->req, len);
-			if (retval == 0) {
-				dev->state = STATE_DEV_CONNECTED;
-				++dev->udc_usage;
-				spin_unlock_irq (&dev->lock);
-				if (copy_from_user (dev->req->buf, buf, len))
-					retval = -EFAULT;
+			unsigned int	generation = dev->setup_generation;
+			void		*kbuf = NULL;
+
+			if (len > 0) {
+				spin_unlock_irq(&dev->lock);
+				kbuf = memdup_user(buf, len);
 				spin_lock_irq(&dev->lock);
-				--dev->udc_usage;
-				if (retval < 0) {
-					clean_req(dev->req);
-				} else {
-					if (len < dev->setup_wLength)
-						dev->req->zero = 1;
-					retval = queue_ep0_req(dev, true);
-					if (retval == 0)
-						retval = len;
+				if (IS_ERR(kbuf))
+					return PTR_ERR(kbuf);
+
+				/*
+				 * Reject the write if a new control request
+				 * arrived while dev->lock was dropped.
+				 */
+				if (dev->setup_generation != generation) {
+					kfree(kbuf);
+					dev->setup_abort = 0;
+					/*
+					 * Do not overwrite STATE_DEV_UNCONNECTED
+					 * or STATE_DEV_UNBOUND.
+					 */
+					if (dev->state == STATE_DEV_SETUP)
+						dev->state = STATE_DEV_CONNECTED;
+					return -EIDRM;
 				}
+				if (dev->state != STATE_DEV_SETUP) {
+					kfree(kbuf);
+					return -ECANCELED;
+				}
+			}
 
-				return retval;
+			/* Pass 0 so setup_req() does not allocate a buffer */
+			retval = setup_req(dev->gadget->ep0, dev->req, 0);
+			if (retval == 0) {
+				dev->state = STATE_DEV_CONNECTED;
+				if (kbuf) {
+					dev->ep0_req_buf = kbuf;
+					dev->req->buf = kbuf;
+					dev->req->length = len;
+				}
+				if (len < dev->setup_wLength)
+					dev->req->zero = 1;
+				retval = queue_ep0_req(dev, true);
+				if (retval == 0)
+					retval = len;
+			} else {
+				kfree(kbuf);
 			}
+			return retval;
 
 		/* can stall some OUT transfers */
 		} else if (dev->setup_can_stall) {
@@ -1500,6 +1529,10 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 	u16				w_value = le16_to_cpu(ctrl->wValue);
 	u16				w_length = le16_to_cpu(ctrl->wLength);
 
+	spin_lock(&dev->lock);
+	/* invalidate userspace copies started for an older control request */
+	dev->setup_generation++;
+
 	if (w_length > RBUF_SIZE) {
 		if (ctrl->bRequestType & USB_DIR_IN) {
 			/* Cast away the const, we are going to overwrite on purpose. */
@@ -1508,11 +1541,11 @@ gadgetfs_setup (struct usb_gadget *gadget, const struct usb_ctrlrequest *ctrl)
 			*temp = cpu_to_le16(RBUF_SIZE);
 			w_length = RBUF_SIZE;
 		} else {
+			spin_unlock(&dev->lock);
 			return value;
 		}
 	}
 
-	spin_lock (&dev->lock);
 	if (dev->ep0_req_queued) {
 		/*
 		 * An earlier ep0 request is still being submitted or

-- 
Git-155)

