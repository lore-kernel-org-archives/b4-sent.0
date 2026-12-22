From: Bin Luo <luob87709@gmail.com>
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] usb: gadget: f_hid: use hidg->dev instead of
 func.config->cdev in file operations
Date: Tue, 22 Dec 2026 16:40:16 +0800
Message-ID: <20261222084016.399-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797928816; l=3893;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=mqOOmQre6PBe8wwkt4EU/I/gITE6nwPsO6Lod+Ly6nY=;
 b=fKjCgYKtqOqUEtAi8zKU0p2D/dBGNVFbVJFxHv7+Ivso+BFQi9l/qqVpJPOZW0X063LrkFgTj
 ci68Km95B+UCY3AsPAoL/Us2+UBlNFub3eDDYcpunCVfk1tyyASq3yK
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

Since commit 89ff3dfac604 ("usb: gadget: f_hid: fix f_hidg lifetime vs
cdev"), struct f_hidg is reference-counted via hidg->dev and intentionally
outlives hidg_unbind() and hidg_free() while userspace holds /dev/hidgN
open.

However, the character device file operations still dereference
hidg->func.config->cdev (and through ERROR(), cdev->gadget->dev):

1. f_hidg_get_report() unconditionally loads
   cdev = hidg->func.config->cdev on entry, and passes it to ERROR() when
   copy_from_user() fails.
2. f_hidg_write() passes hidg->func.config->cdev to ERROR() on its error
   paths (NULL req, copy_from_user() failure, disabled in_ep).

Once the gadget is unbound from the UDC, configfs_composite_unbind() clears
cdev->gadget to NULL, so ERROR(cdev, ...) triggers a NULL pointer
dereference in __dev_printk(). Once the configfs function symlink,
configuration, and gadget are removed while /dev/hidgN remains open,
hidg->func.config points to freed memory, so every
GADGET_HID_WRITE_GET_REPORT ioctl triggers a slab-use-after-free even with
a valid userspace buffer:

  BUG: KASAN: slab-use-after-free in f_hidg_get_report.isra.0+0x3f1/0x460
  Read of size 8 at addr ffff88800d0ce950 by task fhid_qa_test/98
  Call Trace:
   f_hidg_get_report.isra.0+0x3f1/0x460
   f_hidg_ioctl+0xc8/0xf0
   __x64_sys_ioctl+0x134/0x1c0
  Allocated by task 98:
   config_desc_make+0x1c1/0x5c0
   configfs_mkdir+0x485/0xf20
  Freed by task 98:
   kfree+0x303/0x530
   config_item_cleanup+0x115/0x190
   configfs_rmdir+0x7e5/0xa10

Log errors in f_hidg_write() and f_hidg_get_report() with dev_err() using
&hidg->dev, whose lifetime is guaranteed for the duration of open character
device file descriptors, and remove the stale cdev pointer lookup from
f_hidg_get_report().

Fixes: 89ff3dfac604 ("usb: gadget: f_hid: fix f_hidg lifetime vs cdev")
Fixes: a139c98f760e ("USB: gadget: f_hid: Add GET_REPORT via userspace IOCTL")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/usb/gadget/function/f_hid.c | 11 ++++-------
 1 file changed, 4 insertions(+), 7 deletions(-)

diff --git a/drivers/usb/gadget/function/f_hid.c b/drivers/usb/gadget/function/f_hid.c
index 428635e..48ca9ea 100644
--- a/drivers/usb/gadget/function/f_hid.c
+++ b/drivers/usb/gadget/function/f_hid.c
@@ -495,15 +495,14 @@ try_again:
 	spin_unlock_irqrestore(&hidg->write_spinlock, flags);
 
 	if (!req) {
-		ERROR(hidg->func.config->cdev, "hidg->req is NULL\n");
+		dev_err(&hidg->dev, "hidg->req is NULL\n");
 		status = -ESHUTDOWN;
 		goto release_write_pending;
 	}
 
 	status = copy_from_user(req->buf, buffer, count);
 	if (status != 0) {
-		ERROR(hidg->func.config->cdev,
-			"copy_from_user error\n");
+		dev_err(&hidg->dev, "copy_from_user error\n");
 		status = -EINVAL;
 		goto release_write_pending;
 	}
@@ -529,7 +528,7 @@ try_again:
 	spin_unlock_irqrestore(&hidg->write_spinlock, flags);
 
 	if (!hidg->in_ep->enabled) {
-		ERROR(hidg->func.config->cdev, "in_ep is disabled\n");
+		dev_err(&hidg->dev, "in_ep is disabled\n");
 		status = -ESHUTDOWN;
 		goto release_write_pending;
 	}
@@ -664,7 +663,6 @@ static int f_hidg_get_report_id(struct file *file, __u8 __user *buffer)
 static int f_hidg_get_report(struct file *file, struct usb_hidg_report __user *buffer)
 {
 	struct f_hidg			*hidg = file->private_data;
-	struct usb_composite_dev	*cdev = hidg->func.config->cdev;
 	unsigned long	flags;
 	struct report_entry *entry;
 	struct report_entry *ptr;
@@ -676,7 +674,7 @@ static int f_hidg_get_report(struct file *file, struct usb_hidg_report __user *b
 
 	if (copy_from_user(&entry->report_data, buffer,
 				sizeof(struct usb_hidg_report))) {
-		ERROR(cdev, "copy_from_user error\n");
+		dev_err(&hidg->dev, "copy_from_user error\n");
 		kfree(entry);
 		return -EINVAL;
 	}
-- 
2.43.0

