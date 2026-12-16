From: Alan Yeh <me@haeimalan.com>
Date: Wed, 16 Dec 2026 23:25:52 +0800
Subject: [PATCH v2] mtd: spinand: foresee: add support for F35UQA512M
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-f35uqa512m-v2-1-66eb4f44d35a@haeimalan.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/22NQQ6CQAxFr0K6dgytGYmuvIdhUUqRGgGdAaIh3
 F3ArcuXvP/+BFGDaYRzMkHQ0aJ17QK0S0Bqbm/qrFwYKKUjEnpXHfzwYo/UuIIoFaYsxSqDZfA
 MWtl7i13zH8ehuKv0a2E1aot9Fz7b24ir9zc8okPnS8kYRU6C/lKzWsMPbvfSNZDP8/wFe2DQY
 roAAAA=
X-Change-ID: 20261215-f35uqa512m-b220ca2701f7
To: Miquel Raynal <miquel.raynal@bootlin.com>, 
 Richard Weinberger <richard@nod.at>, Vignesh Raghavendra <vigneshr@ti.com>
Cc: linux-mtd@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Alan Yeh <me@haeimalan.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2069; i=me@haeimalan.com;
 s=default; h=from:subject:message-id;
 bh=0Z0OdDtaWh6kBmUColYF396MrEI31hVW5v/61v6dw4Q=;
 b=owGbwMvMwCX2VAkCGE+rJTFkK61tNJ13O3prGNu3WukM3bBj3tazXX8suTG/8HPPcYFO+ZmCp
 zomsjCIcTFYiimyeEm+CL78/+d+Ts+pr2HmsDKBDJEWaWAAAhYGvtzEvFIjHSM9U21DPUMjHQMd
 YwYuTgGYar1Whn/6TBqc6Qet7a4m/GCKrX9T/ejmPSntJ0nqJva8Sx3/9Oow/A8Me/W0gn96gVT
 hm/sbeU/E3k6xm1513fxBQYzuUZX5fXwA
X-Developer-Key: i=me@haeimalan.com; a=openpgp;
 fpr=4A19E853D3FFF9BF094995EBE522222222222222
X-Endpoint-Received: by B4 Relay for me@haeimalan.com/default with auth_id=1883
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the FORESEE F35UQA512M, a 512 Mbit 1.8 V SPI NAND used in the Xiaomi
AX3000E router. It is a smaller F35SQA001G: 2048 + 64 byte pages, 64
pages per block, 512 blocks of which at most 10 are bad, and 1-bit
on-die ECC per sector with the same status bits and spare layout. It
supports the same x1, x2 and x4 cache read and program load commands.

The entry and this description were drafted with an AI coding assistant
(Claude). The values were checked against the datasheet, and the ID
against the chip on the board.

Link: https://www.lcsc.com/datasheet/C5126825.pdf
Signed-off-by: Alan Yeh <me@haeimalan.com>
---
Changes in v2:
- Use my real name for authorship and Signed-off-by, as requested by
  Miquèl. No code changes.
- Link to v1: https://lore.kernel.org/r/20261215-f35uqa512m-v1-1-5dc7a1cc9c15@haeimalan.com
---
 drivers/mtd/nand/spi/foresee.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/mtd/nand/spi/foresee.c b/drivers/mtd/nand/spi/foresee.c
index c12591395..a342f2d37 100644
--- a/drivers/mtd/nand/spi/foresee.c
+++ b/drivers/mtd/nand/spi/foresee.c
@@ -123,6 +123,16 @@ static const struct spinand_info foresee_spinand_table[] = {
 		     SPINAND_HAS_QE_BIT,
 		     SPINAND_ECCINFO(&f35sqa002g_ooblayout,
 				     f35sqa002g_ecc_get_status)),
+	SPINAND_INFO("F35UQA512M",
+		     SPINAND_ID(SPINAND_READID_METHOD_OPCODE_DUMMY, 0x60, 0x60),
+		     NAND_MEMORG(1, 2048, 64, 64, 512, 10, 1, 1, 1),
+		     NAND_ECCREQ(1, 512),
+		     SPINAND_INFO_OP_VARIANTS(&read_cache_variants,
+					      &write_cache_variants,
+					      &update_cache_variants),
+		     SPINAND_HAS_QE_BIT,
+		     SPINAND_ECCINFO(&f35sqa002g_ooblayout,
+				     f35sqa002g_ecc_get_status)),
 	SPINAND_INFO("F35SQB002G",
 		     SPINAND_ID(SPINAND_READID_METHOD_OPCODE_DUMMY, 0x52, 0x52),
 		     NAND_MEMORG(1, 2048, 128, 64, 2048, 40, 1, 1, 1),

---
base-commit: 91d67e9cb907c85ad19e23bbb5657f467833c532
change-id: 20261215-f35uqa512m-b220ca2701f7

Best regards,
--  
Alan Yeh <me@haeimalan.com>

