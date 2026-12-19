From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sat, 19 Dec 2026 17:39:07 +0300
Subject: [PATCH v16 4/7] mtd: rawnand: stop software ECC on raw read
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-cs7542-nand-v16-4-76c5fac6bae5@gmail.com>
References: <20261219-b4-cs7542-nand-v16-0-76c5fac6bae5@gmail.com>
In-Reply-To: <20261219-b4-cs7542-nand-v16-0-76c5fac6bae5@gmail.com>
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>, 
 Arseniy Krasnov <AVKrasnov@sberdevices.ru>, 
 Thomas Gleixner <tglx@inhell4.tec.linutronix.de>, 
 David Woodhouse <dwmw2@infradead.org>, Fil Dunsky <filipp.dunsky@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-mtd@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797691144; l=2614;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=txlMmhdZZkJ2BDYFr12APGCG38cTTbyJ9kxMhfLXAAU=;
 b=PRFXMI64cGA9w0HkppzlFd/+Sn+7dS7erbX3AlzG00NJT9FmFqB6tpIltitAbv3UHGPRJz1VQ
 RhdLzlXbh5oDhJMCeTBelrUlUiIH9PIFpnL6wmisG++qOBdbTng1D0c
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A failed raw transfer can leave part of the data or spare area
unchanged. Propagate its error before calculating ECC or updating
the correction statistics. If the read failed during a retry,
restore the default threshold before deselecting the target.
Keep the first error if that cleanup also fails.

Fixes: 90424de8d064 ("[MTD] [NAND] Use ecc.read/write_page_raw consequently")
Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/mtd/nand/raw/nand_base.c | 21 +++++++++++++++------
 1 file changed, 15 insertions(+), 6 deletions(-)

diff --git a/drivers/mtd/nand/raw/nand_base.c b/drivers/mtd/nand/raw/nand_base.c
index c7f866fd934ce..9209a05379795 100644
--- a/drivers/mtd/nand/raw/nand_base.c
+++ b/drivers/mtd/nand/raw/nand_base.c
@@ -2953,7 +2953,9 @@ static int nand_read_page_swecc(struct nand_chip *chip, uint8_t *buf,
 	uint8_t *ecc_code = chip->ecc.code_buf;
 	unsigned int max_bitflips = 0;
 
-	chip->ecc.read_page_raw(chip, buf, 1, page);
+	ret = chip->ecc.read_page_raw(chip, buf, 1, page);
+	if (ret < 0)
+		return ret;
 
 	for (i = 0; eccsteps; eccsteps--, i += eccbytes, p += eccsize)
 		chip->ecc.calculate(chip, p, &ecc_calc[i]);
@@ -3551,11 +3553,10 @@ static int nand_do_read_ops(struct nand_chip *chip, loff_t from,
 
 			if (mtd->ecc_stats.failed - ecc_stats.failed) {
 				if (retry_mode + 1 < chip->read_retries) {
-					retry_mode++;
-					ret = nand_setup_read_retry(chip,
-							retry_mode);
+					ret = nand_setup_read_retry(chip, retry_mode + 1);
 					if (ret < 0)
 						break;
+					retry_mode++;
 
 					/* Reset ecc_stats; retry */
 					mtd->ecc_stats = ecc_stats;
@@ -3582,9 +3583,9 @@ static int nand_do_read_ops(struct nand_chip *chip, loff_t from,
 		/* Reset to retry mode 0 */
 		if (retry_mode) {
 			ret = nand_setup_read_retry(chip, 0);
+			retry_mode = 0;
 			if (ret < 0)
 				break;
-			retry_mode = 0;
 		}
 
 		if (!readlen)
@@ -3603,10 +3604,18 @@ static int nand_do_read_ops(struct nand_chip *chip, loff_t from,
 			nand_select_target(chip, chipnr);
 		}
 	}
+
+	/* Preserve the read error if restoring the default threshold fails. */
+	if (retry_mode && nand_setup_read_retry(chip, 0) < 0)
+		pr_warn_ratelimited("failed to restore NAND read retry mode\n");
+
 	nand_deselect_target(chip);
 
-	if (WARN_ON_ONCE(chip->cont_read.ongoing))
+	if (chip->cont_read.ongoing) {
+		/* A transfer error can end the loop before the last page. */
+		WARN_ON_ONCE(ret >= 0);
 		chip->cont_read.ongoing = false;
+	}
 
 	ops->retlen = ops->len - (size_t) readlen;
 	if (oob)

-- 
2.53.0

