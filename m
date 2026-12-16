From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Wed, 16 Dec 2026 15:55:28 +0300
Subject: [PATCH v2] mtd: core: pin the owner before calling ->_get_device()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-mtd-callbacks-v2-1-da50887a2929@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNyw6CMBBFf4XM2ho6xPpY+R+GRTudwigP0yLRE
 P5dwLXLk5x77gSJo3CCSzZB5FGS9N0CuMuAattVrMQvDJij0ahRtYNXZJvGWXokVYTA7oxWO/K
 wbJ6Rg7y33q38cXq5O9OwRlajljT08bMdjnr1/rVHrXJlDJqTPxyL4OlatVaaPfUtlPM8fwG+Y
 nu/vAAAAA==
X-Change-ID: 20261212-mtd-callbacks-3ffeb92a1bcd
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>
Cc: Alexander Usyskin <alexander.usyskin@intel.com>, 
 James Hilliard <james.hilliard1@gmail.com>, linux-mtd@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797425727; l=2424;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=Hg7a8FrNrTuipYiUbenRN3QaSAlyeQoaVCE85W4vV28=;
 b=ko+3bPL1/FJdYPPVnzbYUY3PdKnyaptFRVXdfGhJYYkPDNeiwnzJx2hnwSjg0f355czVbD631
 bDg68gmyi6pBIM1ZkL49YDgXwtFm4b9faSQGX0RNOiVNX7nN9kgJ1iI
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__get_mtd_device() calls the driver's ->_get_device() before taking
a reference to the owner module. If try_module_get() then fails,
it also calls ->_put_device() without a module reference.

Pin the owner before entering the driver. If the callback fails,
drop the reference and return the driver's error. On success,
__put_mtd_device() already drops the reference after ->_put_device().

Fixes: 79c4a5625021 ("mtd: call external _get and _put in right order")
Link: https://lore.kernel.org/all/sashiko-outbox-258556@kernel.org/

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
This is based on mtd/next. Commit ebe0c42dc15a ("mtd: core: drop
the module reference after ->_put_device()") already handles the
put path.

I built mtdcore.o for ARM and checked callback ordering, error
returns and reference counts with a host test using the two core
functions and stubbed callbacks. OpenAI Codex helped review the
ordering, prepare the patch and run the checks.
---
Changes in v2:
- Drop the RFC prefix and add the Fixes tag as requested by Miquèl.
- Keep only the get path change from patch 1.
- Drop patch 2. A failed partition lookup alone does not establish
  that it is safe to continue removing the master.
- Link to v1: https://lore.kernel.org/all/20261212-mtd-callbacks-v1-0-66268d573fdc@gmail.com/
---
 drivers/mtd/mtdcore.c | 14 +++++++-------
 1 file changed, 7 insertions(+), 7 deletions(-)

diff --git a/drivers/mtd/mtdcore.c b/drivers/mtd/mtdcore.c
index 06fb3f10916c..4f2b8c81b2fb 100644
--- a/drivers/mtd/mtdcore.c
+++ b/drivers/mtd/mtdcore.c
@@ -1341,19 +1341,19 @@ EXPORT_SYMBOL_GPL(get_mtd_device);
 int __get_mtd_device(struct mtd_info *mtd)
 {
 	struct mtd_info *master = mtd_get_master(mtd);
+	struct module *owner = master->owner;
 	bool master_ref = mtd == master || IS_ENABLED(CONFIG_MTD_PARTITIONED_MASTER);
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

---
base-commit: 921ae7b784ed3ffc2960c6d84c6f06e88f068780
change-id: 20261212-mtd-callbacks-3ffeb92a1bcd

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

