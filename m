From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Sat, 19 Dec 2026 17:39:04 +0300
Subject: [PATCH v16 1/7] mtd: rawnand: allow explicit monolithic page I/O
 without ECC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-b4-cs7542-nand-v16-1-76c5fac6bae5@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797691144; l=2053;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=23wEQXrKZgO8FJ4GtiHeBO5qVpTNh7SuFNkgRgSgvd8=;
 b=DJeULG0QY7Ah2KGYiVYxC99LSMCO+LJSk520DrXmqBw5llrF6riGYmpHwE79wvwli0KovmESC
 RC0KV0qLYAeBsmL/g1xw5OxvV1Njddax/TijNGKPjie03h3b7+WJN4G
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some controllers need a combined data and OOB operation even when
ECC is disabled. Let those controllers request the standard
monolithic helpers for normal page I/O. Use the same functions
for raw and normal access in this mode.

A raw callback alone does not imply support for combined transfers
in every configuration. Leave existing controllers that only set
raw callbacks on their current path. When reading directly into
the destination buffer, skip the redundant copy.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/mtd/nand/raw/nand_base.c | 16 +++++++++++-----
 1 file changed, 11 insertions(+), 5 deletions(-)

diff --git a/drivers/mtd/nand/raw/nand_base.c b/drivers/mtd/nand/raw/nand_base.c
index fe8c6dcc9c071..6045a85cf9ff4 100644
--- a/drivers/mtd/nand/raw/nand_base.c
+++ b/drivers/mtd/nand/raw/nand_base.c
@@ -2863,7 +2863,7 @@ int nand_monolithic_read_page_raw(struct nand_chip *chip, u8 *buf,
 	if (ret)
 		return ret;
 
-	if (buf != chip->data_buf)
+	if (buf != read_buf)
 		memcpy(buf, read_buf, mtd->writesize);
 
 	return 0;
@@ -6301,11 +6301,17 @@ static int nand_scan_tail(struct nand_chip *chip)
 
 	case NAND_ECC_ENGINE_TYPE_NONE:
 		pr_warn("NAND_ECC_ENGINE_TYPE_NONE selected by board driver. This is not recommended!\n");
-		ecc->read_page = nand_read_page_raw;
-		ecc->write_page = nand_write_page_raw;
+		/*
+		 * A raw callback alone says nothing about normal page I/O.
+		 * Only use monolithic transfers when explicitly requested.
+		 */
+		if (ecc->read_page != nand_monolithic_read_page_raw)
+			ecc->read_page = nand_read_page_raw;
+		if (ecc->write_page != nand_monolithic_write_page_raw)
+			ecc->write_page = nand_write_page_raw;
+		ecc->read_page_raw = ecc->read_page;
+		ecc->write_page_raw = ecc->write_page;
 		ecc->read_oob = nand_read_oob_std;
-		ecc->read_page_raw = nand_read_page_raw;
-		ecc->write_page_raw = nand_write_page_raw;
 		ecc->write_oob = nand_write_oob_std;
 		ecc->size = mtd->writesize;
 		ecc->bytes = 0;

-- 
2.53.0

