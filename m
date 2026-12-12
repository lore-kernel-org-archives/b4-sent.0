From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sat, 12 Dec 2026 09:30:05 +0300
Subject: [PATCH RFC 2/2] mtd: Finish removing the master if a partition was
 already absent
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-mtd-callbacks-v1-2-66268d573fdc@gmail.com>
References: <20261212-mtd-callbacks-v1-0-66268d573fdc@gmail.com>
In-Reply-To: <20261212-mtd-callbacks-v1-0-66268d573fdc@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>
Cc: James Hilliard <james.hilliard1@gmail.com>, 
 linux-mtd@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797057003; l=1481;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=eBo4mgmPJAeJg9DOzQX+QgRFLwslWEeBbKXo4NYcMKs=;
 b=7kSCaSYhBY5Pt9q/HDFcbKsOTzP8zC1sLdHf4TrZHzXqQI7LEysf44zqsjn5eGF7M3gQQ+JFD
 i63nbLrsAFUDhNk7VmGmufQrlN2RKIwANxdowMcjkbthpiOFobhlLBg
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Partition removal walks the whole list and reports -ENODEV if an entry
is missing from the device table. The master may still be registered.
Drop its registration reference as usual and retain the partition error
for the caller. Preserve the existing early return for other errors.

Link: https://lore.kernel.org/all/sashiko-outbox-258556@kernel.org/

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/mtd/mtdcore.c | 14 +++++++++-----
 1 file changed, 9 insertions(+), 5 deletions(-)

diff --git a/drivers/mtd/mtdcore.c b/drivers/mtd/mtdcore.c
index 9140898bf2c0..24d307d88cfb 100644
--- a/drivers/mtd/mtdcore.c
+++ b/drivers/mtd/mtdcore.c
@@ -1204,7 +1204,7 @@ EXPORT_SYMBOL_GPL(mtd_device_parse_register);
  */
 int mtd_device_unregister(struct mtd_info *master)
 {
-	int err;
+	int err, ret;
 
 	if (master->_reboot) {
 		unregister_reboot_notifier(&master->reboot_notifier);
@@ -1220,13 +1220,17 @@ int mtd_device_unregister(struct mtd_info *master)
 			return err;
 	}
 	err = del_mtd_partitions(master);
-	if (err)
+	if (err && err != -ENODEV)
 		return err;
 
-	if (!device_is_registered(&master->dev))
-		return 0;
+	/* An already absent partition does not prevent removing the master. */
+	if (device_is_registered(&master->dev)) {
+		ret = del_mtd_device(master);
+		if (!err)
+			err = ret;
+	}
 
-	return del_mtd_device(master);
+	return err;
 }
 EXPORT_SYMBOL_GPL(mtd_device_unregister);
 

-- 
2.53.0

