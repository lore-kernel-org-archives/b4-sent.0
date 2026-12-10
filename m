From: Daniel Scheller <d.scheller@gmx.net>
Date: Thu, 10 Dec 2026 12:23:27 +0100
Subject: [PATCH 6/6] media: dvb-frontends: mxl5xx: Fix so_cid typo in
 validate_sku()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mxl5xx-improvements-v1-6-c4443f31b5ef@gmx.net>
References: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
In-Reply-To: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901815; l=1579;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=fnlA/X2suFJS6xEjjA7Zo84OumUZgHjopLqg78Fi+Dw=;
 b=SctwfqZEdKGW4UoAOATOw3b6zMRgggSOEblG2qptJBLjgx2IGCH065rbBRT0E56mdxJURZkGH
 sjHXWcjDUwDARgzM7YYflOywmm+tLGj4xWkgibnM2bolh2lqQZ4pfn/
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For the initial submission of the driver code, when cleaning up the camel
case of the out-of-tree driver, the "prcmSoCId" variable was wrongly
translated to "prcm_so_cid". Fix this by renaming it to "prcm_soc_id".

No functional changes.

Fixes: 3c4e04153f9a ("media: dvb-frontends: MaxLinear MxL5xx DVB-S/S2 tuner-demodulator driver")
Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
 drivers/media/dvb-frontends/mxl5xx.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/drivers/media/dvb-frontends/mxl5xx.c b/drivers/media/dvb-frontends/mxl5xx.c
index 95fac6f9b644..a88ea93b398f 100644
--- a/drivers/media/dvb-frontends/mxl5xx.c
+++ b/drivers/media/dvb-frontends/mxl5xx.c
@@ -1495,18 +1495,18 @@ static int load_fw(struct mxl *state, struct mxl5xx_cfg *cfg)
 
 static int validate_sku(struct mxl *state)
 {
-	u32 pad_mux_bond = 0, prcm_chip_id = 0, prcm_so_cid = 0;
+	u32 pad_mux_bond = 0, prcm_chip_id = 0, prcm_soc_id = 0;
 	int status;
 	u32 type = state->base->type;
 
 	status = GET_REG_FIELD_DATA(PAD_MUX_BOND_OPTION, &pad_mux_bond);
 	status |= GET_REG_FIELD_DATA(PRCM_PRCM_CHIP_ID, &prcm_chip_id);
-	status |= GET_REG_FIELD_DATA(PRCM_AFE_SOC_ID, &prcm_so_cid);
+	status |= GET_REG_FIELD_DATA(PRCM_AFE_SOC_ID, &prcm_soc_id);
 	if (status)
 		return -1;
 
 	dev_info(state->i2cdev, "padMuxBond=%08x, prcmChipId=%08x, prcmSoCId=%08x\n",
-		pad_mux_bond, prcm_chip_id, prcm_so_cid);
+		pad_mux_bond, prcm_chip_id, prcm_soc_id);
 
 	if (prcm_chip_id != 0x560) {
 		switch (pad_mux_bond) {

-- 
2.56.1

