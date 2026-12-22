From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] usb: gadget: f_printer: fix cdev lifetime and rebind
 use-after-free
Date: Tue, 22 Dec 2026 16:55:38 +0800
Message-ID: <20261222085538.494-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797929738; l=7927;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=bba/VRWyvOchMbXAMkzm0aH1KrDWLnpFypKXAKtmtnw=;
 b=adySGFBUcj9Bku9KNbn08ftLWrCbdIFSMyDlBS2nm/RVIy+r2bLSKolmeUlZNOf0di1O5D9Ua
 6/2pCjMD/m7Bm56TS6gnNjYJZC7dgy2Eh0aXDkeizOk+igE1GP3n7g8
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

struct printer_dev embeds struct cdev printer_cdev directly and manages its
lifetime via an independent dev->kref that is dropped in printer_close()
(f_op->release) and gprinter_free().

This violates two VFS/cdev lifetime invariants and causes deterministic
use-after-free bugs:

1. Close after gadget removal (slab-use-after-free in cdev_put()):
   When userspace holds /dev/g_printerN open while the gadget is unbound
   and removed, gprinter_free() drops dev->kref from 2 to 1. On the final
   close(fd), __fput() invokes printer_close() first, which drops
   dev->kref to 0 and calls kfree(dev) -- freeing the embedded
   dev->printer_cdev -- before __fput() subsequently calls cdev_put() on
   that embedded cdev:

     BUG: KASAN: slab-use-after-free in cdev_put+0x49/0x50
     Read of size 8 at addr ffff88800f3ca290 by task fprinter_qa_tes/100
     Call Trace:
      cdev_put+0x49/0x50
      __fput+0x718/0xa80
      fput_close_sync+0xe2/0x190
      __x64_sys_close+0x78/0xd0
     Allocated by task 100:
      gprinter_alloc+0x8f/0x850
     Freed by task 100:
      kfree+0x303/0x530
      printer_close+0xff/0x170
      __fput+0x35e/0xa80
      __x64_sys_close+0x78/0xd0

   Similarly, a concurrent chrdev_open() holds a reference on
   printer_cdev.kobj without pinning dev->kref before printer_open() runs.

2. Rebinding while /dev/g_printerN is still open (live cdev_init()):
   If the gadget is unbound and bound again while an existing file
   descriptor still holds a reference to printer_cdev, printer_func_bind()
   calls cdev_init(&dev->printer_cdev, ...) on the live cdev, resetting
   its kobject refcount and list head and causing a refcount underflow /
   use-after-free when the original fd is closed:

     refcount_t: underflow; use-after-free.
     WARNING: lib/refcount.c:37 at refcount_warn_saturate+0xad/0xe0

Fix this by tying struct printer_dev lifetime to an embedded struct kobject
set as the parent of a dynamically allocated struct cdev (via cdev_alloc()
and cdev_set_parent() per bind):

- cdev_add() pins &dev->kobj until cdev_dynamic_release() frees the cdev
  after all open file descriptors have completed cdev_put(), guaranteeing
  struct printer_dev outlives printer_close(), cdev_put(), and concurrent
  chrdev_open() calls.
- Each bind allocates a fresh struct cdev, so rebinding while an old file
  descriptor remains open never reinitializes an in-use cdev.
- Clear dev->current_rx_req to NULL after freeing it in
  printer_func_unbind() to avoid a stale pointer on rebind.

Fixes: e8d5f92b8d30 ("usb: gadget: function: printer: fix use-after-free in __lock_acquire")
Fixes: 30adce93d5c4 ("usb: gadget: f_printer: take kref only for successful open")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/usb/gadget/function/f_printer.c |   47 ++++++++++++++++++++-----------
 1 file changed, 31 insertions(+), 16 deletions(-)

diff --git a/drivers/usb/gadget/function/f_printer.c b/drivers/usb/gadget/function/f_printer.c
index 10eeeed..9efe8ff 100644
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
@@ -1454,7 +1466,8 @@ static void printer_func_unbind(struct usb_configuration *c,
 	device_destroy(&usb_gadget_class, MKDEV(major, dev->minor));
 
 	/* Remove Character Device */
-	cdev_del(&dev->printer_cdev);
+	cdev_del(dev->printer_cdev);
+	dev->printer_cdev = NULL;
 
 	/* we must already have been disconnected ... no i/o may be active */
 	WARN_ON(!list_empty(&dev->tx_reqs_active));
@@ -1468,8 +1481,10 @@ static void printer_func_unbind(struct usb_configuration *c,
 		printer_req_free(dev->in_ep, req);
 	}
 
-	if (dev->current_rx_req != NULL)
+	if (dev->current_rx_req) {
 		printer_req_free(dev->out_ep, dev->current_rx_req);
+		dev->current_rx_req = NULL;
+	}
 
 	while (!list_empty(&dev->rx_reqs)) {
 		req = container_of(dev->rx_reqs.next,
@@ -1506,7 +1521,7 @@ static struct usb_function *gprinter_alloc(struct usb_function_instance *fi)
 		return ERR_PTR(-ENOMEM);
 	}
 
-	kref_init(&dev->kref);
+	kobject_init(&dev->kobj, &printer_dev_ktype);
 	++opts->refcnt;
 	dev->minor = opts->minor;
 	dev->pnp_string = &opts->pnp_string;
-- 
2.43.0

