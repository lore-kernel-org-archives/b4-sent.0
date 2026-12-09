From: Junho Cha <junho.cha@xcena.com>
Date: Wed, 09 Dec 2026 11:50:55 +0900
Subject: [PATCH] dax/device: Fail open of a disabled device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-junhomax-fix-dax-open-disabled-device-v1-1-e00f57ea93b7@xcena.com>
X-B4-Tracking: v=1; b=H4sIAA7CGGsC/yWNwQ6CMBBEf4Xs2Y1Qo6C/Yjxs2wWWSEu6YEgI/
 27R0+RNJm82UE7CCo9ig8QfUYkhQ3UqwPUUOkbxmcGU5laZ8o7DEvo40oqtrOhzxokDelGyb/b
 os8Mx1nXZVNdLa6luILumxHn/+3m+/qyLHdjNh/xYWFJGmyi4/qhikk7CeSSdOcG+fwFs00c4q
 QAAAA==
X-Change-ID: 20261209-junhomax-fix-dax-open-disabled-device-7708153fba78
To: Vishal Verma <vishal.l.verma@intel.com>, 
 Dave Jiang <dave.jiang@intel.com>, 
 Alison Schofield <alison.schofield@intel.com>
Cc: nvdimm@lists.linux.dev, linux-cxl@vger.kernel.org, 
 stable@vger.kernel.org, Junho Cha <junho.cha@xcena.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796784656; l=1661;
 i=junho.cha@xcena.com; s=20261113; h=from:subject:message-id;
 bh=IXGeCWQCikw4YZwFYL+jMAxjsWROOxxK4z4bFzfJbj4=;
 b=Xmu05akSZvWAcp0z+UeRSFHeWmOir5Yf+YUK0cWLO4C5DocufZkQTxUeCimXwRhLr9bNvzccc
 6Ay6G4XOAlbC3BFfegFLgwSVZLtvuqvOjZJSt807mERDBN9EJmb/b+S
X-Developer-Key: i=junho.cha@xcena.com; a=ed25519;
 pk=OkFm4PnuJSze1AVqDdvnpHO7nnDQIheH2qYwg2a6Dyc=
X-Endpoint-Received: by B4 Relay for junho.cha@xcena.com/20261113 with auth_id=1507
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mapping a device-dax file opened after the device is disabled can
cause a NULL pointer dereference in __check_vma(). An existing open
keeps the cdev reachable, allowing dax_open() to succeed with NULL
private data from dax_get_private().

Return -ENXIO from dax_open() when dax_get_private() returns NULL.

Tested with cxl_test and dax0.0 held open across "daxctl
disable-device dax0.0". Before this change, a new open succeeded but
mmap() oopsed. With it, open fails with -ENXIO. Opening and mapping
an enabled device still work.

Fixes: 9567da0b408a ("device-dax: Introduce bus + driver model")
Cc: stable@vger.kernel.org
Signed-off-by: Junho Cha <junho.cha@xcena.com>
---
Also tested on CXL Type 3 hardware with a v7.0-based distro kernel
(open only). With a holder across disable, the new open succeeded
with the stock module and failed with -ENXIO with this change.
---
 drivers/dax/device.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/dax/device.c b/drivers/dax/device.c
index e52f4886fbaa..e5e3cd30362f 100644
--- a/drivers/dax/device.c
+++ b/drivers/dax/device.c
@@ -336,6 +336,9 @@ static int dax_open(struct inode *inode, struct file *filp)
 	struct inode *__dax_inode = dax_inode(dax_dev);
 	struct dev_dax *dev_dax = dax_get_private(dax_dev);
 
+	if (!dev_dax)
+		return -ENXIO;
+
 	dev_dbg(&dev_dax->dev, "trace\n");
 	inode->i_mapping = __dax_inode->i_mapping;
 	inode->i_mapping->host = __dax_inode;

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261209-junhomax-fix-dax-open-disabled-device-7708153fba78

Best regards,
--  
Junho Cha <junho.cha@xcena.com>

