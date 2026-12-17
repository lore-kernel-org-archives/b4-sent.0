From: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
Date: Thu, 17 Dec 2026 18:40:34 +0800
Subject: [PATCH v2 2/3] mtd: spi-nor: sfdp: parse the SCCR multi-chip map
 after the SCCR map
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-spinor-dice-v2-v2-2-c3c9f1ade589@gmail.com>
References: <20261217-b4-spinor-dice-v2-v2-0-c3c9f1ade589@gmail.com>
In-Reply-To: <20261217-b4-spinor-dice-v2-v2-0-c3c9f1ade589@gmail.com>
To: pratyush@kernel.org, mwalle@kernel.org
Cc: miquel.raynal@bootlin.com, tudor.ambarus@linaro.org, 
 linux-kernel@vger.kernel.org, richard@nod.at, vigneshr@ti.com, 
 linux-mtd@lists.infradead.org, takahiro.kuwano@infineon.com, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797504050; l=3369;
 i=ericyunlinchiang@gmail.com; s=buildserver; h=from:subject:message-id;
 bh=R40x2EZRe15dMwa3UiPdqniWU/8GXEhdWEWPYEnBE1o=;
 b=U7uYeQpunXYN0pWCaV+CzLnPyvd0zmSJmtaN86Qy1HsHmOQTVvGsKgMAx+eIcjk5d0aRiUalK
 iPMjMYP7QGdDpRcYnsMW65NfUwKl0LG6NRZw8BRNt17wWMMhx/om/3d
X-Developer-Key: i=ericyunlinchiang@gmail.com; a=ed25519;
 pk=SLmxL70hUNjRfGszN4A3xVdFdXkbmwKTu3X58JWsH2I=
X-Endpoint-Received: by B4 Relay for ericyunlinchiang@gmail.com/buildserver with auth_id=1832
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

spi_nor_parse_sccr_mc() resizes params->vreg_offset to one entry per die
and fills entries 1 to n_dice - 1. Entry 0, the die 0 offset, comes from
spi_nor_parse_sccr(). When SFDP lists the multi-chip map but no usable
SCCR map (none, or one shorter than 22 DWORDs, which is rejected and
rolled back), vreg_offset is still NULL, devm_krealloc() allocates it
without zeroing, and entry 0 is never written. The Spansion fixups then
use it as the die 0 register address; their check
(!n_dice || !vreg_offset) does not catch it.

The parameter headers can come in any order, and when the multi-chip map
is listed before the SCCR map, spi_nor_parse_sccr() later resets n_dice
to 1 and the offsets of the other dice are lost.

Parse the multi-chip map after all other parameter tables, so it always
extends a parsed SCCR map, and reject it when there is none, so it is
dropped like any other bad optional table.

Found, fixed and tested with an AI coding assistant (Claude); reviewed
and submitted by the author.

Fixes: 7ab8b810757a ("mtd: spi-nor: sfdp: Add support for SCCR map for multi-chip device")
Signed-off-by: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
---
v1 -> v2:
- Subject was "ignore the SCCR multi-chip map without an SCCR map": the
  multi-chip map is now parsed after all other parameter tables, so a
  map listed before the SCCR map keeps its offsets (v1 left that case as
  it was). A multi-chip map without an SCCR map is still dropped.
---
 drivers/mtd/spi-nor/sfdp.c | 21 ++++++++++++++++++++-
 1 file changed, 20 insertions(+), 1 deletion(-)

diff --git a/drivers/mtd/spi-nor/sfdp.c b/drivers/mtd/spi-nor/sfdp.c
index 4d77354ee..4baa1285f 100644
--- a/drivers/mtd/spi-nor/sfdp.c
+++ b/drivers/mtd/spi-nor/sfdp.c
@@ -1422,6 +1422,14 @@ static int spi_nor_parse_sccr_mc(struct spi_nor *nor,
 	size_t len;
 	int ret;
 
+	/*
+	 * The table only describes the additional dice. Die 0 comes from the
+	 * SCCR map, so without a parsed SCCR map vreg_offset[0] would be left
+	 * uninitialised.
+	 */
+	if (!params->n_dice || !params->vreg_offset)
+		return -EINVAL;
+
 	len = sccr_mc_header->length * sizeof(*dwords);
 	dwords = kmalloc(len, GFP_KERNEL);
 	if (!dwords)
@@ -1537,6 +1545,7 @@ int spi_nor_check_sfdp_signature(struct spi_nor *nor)
 int spi_nor_parse_sfdp(struct spi_nor *nor)
 {
 	const struct sfdp_parameter_header *param_header, *bfpt_header;
+	const struct sfdp_parameter_header *sccr_mc_header = NULL;
 	struct sfdp_parameter_header *param_headers = NULL;
 	struct spi_nor_flash_parameter *save_params;
 	struct sfdp_header header;
@@ -1695,7 +1704,8 @@ int spi_nor_parse_sfdp(struct spi_nor *nor)
 			break;
 
 		case SFDP_SCCR_MAP_MC_ID:
-			err = spi_nor_parse_sccr_mc(nor, param_header);
+			/* It extends the SCCR map: parse it after the loop. */
+			sccr_mc_header = param_header;
 			break;
 
 		default:
@@ -1716,6 +1726,15 @@ int spi_nor_parse_sfdp(struct spi_nor *nor)
 		}
 	}
 
+	if (sccr_mc_header) {
+		save_params[1] = *nor->params;
+		if (spi_nor_parse_sccr_mc(nor, sccr_mc_header)) {
+			dev_warn(dev, "Failed to parse optional parameter table: %04x\n",
+				 SFDP_PARAM_HEADER_ID(sccr_mc_header));
+			*nor->params = save_params[1];
+		}
+	}
+
 	err = spi_nor_post_sfdp_fixups(nor);
 	if (err)
 		goto clear_sfdp_ptr;

-- 
2.53.0

