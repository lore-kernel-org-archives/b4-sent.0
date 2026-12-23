From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH v2] usb: gadget: f_printer: fix cdev lifetime and rebind
 use-after-free
Date: Wed, 23 Dec 2026 11:08:32 +0800
Message-ID: <20261223030832.361-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797995312; l=7477;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=NpWlcHyUsUB6vU2S4336lDKzogj13QJHgiH39Mg0mxM=;
 b=PwRBfalniLz0drojBlyrmr1xqjnqCoNBk5DhHbV6tB3vY9jqTuU2/CovvYbjFUrKOM06wHele
 QiclYAgxNbUClQYKENNFpffxsCIIT8+/Gz9fnvezslsJFaPyvxDBkdB
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

struct printer_dev embeds struct cdev directly and frees itself through
an independent dev->kref dropped in printer_close() and gprinter_free().
This breaks character device lifetime rules in two ways:

1. If userspace keeps /dev/g_printerN open across gadget unbind and
   removal, closing the fd runs printer_close() before __fput() calls
   cdev_put(). printer_close() drops the last dev->kref and frees dev
   together with the embedded cdev, causing a slab-use-after-free in
   cdev_put().

2. If the gadget is unbound and bound again while an old fd is still
   open, printer_func_bind() calls cdev_init() on the in-use embedded
   cdev, corrupting its kobject refcount and triggering a refcount
   underflow / use-after-free when the old fd is closed.

Replace dev->kref with an embedded struct kobject and allocate a fresh
struct cdev via cdev_alloc() on each bind with cdev_set_parent() pointed
at &dev->kobj. That keeps struct printer_dev alive until the last cdev
reference is released after cdev_put(), and avoids reinitializing a live
cdev on rebind.

Also clear dev->current_rx_req, dev->current_rx_bytes, and
dev->current_rx_buf under dev->lock when freeing dev->current_rx_req in
printer_func_unbind() so a partial read before unbind does not leave
stale RX state across rebind or in printer_poll().

Fixes: e8d5f92b8d30 ("usb: gadget: function: printer: fix use-after-free in __lock_acquire")
Fixes: b26394bd567e ("usb: gadget: f_printer: convert to new function interface with backward compatibility")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
Changes in v2:
- Also reset dev->current_rx_bytes and dev->current_rx_buf under dev->lock
  when freeing dev->current_rx_req in printer_func_unbind() so partial reads
  before unbind cannot leave dangling RX state after rebind.
- Replace Fixes: 30adce93d5c4 with Fixes: b26394bd567e.
- Tested on dummy_hcd KVM including a partial-read -> unbind -> rebind ->
  poll/read regression test in addition to close-after-removal and rebind
  cycles.
 drivers/usb/gadget/function/f_printer.c | 54 +++++++++++++++++--------
 1 file changed, 37 insertions(+), 17 deletions(-)

diff --git a/drivers/usb/gadget/function/f_printer.c b/drivers/usb/gadget/function/f_printer.c
index 10eeeed..b8afeae 100644
--- a/drivers/usb/gadget/function/f_printer.c
+++ b/drivers/usb/gadget/function/f_printer.c
@@ -31,7 +31,7 @@
 #include <linux/types.h>
 #include <linux/ctype.h>
 #include <linux/cdev.h>
-#include <linux/kref.h>
+#include <linux/kobject.h>
 
 #include <asm/byteorder.h>
 #include <linux/io.h>
@@ -70,7 +70,7 @@ struct printer_dev {
 	struct usb_gadget	*gadget;
 	s8			interface;
 	struct usb_ep		*in_ep, *out_ep;
-	struct kref             kref;
+	struct kobject		kobj;
 	struct list_head	rx_reqs;	/* List of free RX structs */
 	struct list_head	rx_reqs_active;	/* List of Active RX xfers */
 	struct list_head	rx_buffers;	/* List of completed xfers */
@@ -88,7 +88,7 @@ struct printer_dev {
 	u8			printer_status;
 	u8			reset_printer;
 	int			minor;
-	struct cdev		printer_cdev;
+	struct cdev		*printer_cdev;
 	u8			printer_cdev_open;
 	wait_queue_head_t	wait;
 	unsigned		q_len;
@@ -225,13 +225,17 @@ static inline struct usb_endpoint_descriptor *ep_desc(struct usb_gadget *gadget,
 
 /*-------------------------------------------------------------------------*/
 
-static void printer_dev_free(struct kref *kref)
+static void printer_dev_release(struct kobject *kobj)
 {
-	struct printer_dev *dev = container_of(kref, struct printer_dev, kref);
+	struct printer_dev *dev = container_of(kobj, struct printer_dev, kobj);
 
 	kfree(dev);
 }
 
+static const struct kobj_type printer_dev_ktype = {
+	.release = printer_dev_release,
+};
+
 static struct usb_request *
 printer_req_alloc(struct usb_ep *ep, unsigned len, gfp_t gfp_flags)
 {
@@ -348,7 +352,7 @@ printer_open(struct inode *inode, struct file *fd)
 	unsigned long		flags;
 	int			ret = -EBUSY;
 
-	dev = container_of(inode->i_cdev, struct printer_dev, printer_cdev);
+	dev = container_of(inode->i_cdev->kobj.parent, struct printer_dev, kobj);
 
 	spin_lock_irqsave(&dev->lock, flags);
 
@@ -363,7 +367,6 @@ printer_open(struct inode *inode, struct file *fd)
 		ret = 0;
 		/* Change the printer status to show that it's on-line. */
 		dev->printer_status |= PRINTER_SELECTED;
-		kref_get(&dev->kref);
 	}
 
 	spin_unlock_irqrestore(&dev->lock, flags);
@@ -384,8 +387,6 @@ printer_close(struct inode *inode, struct file *fd)
 	dev->printer_status &= ~PRINTER_SELECTED;
 	spin_unlock_irqrestore(&dev->lock, flags);
 
-	kref_put(&dev->kref, printer_dev_free);
-
 	return 0;
 }
 
@@ -1168,9 +1169,16 @@ autoconf_fail:
 	 * Register a character device as an interface to a user mode
 	 * program that handles the printer specific functionality.
 	 */
-	cdev_init(&dev->printer_cdev, &printer_io_operations);
-	dev->printer_cdev.owner = THIS_MODULE;
-	ret = cdev_add(&dev->printer_cdev, devt, 1);
+	dev->printer_cdev = cdev_alloc();
+	if (!dev->printer_cdev) {
+		ERROR(dev, "Failed to allocate char device\n");
+		ret = -ENOMEM;
+		goto fail_cdev_alloc;
+	}
+	dev->printer_cdev->ops = &printer_io_operations;
+	dev->printer_cdev->owner = THIS_MODULE;
+	cdev_set_parent(dev->printer_cdev, &dev->kobj);
+	ret = cdev_add(dev->printer_cdev, devt, 1);
 	if (ret) {
 		ERROR(dev, "Failed to open char device\n");
 		goto fail_cdev_add;
@@ -1179,6 +1187,10 @@ autoconf_fail:
 	return 0;
 
 fail_cdev_add:
+	dev->printer_cdev->kobj.parent = NULL;
+	kobject_put(&dev->printer_cdev->kobj);
+	dev->printer_cdev = NULL;
+fail_cdev_alloc:
 	device_destroy(&usb_gadget_class, devt);
 
 fail_rx_reqs:
@@ -1437,7 +1449,7 @@ static void gprinter_free(struct usb_function *f)
 
 	opts = container_of(f->fi, struct f_printer_opts, func_inst);
 
-	kref_put(&dev->kref, printer_dev_free);
+	kobject_put(&dev->kobj);
 	mutex_lock(&opts->lock);
 	--opts->refcnt;
 	mutex_unlock(&opts->lock);
@@ -1448,13 +1460,15 @@ static void printer_func_unbind(struct usb_configuration *c,
 {
 	struct printer_dev	*dev;
 	struct usb_request	*req;
+	unsigned long		flags;
 
 	dev = func_to_printer(f);
 
 	device_destroy(&usb_gadget_class, MKDEV(major, dev->minor));
 
 	/* Remove Character Device */
-	cdev_del(&dev->printer_cdev);
+	cdev_del(dev->printer_cdev);
+	dev->printer_cdev = NULL;
 
 	/* we must already have been disconnected ... no i/o may be active */
 	WARN_ON(!list_empty(&dev->tx_reqs_active));
@@ -1468,8 +1482,14 @@ static void printer_func_unbind(struct usb_configuration *c,
 		printer_req_free(dev->in_ep, req);
 	}
 
-	if (dev->current_rx_req != NULL)
-		printer_req_free(dev->out_ep, dev->current_rx_req);
+	spin_lock_irqsave(&dev->lock, flags);
+	req = dev->current_rx_req;
+	dev->current_rx_req = NULL;
+	dev->current_rx_bytes = 0;
+	dev->current_rx_buf = NULL;
+	spin_unlock_irqrestore(&dev->lock, flags);
+	if (req)
+		printer_req_free(dev->out_ep, req);
 
 	while (!list_empty(&dev->rx_reqs)) {
 		req = container_of(dev->rx_reqs.next,
@@ -1506,7 +1526,7 @@ static struct usb_function *gprinter_alloc(struct usb_function_instance *fi)
 		return ERR_PTR(-ENOMEM);
 	}
 
-	kref_init(&dev->kref);
+	kobject_init(&dev->kobj, &printer_dev_ktype);
 	++opts->refcnt;
 	dev->minor = opts->minor;
 	dev->pnp_string = &opts->pnp_string;
-- 
2.43.0


