From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sat, 12 Dec 2026 09:30:04 +0300
Subject: [PATCH RFC 1/2] mtd: Hold the owner across the device callbacks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-mtd-callbacks-v1-1-66268d573fdc@gmail.com>
References: <20261212-mtd-callbacks-v1-0-66268d573fdc@gmail.com>
In-Reply-To: <20261212-mtd-callbacks-v1-0-66268d573fdc@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>
Cc: James Hilliard <james.hilliard1@gmail.com>, 
 linux-mtd@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797057003; l=1998;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=ijXDVSvRF1/rmQPpA5yPOVKkCYFsfVMs3ry8g7VpQXs=;
 b=f6hZbR1TilsZ+f4069nxvVIXD7YreBxQ+3IIiU946U/6UtQHgaKd9Y2MMxEd2zP9EqRIsra8H
 7r7bdvKpTHzBLBgTL407U8t/vkGg1AUwRT1GUIXsy1rsFLU/gxykRCi
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An MTD driver may release its last private reference in _put_device().
Pin its module before invoking _get_device() and save the owner for the
matching put after _put_device() returns. This keeps both callbacks in
live code and avoids reading master after the driver can free it.

Link: https://lore.kernel.org/all/sashiko-outbox-258556@kernel.org/

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/mtd/mtdcore.c | 21 +++++++++++----------
 1 file changed, 11 insertions(+), 10 deletions(-)

diff --git a/drivers/mtd/mtdcore.c b/drivers/mtd/mtdcore.c
index b170c3144ca8..9140898bf2c0 100644
--- a/drivers/mtd/mtdcore.c
+++ b/drivers/mtd/mtdcore.c
@@ -1330,18 +1330,18 @@ EXPORT_SYMBOL_GPL(get_mtd_device);
 int __get_mtd_device(struct mtd_info *mtd)
 {
 	struct mtd_info *master = mtd_get_master(mtd);
+	struct module *owner = master->owner;
 	int err;
 
+	if (!try_module_get(owner))
+		return -ENODEV;
+
 	if (master->_get_device) {
 		err = master->_get_device(master);
-		if (err)
+		if (err) {
+			module_put(owner);
 			return err;
-	}
-
-	if (!try_module_get(master->owner)) {
-		if (master->_put_device)
-			master->_put_device(master);
-		return -ENODEV;
+		}
 	}
 
 	while (mtd) {
@@ -1435,6 +1435,7 @@ EXPORT_SYMBOL_GPL(put_mtd_device);
 void __put_mtd_device(struct mtd_info *mtd)
 {
 	struct mtd_info *master = mtd_get_master(mtd);
+	struct module *owner = master->owner;
 
 	while (mtd) {
 		/* kref_put() can relese mtd, so keep a reference mtd->parent */
@@ -1448,11 +1449,11 @@ void __put_mtd_device(struct mtd_info *mtd)
 	if (IS_ENABLED(CONFIG_MTD_PARTITIONED_MASTER))
 		kref_put(&master->refcnt, mtd_device_release);
 
-	module_put(master->owner);
-
-	/* must be the last as master can be freed in the _put_device */
+	/* _put_device() can free master. */
 	if (master->_put_device)
 		master->_put_device(master);
+
+	module_put(owner);
 }
 EXPORT_SYMBOL_GPL(__put_mtd_device);
 

-- 
2.53.0

