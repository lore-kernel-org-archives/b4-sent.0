From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Tue, 01 Dec 2026 21:41:14 -0600
Subject: [PATCH] nbd: use sysfs_emit() in backend_show()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-kbug-l951-v1-1-dd4985088130@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFmTD2sC/yXM0QpAMBSA4VfRubayIxteRS6Mg4PQhpS8u+Hyq
 7//AkeWyUEeXGDpYMfL7CHDAOq+mjsS3HgDRqgkRlKMZu/ElCVSoNax0sakKkbw/Wqp5fN7FeV
 vt5uB6u0dwH0/ZlXejm0AAAA=
X-Change-ID: 20261201-kbug-l951-277367bb8632
To: Josef Bacik <josef@toxicpanda.com>, Jens Axboe <axboe@kernel.dk>
Cc: Prasanna Kumar Kalever <prasanna.kalever@redhat.com>, 
 Xiubo Li <xiubli@redhat.com>, Ming Lei <ming.lei@redhat.com>, 
 linux-block@vger.kernel.org, nbd@other.debian.org, 
 linux-kernel@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796182874; l=2522;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=fZVh1agEffWJ5OHtcoWzNpTYzjhzWNP3CvQbJKpT5AM=;
 b=gSMpOL6tQVrxYZX19MD2HSqFISmptNmlsOhb9yWxJps0bE7eY1kxZCOrR+lHl6147XoIA0Vml
 cLlQ665eW/TABdEESXsIDcLRS3j2G3SgTYkm/Wi8R/j2RjqJNKDs9jn
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

backend_show() prints nbd->backend into the sysfs buffer with
sprintf(). The string is the NBD_ATTR_BACKEND_IDENTIFIER attribute
that nbd_genl_connect() stores with nla_strdup(), and the netlink
policy for that attribute is NLA_STRING without a maximum length, so
it can be much longer than a page. The sysfs buffer is only PAGE_SIZE
bytes. If a device was connected with an identifier longer than
PAGE_SIZE - 2 bytes, reading /sys/block/nbdX/backend writes past the
end of the buffer.

Use sysfs_emit(), which limits the output to PAGE_SIZE. An identifier
that does not fit is truncated when shown.

Found by an automated code-checking tool. Reproduced with KASAN, which
reports a slab-out-of-bounds write in backend_show() when the attribute
of a device connected with a 7999-byte identifier is read. With this
change the report is gone and the read returns 4095 bytes.

Fixes: 6497ef8df568 ("nbd: provide a way for userspace processes to identify device backends")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
The NBD_ATTR_BACKEND_IDENTIFIER policy is left without a length limit, so
long identifiers are still accepted at connect time and only the sysfs
output is truncated. A .len in nbd_attr_policy could be added separately
if rejecting long identifiers at connect time is preferred.

Runtime test: QEMU, x86_64 defconfig + KASAN + BLK_DEV_NBD, on 348d25516523.
A 7999-byte identifier gives a KASAN slab-out-of-bounds report on read
before the patch, none after; a 12-byte one reads back unchanged in both.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): drivers/block/nbd.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).
---
 drivers/block/nbd.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/block/nbd.c b/drivers/block/nbd.c
index b2b27f90a7ed..f213ccd69463 100644
--- a/drivers/block/nbd.c
+++ b/drivers/block/nbd.c
@@ -254,7 +254,7 @@ static ssize_t backend_show(struct device *dev,
 	struct gendisk *disk = dev_to_disk(dev);
 	struct nbd_device *nbd = disk->private_data;
 
-	return sprintf(buf, "%s\n", nbd->backend ?: "");
+	return sysfs_emit(buf, "%s\n", nbd->backend ?: "");
 }
 
 static const struct device_attribute backend_attr = {

---
base-commit: 348d25516523c3edfec477d56abde2b2491dbf9d
change-id: 20261201-kbug-l951-277367bb8632

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

