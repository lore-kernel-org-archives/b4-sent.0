From: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
Date: Thu, 17 Dec 2026 18:40:33 +0800
Subject: [PATCH v2 1/3] mtd: spi-nor: spansion: fix the die count of 2 Gb
 parts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-spinor-dice-v2-v2-1-c3c9f1ade589@gmail.com>
References: <20261217-b4-spinor-dice-v2-v2-0-c3c9f1ade589@gmail.com>
In-Reply-To: <20261217-b4-spinor-dice-v2-v2-0-c3c9f1ade589@gmail.com>
To: pratyush@kernel.org, mwalle@kernel.org
Cc: miquel.raynal@bootlin.com, tudor.ambarus@linaro.org, 
 linux-kernel@vger.kernel.org, richard@nod.at, vigneshr@ti.com, 
 linux-mtd@lists.infradead.org, takahiro.kuwano@infineon.com, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797504050; l=7026;
 i=ericyunlinchiang@gmail.com; s=buildserver; h=from:subject:message-id;
 bh=j0gexywJEjA3WkdhkY2mZ6eqrt9yiG0gEIERu+efaCo=;
 b=764YIlxVYxoSX+l4ocNkt0QZcLwHfv6LUP9PQsbSaDq7op8a1qToP0wQ/psMVm1quz0nNKecB
 uWgW/wz+hWfB/1HVrvWcNSQRYlWwk9yKOobYbiNx9+ygaow14A7jdk0
X-Developer-Key: i=ericyunlinchiang@gmail.com; a=ed25519;
 pk=SLmxL70hUNjRfGszN4A3xVdFdXkbmwKTu3X58JWsH2I=
X-Endpoint-Received: by B4 Relay for ericyunlinchiang@gmail.com/buildserver with auth_id=1832
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The post_sfdp fixups of the s25hx_t and s28hx_t families set n_dice to 2
on 2 Gb parts; the code comment says some SFDP tables advertise four
dice. The assignment also raises the count when SFDP describes a
single die, for example an SCCR map without an SCCR multi-chip map:
spi_nor_parse_sccr() allocates one vreg_offset entry and sets n_dice to
1. The per-die loops (page size detection and status checks) then read
vreg_offset[1], which was never written, as a register address. The
volatile quad enable and octal DTR setup loops use the same entry.

The parts are dual-die, so keep at most two of the SFDP dice. When SFDP
describes a single die:

- s25hx_t: add die 1 (the datasheet's die 2) with the volatile register
  offset 08800000h from the public datasheet 002-12340 Rev *S (Chinese
  edition), table 87, p.206 (SCCR multi-chip map DWORD-1), but only when
  the die 0 offset from SFDP is 00800000h, the value of the same table on
  p.197 (SCCR map DWORD-1). Otherwise warn and use die 0 only.
- s28hx_t: no public document gives the die 1 offset, so keep the single
  die and warn.

Found, fixed and tested with an AI coding assistant (Claude); reviewed
and submitted by the author.

Fixes: df6def86b9dc ("mtd: spi-nor: spansion: Add support for s25hl02gt and s25hs02gt")
Fixes: 68a86d183390 ("mtd: spi-nor: spansion: add support for S28HS02GT")
Signed-off-by: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
---
v1 -> v2:
- Subject was "only lower the die count of 2 Gb parts": s25hx_t parts
  whose single SFDP die is at 00800000h now get die 1 from the datasheet
  (Takahiro); other single-die cases still keep one die, now with a
  warning.
- More than two SFDP dice are lowered to two, as in v1.

Tests: a KUnit suite (not part of this series) runs the real
spi_nor_parse_sfdp() under QEMU with a fake spi-mem controller, for 2 Gb
s25hx_t and s28hx_t IDs, with the datasheet's die offsets. Results on
x86_64 KASAN, ARM32 KASAN and x86_64 KMSAN, no sanitizer reports:
- SCCR plus a multi-chip map of 2 or of 4 dice, both families: two dice,
  die 1 registers read at 08800000h.
- SCCR only, s25hx_t: two dice, die 1 registers read at 08800000h.
- SCCR only with die 0 at another offset, s25hx_t: one die, one warning,
  die 1 never addressed.
- SCCR only, s28hx_t: one die, one warning, die 1 never addressed.
- 4 Gb density on the s25hx_t 2 Gb ID: unchanged.
On the unfixed base the single-die cases read die 1 at an unwritten
offset: KMSAN reports it, KASAN does not (devres rounds the allocation up
to the kmalloc bucket). The Write Any Register paths (quad enable, octal
DTR) were read, not run.
---
 drivers/mtd/spi-nor/spansion.c | 83 +++++++++++++++++++++++++++++++++++++++---
 1 file changed, 77 insertions(+), 6 deletions(-)

diff --git a/drivers/mtd/spi-nor/spansion.c b/drivers/mtd/spi-nor/spansion.c
index b1b14ed0f..fdcc4505d 100644
--- a/drivers/mtd/spi-nor/spansion.c
+++ b/drivers/mtd/spi-nor/spansion.c
@@ -22,6 +22,15 @@
 #define SPINOR_OP_RD_ANY_REG			0x65	/* Read any register */
 #define SPINOR_OP_WR_ANY_REG			0x71	/* Write any register */
 #define SPINOR_REG_CYPRESS_VREG			0x00800000
+/*
+ * Volatile registers of die 1 (the datasheet's die 2) of the S25 2 Gb parts:
+ * datasheet 002-12340 Rev *S (Chinese edition), table 87 "JEDEC SFDP Rev D
+ * parameter table", p.206, SFDP bytes 1C8h-1CBh ("Status, control and
+ * configuration register map offsets for multi-chip SPI memory devices
+ * DWORD-1"). The same table gives SPINOR_REG_CYPRESS_VREG for die 0 on p.197,
+ * bytes 158h-15Bh ("Status, control and configuration register map DWORD-1").
+ */
+#define SPINOR_REG_CYPRESS_2GB_DIE1_VREG	0x08800000
 #define SPINOR_REG_CYPRESS_STR1			0x0
 #define SPINOR_REG_CYPRESS_STR1V					\
 	(SPINOR_REG_CYPRESS_VREG + SPINOR_REG_CYPRESS_STR1)
@@ -632,11 +641,75 @@ s25hx_t_post_bfpt_fixup(struct spi_nor *nor,
 	return 0;
 }
 
+/**
+ * s25hx_t_fix_2gb_dice() - Correct the die count of the S25 2 Gb parts.
+ * @nor:	pointer to a 'struct spi_nor'
+ *
+ * The 2 Gb parts are made of two dice; keep at most two of the SFDP dice.
+ * When SFDP describes a single die at the datasheet's die 0 offset, add
+ * die 1 with the datasheet's offset. With any other die 0 offset the layout
+ * is not the datasheet's, so keep the single die.
+ *
+ * Return: 0 on success, -ENOMEM otherwise.
+ */
+static int s25hx_t_fix_2gb_dice(struct spi_nor *nor)
+{
+	struct spi_nor_flash_parameter *params = nor->params;
+	u32 *vreg_offset;
+
+	if (params->size != SZ_256M)
+		return 0;
+
+	if (params->n_dice >= 2) {
+		params->n_dice = 2;
+		return 0;
+	}
+
+	if (params->vreg_offset[0] != SPINOR_REG_CYPRESS_VREG) {
+		dev_warn(nor->dev, "SFDP describes one die at register offset %#x, not the datasheet's, using die 0 only\n",
+			 params->vreg_offset[0]);
+		return 0;
+	}
+
+	vreg_offset = devm_krealloc_array(nor->dev, params->vreg_offset, 2,
+					  sizeof(*vreg_offset), GFP_KERNEL);
+	if (!vreg_offset)
+		return -ENOMEM;
+
+	vreg_offset[1] = SPINOR_REG_CYPRESS_2GB_DIE1_VREG;
+	params->vreg_offset = vreg_offset;
+	params->n_dice = 2;
+
+	return 0;
+}
+
+/**
+ * s28hx_t_fix_2gb_dice() - Correct the die count of the S28 2 Gb parts.
+ * @nor:	pointer to a 'struct spi_nor'
+ *
+ * The 2 Gb parts are made of two dice; keep at most two of the SFDP dice.
+ * The register offset of die 1 is only known from SFDP, so when SFDP
+ * describes a single die, keep it and only use die 0.
+ */
+static void s28hx_t_fix_2gb_dice(struct spi_nor *nor)
+{
+	struct spi_nor_flash_parameter *params = nor->params;
+
+	if (params->size != SZ_256M)
+		return;
+
+	if (params->n_dice > 2)
+		params->n_dice = 2;
+	else if (params->n_dice < 2)
+		dev_warn(nor->dev, "SFDP describes one die and the die 1 register offset is not known, using die 0 only\n");
+}
+
 static int s25hx_t_post_sfdp_fixup(struct spi_nor *nor)
 {
 	struct spi_nor_flash_parameter *params = nor->params;
 	struct spi_nor_erase_type *erase_type = params->erase_map.erase_type;
 	unsigned int i;
+	int ret;
 
 	if (!params->n_dice || !params->vreg_offset) {
 		dev_err(nor->dev, "%s failed. The volatile register offset could not be retrieved from SFDP.\n",
@@ -644,9 +717,9 @@ static int s25hx_t_post_sfdp_fixup(struct spi_nor *nor)
 		return -EOPNOTSUPP;
 	}
 
-	/* The 2 Gb parts duplicate info and advertise 4 dice instead of 2. */
-	if (params->size == SZ_256M)
-		params->n_dice = 2;
+	ret = s25hx_t_fix_2gb_dice(nor);
+	if (ret)
+		return ret;
 
 	/*
 	 * In some parts, 3byte erase opcodes are advertised by 4BAIT.
@@ -715,9 +788,7 @@ static int s28hx_t_post_sfdp_fixup(struct spi_nor *nor)
 		return -EOPNOTSUPP;
 	}
 
-	/* The 2 Gb parts duplicate info and advertise 4 dice instead of 2. */
-	if (params->size == SZ_256M)
-		params->n_dice = 2;
+	s28hx_t_fix_2gb_dice(nor);
 
 	/*
 	 * On older versions of the flash the xSPI Profile 1.0 table has the

-- 
2.53.0

