From: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
Date: Fri, 18 Dec 2026 18:10:25 +0800
Subject: [PATCH v3 1/2] mtd: spi-nor: sfdp: keep the multi-chip dice when
 the SCCR map comes later
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-spinor-dice-v3-v3-1-4d2893a62235@gmail.com>
References: <20261218-b4-spinor-dice-v3-v3-0-4d2893a62235@gmail.com>
In-Reply-To: <20261218-b4-spinor-dice-v3-v3-0-4d2893a62235@gmail.com>
To: pratyush@kernel.org, mwalle@kernel.org
Cc: richard@nod.at, linux-mtd@lists.infradead.org, 
 linux-kernel@vger.kernel.org, miquel.raynal@bootlin.com, vigneshr@ti.com, 
 tudor.ambarus@linaro.org, Takahiro.Kuwano@infineon.com, 
 Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797588639; l=2004;
 i=ericyunlinchiang@gmail.com; s=buildserver; h=from:subject:message-id;
 bh=GNJkNwOX0KREpfIXcnooZspKhXH5k61YGGCktOt6r4w=;
 b=VM5ZkiS0pJ+wQNlSmKEhB12Embv/DPcSpalDpdhsVW9N54X5dVKFZsaKEXUxH0+Ytwnn0sz1W
 tnYYDisI5fHD+VVtHpsmvSpSlizy/H0T1QjMqECLZyKKdV7SmqnvD3d
X-Developer-Key: i=ericyunlinchiang@gmail.com; a=ed25519;
 pk=SLmxL70hUNjRfGszN4A3xVdFdXkbmwKTu3X58JWsH2I=
X-Endpoint-Received: by B4 Relay for ericyunlinchiang@gmail.com/buildserver with auth_id=1832
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

spi_nor_parse_sccr_mc() resizes params->vreg_offset to one entry per die
and fills entries 1 to n_dice - 1. Entry 0, the die 0 offset, comes from
spi_nor_parse_sccr(). The parameter headers can come in any order. When
the multi-chip map is listed before the SCCR map, spi_nor_parse_sccr()
later resets n_dice to 1 and the offsets of the other dice are lost.

Set n_dice to 1 in spi_nor_parse_sccr() only when it allocates
vreg_offset, so the dice of a multi-chip map parsed earlier are kept.

A multi-chip map without a usable SCCR map is left as is: Takahiro noted
that the Spansion parts that rely on vreg_offset have a usable SCCR map.

Found and tested with an AI coding assistant (Claude); the fix
(setting n_dice only when vreg_offset is allocated) was suggested by
Takahiro Kuwano. Reviewed and submitted by the author.

Fixes: 7ab8b810757a ("mtd: spi-nor: sfdp: Add support for SCCR map for multi-chip device")
Suggested-by: Takahiro Kuwano <Takahiro.Kuwano@infineon.com>
Signed-off-by: Eric Yun Lin Chiang <ericyunlinchiang@gmail.com>
---
v2 -> v3:
- Subject was "parse the SCCR multi-chip map after the SCCR map". The
  multi-chip map is parsed in table order again; the order case is
  fixed by setting n_dice only when the SCCR map allocates vreg_offset
  (Takahiro's suggestion). The v2 -EINVAL for a multi-chip map without
  an SCCR map is dropped (not needed, per Takahiro).
---
 drivers/mtd/spi-nor/sfdp.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/mtd/spi-nor/sfdp.c b/drivers/mtd/spi-nor/sfdp.c
index 39b0c530a..b1ebfc836 100644
--- a/drivers/mtd/spi-nor/sfdp.c
+++ b/drivers/mtd/spi-nor/sfdp.c
@@ -1398,9 +1398,9 @@ static int spi_nor_parse_sccr(struct spi_nor *nor,
 			ret = -ENOMEM;
 			goto out;
 		}
+		params->n_dice = 1;
 	}
 	params->vreg_offset[0] = dwords[SFDP_DWORD(1)];
-	params->n_dice = 1;
 
 	if (FIELD_GET(SCCR_DWORD22_OCTAL_DTR_EN_VOLATILE,
 		      dwords[SFDP_DWORD(22)]))

-- 
2.53.0

