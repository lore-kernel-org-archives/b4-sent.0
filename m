From: Daniel Scheller <d.scheller@gmx.net>
Date: Thu, 10 Dec 2026 12:23:22 +0100
Subject: [PATCH 1/6] media: dvb-frontends: mxl5xx: Restore register field
 definitions for reads
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mxl5xx-improvements-v1-1-c4443f31b5ef@gmx.net>
References: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
In-Reply-To: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901815; l=4885;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=Cehbui/uZdWJFSsIh2D1F7kg483B0GwgF4rT1tVUF8Q=;
 b=fJh2GghoxHpfNGa5yEsqIOEsHMLJwC5pegBfY1HlLzK/HojChwsIGOx2nYdB2vwaEW+GZsZIO
 78bSF5mCARsA1+ciYZva5WH9kTXboLvHd1I5+qcaw2N4U8QWdnsaeKL
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MxL5xx driver contains several register field accesses where the
register address, bit offset and field width are passed directly to
read_by_mnemonic().

Restore the GET_REG_FIELD_DATA() macro and define the corresponding
register field identifiers in mxl5xx_regs.h. Convert the affected register
accesses to use these definitions instead of hardcoded values.

This brings the code back in line with the original out-of-tree
implementation and makes register field accesses more consistent and
easier to maintain.

This is the first of two patches covering all register read operations.

The register field definitions intentionally omit parentheses around the
comma-separated values, as these are expanded into individual function
arguments by GET_REG_FIELD_DATA().

Fixes: 3c4e04153f9a ("media: dvb-frontends: MaxLinear MxL5xx DVB-S/S2 tuner-demodulator driver")
Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
 drivers/media/dvb-frontends/mxl5xx.c      | 12 ++++++------
 drivers/media/dvb-frontends/mxl5xx_defs.h |  2 ++
 drivers/media/dvb-frontends/mxl5xx_regs.h |  9 +++++++--
 3 files changed, 15 insertions(+), 8 deletions(-)

diff --git a/drivers/media/dvb-frontends/mxl5xx.c b/drivers/media/dvb-frontends/mxl5xx.c
index faa2ff63175b..6bdb357fc985 100644
--- a/drivers/media/dvb-frontends/mxl5xx.c
+++ b/drivers/media/dvb-frontends/mxl5xx.c
@@ -1608,9 +1608,9 @@ static int validate_sku(struct mxl *state)
 	int status;
 	u32 type = state->base->type;
 
-	status = read_by_mnemonic(state, 0x90000190, 0, 3, &pad_mux_bond);
-	status |= read_by_mnemonic(state, 0x80030000, 0, 12, &prcm_chip_id);
-	status |= read_by_mnemonic(state, 0x80030004, 24, 8, &prcm_so_cid);
+	status = GET_REG_FIELD_DATA(PAD_MUX_BOND_OPTION, &pad_mux_bond);
+	status |= GET_REG_FIELD_DATA(PRCM_PRCM_CHIP_ID, &prcm_chip_id);
+	status |= GET_REG_FIELD_DATA(PRCM_AFE_SOC_ID, &prcm_so_cid);
 	if (status)
 		return -1;
 
@@ -1653,12 +1653,12 @@ static int get_fwinfo(struct mxl *state)
 	int status;
 	u32 val = 0;
 
-	status = read_by_mnemonic(state, 0x90000190, 0, 3, &val);
+	status = GET_REG_FIELD_DATA(PAD_MUX_BOND_OPTION, &val);
 	if (status)
 		return status;
 	dev_info(state->i2cdev, "chipID=%08x\n", val);
 
-	status = read_by_mnemonic(state, 0x80030004, 8, 8, &val);
+	status = GET_REG_FIELD_DATA(PRCM_AFE_CHIP_MMSK_VER, &val);
 	if (status)
 		return status;
 	dev_info(state->i2cdev, "chipVer=%08x\n", val);
@@ -1775,7 +1775,7 @@ static int probe(struct mxl *state, struct mxl5xx_cfg *cfg)
 
 	update_by_mnemonic(state, 0x80030014, 9, 1, 1);
 	update_by_mnemonic(state, 0x8003003C, 12, 1, 1);
-	status = read_by_mnemonic(state, 0x80030000, 12, 4, &chipver);
+	status = GET_REG_FIELD_DATA(PRCM_CHIP_VERSION, &chipver);
 	if (status)
 		state->base->chipversion = 0;
 	else
diff --git a/drivers/media/dvb-frontends/mxl5xx_defs.h b/drivers/media/dvb-frontends/mxl5xx_defs.h
index bf08d82ba2cc..c33c7e6b4ed1 100644
--- a/drivers/media/dvb-frontends/mxl5xx_defs.h
+++ b/drivers/media/dvb-frontends/mxl5xx_defs.h
@@ -148,6 +148,8 @@ enum MXL_HYDRA_HOST_CMD_ID_E {
 
 #define MXL_GET_REG_MASK_32(lsb_loc, num_of_bits) ((0xFFFFFFFF >> (32 - (num_of_bits))) << (lsb_loc))
 
+#define GET_REG_FIELD_DATA(field_name, data_ptr) read_by_mnemonic(state, field_name, data_ptr)
+
 #define FW_DL_SIGN (0xDEADBEEF)
 
 #define MBIN_FORMAT_VERSION               '1'
diff --git a/drivers/media/dvb-frontends/mxl5xx_regs.h b/drivers/media/dvb-frontends/mxl5xx_regs.h
index b38a13847033..61d6f5b2d23c 100644
--- a/drivers/media/dvb-frontends/mxl5xx_regs.h
+++ b/drivers/media/dvb-frontends/mxl5xx_regs.h
@@ -195,10 +195,14 @@
 
 /***************************************************************************/
 
-#define PAD_MUX_GPIO_00_SYNC_BASEADDR                          0x90000188
+#define PAD_MUX_GPIO_00_SYNC_BASEADDR                            0x90000188
 
+#define PRCM_AFE_SOC_ID                                          0x80030004, 24, 8
 
-#define PAD_MUX_UART_RX_C_PINMUX_BASEADDR 0x9000001C
+#define PAD_MUX_UART_RX_C_PINMUX_BASEADDR                        0x9000001C
+#define PAD_MUX_BOND_OPTION                                      0x90000190, 0, 3
+#define PRCM_CHIP_VERSION                                        0x80030000, 12, 4
+#define PRCM_AFE_CHIP_MMSK_VER                                   0x80030004, 8, 8
 
 #define   XPT_PACKET_GAP_MIN_BASEADDR                            0x90700044
 #define   XPT_NCO_COUNT_BASEADDR                                 0x90700238
@@ -206,6 +210,7 @@
 #define   XPT_NCO_COUNT_BASEADDR1                                0x9070023C
 
 /* V2 DigRF status register */
+#define   PRCM_PRCM_CHIP_ID                                      0x80030000, 0, 12
 
 #define   XPT_PID_BASEADDR                                       0x90708000
 

-- 
2.56.1

