From: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
Date: Fri, 18 Dec 2026 18:10:26 +0800
Subject: [PATCH v3 2/2] mtd: spi-nor: erase by die only when the dice split
 the flash evenly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-spinor-dice-v3-v3-2-4d2893a62235@gmail.com>
References: <20261218-b4-spinor-dice-v3-v3-0-4d2893a62235@gmail.com>
In-Reply-To: <20261218-b4-spinor-dice-v3-v3-0-4d2893a62235@gmail.com>
To: pratyush@kernel.org, mwalle@kernel.org
Cc: richard@nod.at, linux-mtd@lists.infradead.org, 
 linux-kernel@vger.kernel.org, miquel.raynal@bootlin.com, vigneshr@ti.com, 
 tudor.ambarus@linaro.org, Takahiro.Kuwano@infineon.com, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797588639; l=5696;
 i=ericyunlinchiang@gmail.com; s=buildserver; h=from:subject:message-id;
 bh=3aUU/C5cBEn9dgLxoeko+lfe1UJmVoxtvfzi1g/0em4=;
 b=AxMIgd708aSAoHhwZxEh0Xzn8oPSLoHp5o9mbnJx2YVyRzTrhEuy5quo17KCbKDCb280bgCkY
 KQOFbVmQ2lYA2f+JFhScRh4s6fy92BFcFIDsKqrArrrYF9/wEOP+R3+
X-Developer-Key: i=ericyunlinchiang@gmail.com; a=ed25519;
 pk=SLmxL70hUNjRfGszN4A3xVdFdXkbmwKTu3X58JWsH2I=
X-Endpoint-Received: by B4 Relay for ericyunlinchiang@gmail.com/buildserver with auth_id=1832
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

spi_nor_erase() uses die erase when the request covers the whole flash,
or when addr and len are multiples of die_size, tested with the mask
die_size - 1. die_size is mtd->size / n_dice. The size comes from the
BFPT density and the die count from the SCCR multi-chip map or a vendor
fixup, and nothing checks that they give equal, power-of-two dice. When
they do not:

- the mask test accepts requests that are not die aligned. With three
  dice on a 128 MiB flash (die_size 0x2aaaaaa), a 64 KiB erase at 0
  passes and becomes an erase of the whole first die;
- spi_nor_erase_dice() subtracts die_size until len is zero, which does
  not happen when len is not a multiple of it, so it keeps issuing die
  erases past the end of the flash (in the test it stopped only because
  the fake controller refused further commands). spi_nor_erase_dice()
  takes len as size_t; on 32-bit builds the subtraction wraps and can
  reach zero: with one die and a 96 MiB density, a 32 MiB erase at 0
  issued 43 whole-chip erases and returned success on ARM32.

Check the geometry once, in spi_nor_late_init_params(), after the SFDP
tables and all fixups (including the late_init ones that set n_dice)
have run. When n_dice does not divide the size into power-of-two dice,
warn and set SNOR_F_NO_DIE_ERASE; spi_nor_erase() then uses sector
erase for every request. This includes a whole-chip erase: on such a
table it is no longer one chip erase command but one erase per sector
(24576 with 4 KiB sectors on the 96 MiB single-die table), which is
slower but stays inside the flash. n_dice itself is kept: the Spansion
and Winbond ready and register helpers loop over it, and with n_dice 0
they would report the flash ready without polling any die. Without die
information (n_dice is 0) nothing changes. All in-tree flash_info sizes
are powers of two and the in-tree vendor die counts divide them, so no
supported part changes behaviour.

Found, fixed and tested with an AI coding assistant (Claude); reviewed
and submitted by the author.

Fixes: 9641423174d0 ("mtd: spi-nor: add erase die (chip) capability")
Signed-off-by: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
---
v2 -> v3:
- The geometry check moved from spi_nor_erase(), where it ran on every
  erase, to spi_nor_late_init_params(), after SFDP parsing and all
  fixups (Takahiro asked for the check after SFDP parsing). It sets the
  new SNOR_F_NO_DIE_ERASE flag (shown in debugfs) instead of being
  tested per request.
- New behaviour: when the size divides evenly but not into power-of-two
  dice (the 96 MiB single-die table), a whole-chip erase now uses sector
  erase too; v2 still sent one chip erase there.
---
 drivers/mtd/spi-nor/core.c    | 21 +++++++++++++++++++--
 drivers/mtd/spi-nor/core.h    |  1 +
 drivers/mtd/spi-nor/debugfs.c |  1 +
 3 files changed, 21 insertions(+), 2 deletions(-)

diff --git a/drivers/mtd/spi-nor/core.c b/drivers/mtd/spi-nor/core.c
index 91e140f47..d11f1fa30 100644
--- a/drivers/mtd/spi-nor/core.c
+++ b/drivers/mtd/spi-nor/core.c
@@ -1778,6 +1778,7 @@ static int spi_nor_erase(struct mtd_info *mtd, struct erase_info *instr)
 {
 	struct spi_nor *nor = mtd_to_spi_nor(mtd);
 	u8 n_dice = nor->params->n_dice;
+	bool die_erase = !(nor->params->flags & SNOR_F_NO_DIE_ERASE);
 	bool multi_die_erase = false;
 	u32 addr, len, rem;
 	size_t die_size;
@@ -1795,7 +1796,7 @@ static int spi_nor_erase(struct mtd_info *mtd, struct erase_info *instr)
 	addr = instr->addr;
 	len = instr->len;
 
-	if (n_dice) {
+	if (n_dice && die_erase) {
 		die_size = div_u64(mtd->size, n_dice);
 		if (!(len & (die_size - 1)) && !(addr & (die_size - 1)))
 			multi_die_erase = true;
@@ -1808,7 +1809,7 @@ static int spi_nor_erase(struct mtd_info *mtd, struct erase_info *instr)
 		return ret;
 
 	/* chip (die) erase? */
-	if (len == mtd->size || multi_die_erase) {
+	if ((len == mtd->size && die_erase) || multi_die_erase) {
 		ret = spi_nor_erase_dice(nor, addr, len, die_size);
 		if (ret)
 			goto erase_err;
@@ -2929,6 +2930,22 @@ static int spi_nor_late_init_params(struct spi_nor *nor)
 	if (params->n_banks > 1)
 		params->bank_size = div_u64(params->size, params->n_banks);
 
+	/*
+	 * Erasing by die needs the flash to split into n_dice equal parts of a
+	 * power-of-two size. The density and the die count may come from SFDP,
+	 * so check them once all fixups have run.
+	 */
+	if (params->n_dice) {
+		u32 rem;
+		u64 die_size = div_u64_rem(params->size, params->n_dice, &rem);
+
+		if (rem || !die_size || die_size & (die_size - 1)) {
+			dev_warn(nor->dev, "%u dice do not split %llu bytes into equal power-of-two parts, die erase disabled\n",
+				 params->n_dice, params->size);
+			params->flags |= SNOR_F_NO_DIE_ERASE;
+		}
+	}
+
 	return 0;
 }
 
diff --git a/drivers/mtd/spi-nor/core.h b/drivers/mtd/spi-nor/core.h
index 670182b3c..f52399ed0 100644
--- a/drivers/mtd/spi-nor/core.h
+++ b/drivers/mtd/spi-nor/core.h
@@ -109,6 +109,7 @@
  */
 enum spi_nor_option_flags {
 	SNOR_F_HAS_SR_TB	= BIT(0),
+	SNOR_F_NO_DIE_ERASE	= BIT(1),
 	SNOR_F_BROKEN_RESET	= BIT(2),
 	SNOR_F_4B_OPCODES	= BIT(3),
 	SNOR_F_HAS_4BAIT	= BIT(4),
diff --git a/drivers/mtd/spi-nor/debugfs.c b/drivers/mtd/spi-nor/debugfs.c
index f9ec5697a..25bd15881 100644
--- a/drivers/mtd/spi-nor/debugfs.c
+++ b/drivers/mtd/spi-nor/debugfs.c
@@ -14,6 +14,7 @@
 #define SNOR_F_NAME(name) [ilog2(SNOR_F_##name)] = #name
 static const char *const snor_f_names[] = {
 	SNOR_F_NAME(HAS_SR_TB),
+	SNOR_F_NAME(NO_DIE_ERASE),
 	SNOR_F_NAME(BROKEN_RESET),
 	SNOR_F_NAME(4B_OPCODES),
 	SNOR_F_NAME(HAS_4BAIT),

-- 
2.53.0

