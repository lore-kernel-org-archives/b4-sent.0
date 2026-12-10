From: Daniel Scheller <d.scheller@gmx.net>
Date: Thu, 10 Dec 2026 12:23:23 +0100
Subject: [PATCH 2/6] media: dvb-frontends: mxl5xx: Restore register field
 definitions for writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mxl5xx-improvements-v1-2-c4443f31b5ef@gmx.net>
References: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
In-Reply-To: <20261210-mxl5xx-improvements-v1-0-c4443f31b5ef@gmx.net>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901815; l=45306;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=33F5hfgas6Ozg4r7DRcdM8p1vHFu236Opg9aq654MaA=;
 b=OmkX+RNJl6fDJYEmkwhFShc8YoFNW7/DBO1vK5JTr6xhdghF/DO1V3WISOUm995bT0iuXxIUN
 Rr78SVYsIjsA3qA17AkQFy+j6L4OfyPDWcyOqCSACZNyC3y4L1PEv6h
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MxL5xx driver contains several register field writes where the register
address, bit offset and field width are passed directly to
update_by_mnemonic().

Restore the SET_REG_FIELD_DATA() macro and define the corresponding
register field identifiers in mxl5xx_regs.h. Convert the affected register
accesses and register field initializers to use these definitions instead
of hardcoded values.

This brings the code back in line with the original out-of-tree
implementation and makes register field accesses more consistent and easier
to maintain.

This is the second of two patches covering register field accesses,
complementing the previous patch for read operations.

The register field definitions intentionally omit parentheses around the
comma-separated values, as these are expanded into individual function
arguments by SET_REG_FIELD_DATA().

Fixes: 3c4e04153f9a ("media: dvb-frontends: MaxLinear MxL5xx DVB-S/S2 tuner-demodulator driver")
Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
 drivers/media/dvb-frontends/mxl5xx.c      | 483 ++++++++++++------------------
 drivers/media/dvb-frontends/mxl5xx_defs.h |   1 +
 drivers/media/dvb-frontends/mxl5xx_regs.h | 158 +++++++++-
 3 files changed, 350 insertions(+), 292 deletions(-)

diff --git a/drivers/media/dvb-frontends/mxl5xx.c b/drivers/media/dvb-frontends/mxl5xx.c
index 6bdb357fc985..b06435e854f0 100644
--- a/drivers/media/dvb-frontends/mxl5xx.c
+++ b/drivers/media/dvb-frontends/mxl5xx.c
@@ -807,7 +807,7 @@ static struct mxl_base *match_base(struct i2c_adapter  *i2c, u8 adr)
 static void cfg_dev_xtal(struct mxl *state, u32 freq, u32 cap, u32 enable)
 {
 	if (state->base->can_clkout || !enable)
-		update_by_mnemonic(state, 0x90200054, 23, 1, enable);
+		SET_REG_FIELD_DATA(AFE_REG_D2A_XTAL_EN_CLKOUT_1P8, enable);
 
 	if (freq == 24000000)
 		write_register(state, HYDRA_CRYSTAL_SETTING, 0);
@@ -909,7 +909,8 @@ static int do_firmware_download(struct mxl *state, u8 *mbin_buffer_ptr,
 			if ((((seg_address & 0x90760000) == 0x90760000) ||
 			     ((seg_address & 0x90740000) == 0x90740000)) &&
 			    (xcpu_fw_flag == MXL_FALSE)) {
-				update_by_mnemonic(state, 0x8003003C, 0, 1, 1);
+				SET_REG_FIELD_DATA(PRCM_PRCM_CPU_SOFT_RST_N,
+						   1);
 				msleep(200);
 				write_register(state, 0x90720000, 0);
 				usleep_range(10000, 11000);
@@ -966,7 +967,7 @@ static int firmware_download(struct mxl *state, u8 *mbin, u32 mbin_len)
 		return -1;
 
 	/* put CPU into reset */
-	status = update_by_mnemonic(state, 0x8003003C, 0, 1, 0);
+	status = SET_REG_FIELD_DATA(PRCM_PRCM_CPU_SOFT_RST_N, 0);
 	if (status)
 		return status;
 	usleep_range(1000, 2000);
@@ -1015,7 +1016,7 @@ static int firmware_download(struct mxl *state, u8 *mbin, u32 mbin_len)
 			return status;
 	} else {
 		/* Bring CPU out of reset */
-		status = update_by_mnemonic(state, 0x8003003C, 0, 1, 1);
+		status = SET_REG_FIELD_DATA(PRCM_PRCM_CPU_SOFT_RST_N, 1);
 		if (status)
 			return status;
 		/* Wait until FW boots */
@@ -1071,241 +1072,151 @@ static int cfg_ts_pad_mux(struct mxl *state, enum MXL_BOOL_E enable_serial_ts)
 	case MXL_HYDRA_DEVICE_541S:
 	case MXL_HYDRA_DEVICE_561S:
 	case MXL_HYDRA_DEVICE_581S:
-		status |= update_by_mnemonic(state, 0x90000170, 24, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_14_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000170, 28, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_15_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 0, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_16_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 4, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_17_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 8, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_18_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 12, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_19_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 16, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_20_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 20, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_21_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 24, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_22_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000174, 28, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_23_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000178, 0, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_24_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000178, 4, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_25_PINMUX_SEL,
 					     pad_mux_value);
-		status |= update_by_mnemonic(state, 0x90000178, 8, 3,
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_26_PINMUX_SEL,
 					     pad_mux_value);
 		break;
 
 	case MXL_HYDRA_DEVICE_544:
 	case MXL_HYDRA_DEVICE_542:
-		status |= update_by_mnemonic(state, 0x9000016C, 4, 3, 1);
-		status |= update_by_mnemonic(state, 0x9000016C, 8, 3, 0);
-		status |= update_by_mnemonic(state, 0x9000016C, 12, 3, 0);
-		status |= update_by_mnemonic(state, 0x9000016C, 16, 3, 0);
-		status |= update_by_mnemonic(state, 0x90000170, 0, 3, 0);
-		status |= update_by_mnemonic(state, 0x90000178, 12, 3, 1);
-		status |= update_by_mnemonic(state, 0x90000178, 16, 3, 1);
-		status |= update_by_mnemonic(state, 0x90000178, 20, 3, 1);
-		status |= update_by_mnemonic(state, 0x90000178, 24, 3, 1);
-		status |= update_by_mnemonic(state, 0x9000017C, 0, 3, 1);
-		status |= update_by_mnemonic(state, 0x9000017C, 4, 3, 1);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_01_PINMUX_SEL, 1);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_02_PINMUX_SEL, 0);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_03_PINMUX_SEL, 0);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_04_PINMUX_SEL, 0);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_08_PINMUX_SEL, 0);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_27_PINMUX_SEL, 1);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_28_PINMUX_SEL, 1);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_29_PINMUX_SEL, 1);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_30_PINMUX_SEL, 1);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_32_PINMUX_SEL, 1);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_33_PINMUX_SEL, 1);
 		if (enable_serial_ts == MXL_ENABLE) {
-			status |= update_by_mnemonic(state,
-				0x90000170, 4, 3, 0);
-			status |= update_by_mnemonic(state,
-				0x90000170, 8, 3, 0);
-			status |= update_by_mnemonic(state,
-				0x90000170, 12, 3, 0);
-			status |= update_by_mnemonic(state,
-				0x90000170, 16, 3, 0);
-			status |= update_by_mnemonic(state,
-				0x90000170, 20, 3, 1);
-			status |= update_by_mnemonic(state,
-				0x90000170, 24, 3, 1);
-			status |= update_by_mnemonic(state,
-				0x90000170, 28, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 0, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 4, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 8, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 12, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 16, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 20, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 24, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000174, 28, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000178, 0, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000178, 4, 3, 2);
-			status |= update_by_mnemonic(state,
-				0x90000178, 8, 3, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_09_PINMUX_SEL, 0);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_10_PINMUX_SEL, 0);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_11_PINMUX_SEL, 0);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_12_PINMUX_SEL, 0);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_13_PINMUX_SEL, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_14_PINMUX_SEL, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_15_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_16_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_17_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_18_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_19_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_20_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_21_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_22_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_23_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_24_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_25_PINMUX_SEL, 2);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_26_PINMUX_SEL, 2);
 		} else {
-			status |= update_by_mnemonic(state,
-				0x90000170, 4, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000170, 8, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000170, 12, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000170, 16, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000170, 20, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000170, 24, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000170, 28, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000174, 0, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000174, 4, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000174, 8, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000174, 12, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000174, 16, 3, 3);
-			status |= update_by_mnemonic(state,
-				0x90000174, 20, 3, 1);
-			status |= update_by_mnemonic(state,
-				0x90000174, 24, 3, 1);
-			status |= update_by_mnemonic(state,
-				0x90000174, 28, 3, 1);
-			status |= update_by_mnemonic(state,
-				0x90000178, 0, 3, 1);
-			status |= update_by_mnemonic(state,
-				0x90000178, 4, 3, 1);
-			status |= update_by_mnemonic(state,
-				0x90000178, 8, 3, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_09_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_10_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_11_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_12_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_13_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_14_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_15_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_16_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_17_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_18_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_19_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_20_PINMUX_SEL, 3);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_21_PINMUX_SEL, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_22_PINMUX_SEL, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_23_PINMUX_SEL, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_24_PINMUX_SEL, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_25_PINMUX_SEL, 1);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_26_PINMUX_SEL, 1);
 		}
 		break;
 
 	case MXL_HYDRA_DEVICE_568:
 		if (enable_serial_ts == MXL_FALSE) {
-			status |= update_by_mnemonic(state,
-				0x9000016C, 8, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x9000016C, 12, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x9000016C, 16, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x9000016C, 20, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x9000016C, 24, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x9000016C, 28, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000170, 0, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000170, 4, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000170, 8, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000170, 12, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000170, 16, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000170, 20, 3, 5);
-
-			status |= update_by_mnemonic(state,
-				0x90000170, 24, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 0, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 4, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 8, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 12, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 16, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 20, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 24, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 28, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000178, 0, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000178, 4, 3, pad_mux_value);
-
-			status |= update_by_mnemonic(state,
-				0x90000178, 8, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000178, 12, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000178, 16, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000178, 20, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000178, 24, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x90000178, 28, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x9000017C, 0, 3, 5);
-			status |= update_by_mnemonic(state,
-				0x9000017C, 4, 3, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_02_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_03_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_04_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_05_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_06_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_07_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_08_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_09_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_10_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_11_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_12_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_13_PINMUX_SEL, 5);
+
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_14_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_16_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_17_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_18_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_19_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_20_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_21_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_22_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_23_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_24_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_25_PINMUX_SEL, pad_mux_value);
+
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_26_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_27_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_28_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_29_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_30_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_31_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_32_PINMUX_SEL, 5);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_33_PINMUX_SEL, 5);
 		} else {
-			status |= update_by_mnemonic(state,
-				0x90000170, 4, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000170, 8, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000170, 12, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000170, 16, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000170, 20, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000170, 24, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000170, 28, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 0, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 4, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 8, 3, pad_mux_value);
-			status |= update_by_mnemonic(state,
-				0x90000174, 12, 3, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_09_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_10_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_11_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_12_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_13_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_14_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_15_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_16_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_17_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_18_PINMUX_SEL, pad_mux_value);
+			status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_19_PINMUX_SEL, pad_mux_value);
 		}
 		break;
 
-
 	case MXL_HYDRA_DEVICE_584:
 	default:
-		status |= update_by_mnemonic(state,
-			0x90000170, 4, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000170, 8, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000170, 12, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000170, 16, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000170, 20, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000170, 24, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000170, 28, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000174, 0, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000174, 4, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000174, 8, 3, pad_mux_value);
-		status |= update_by_mnemonic(state,
-			0x90000174, 12, 3, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_09_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_10_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_11_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_12_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_13_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_14_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_15_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_16_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_17_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_18_PINMUX_SEL, pad_mux_value);
+		status |= SET_REG_FIELD_DATA(PAD_MUX_DIGIO_19_PINMUX_SEL, pad_mux_value);
 		break;
 	}
 	return status;
@@ -1321,24 +1232,23 @@ static int set_drive_strength(struct mxl *state,
 	dev_info(state->i2cdev, "DIGIO = %08x\n", val);
 	dev_info(state->i2cdev, "set drive_strength = %u\n", ts_drive_strength);
 
-
-	stat |= update_by_mnemonic(state, 0x90000194, 0, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x90000194, 20, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x90000194, 24, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x90000198, 12, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x90000198, 16, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x90000198, 20, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x90000198, 24, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x9000019C, 0, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x9000019C, 4, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x9000019C, 8, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x9000019C, 24, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x9000019C, 28, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x900001A0, 0, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x900001A0, 4, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x900001A0, 20, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x900001A0, 24, 3, ts_drive_strength);
-	stat |= update_by_mnemonic(state, 0x900001A0, 28, 3, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_00, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_05, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_06, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_11, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_12, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_13, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_14, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_16, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_17, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_18, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_22, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_23, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_24, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_25, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_29, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_30, ts_drive_strength);
+	stat |= SET_REG_FIELD_DATA(PAD_MUX_PAD_DRV_DIGIO_31, ts_drive_strength);
 
 	return stat;
 }
@@ -1382,60 +1292,60 @@ static int config_ts(struct mxl *state, enum MXL_HYDRA_DEMOD_ID_E demod_id,
 	u32 clk_type = 0;
 
 	static const struct MXL_REG_FIELD_T xpt_sync_polarity[MXL_HYDRA_DEMOD_MAX] = {
-		{0x90700010, 8, 1}, {0x90700010, 9, 1},
-		{0x90700010, 10, 1}, {0x90700010, 11, 1},
-		{0x90700010, 12, 1}, {0x90700010, 13, 1},
-		{0x90700010, 14, 1}, {0x90700010, 15, 1} };
+		{XPT_SYNC_POLARITY0}, {XPT_SYNC_POLARITY1},
+		{XPT_SYNC_POLARITY2}, {XPT_SYNC_POLARITY3},
+		{XPT_SYNC_POLARITY4}, {XPT_SYNC_POLARITY5},
+		{XPT_SYNC_POLARITY6}, {XPT_SYNC_POLARITY7} };
 	static const struct MXL_REG_FIELD_T xpt_clock_polarity[MXL_HYDRA_DEMOD_MAX] = {
-		{0x90700010, 16, 1}, {0x90700010, 17, 1},
-		{0x90700010, 18, 1}, {0x90700010, 19, 1},
-		{0x90700010, 20, 1}, {0x90700010, 21, 1},
-		{0x90700010, 22, 1}, {0x90700010, 23, 1} };
+		{XPT_CLOCK_POLARITY0}, {XPT_CLOCK_POLARITY1},
+		{XPT_CLOCK_POLARITY2}, {XPT_CLOCK_POLARITY3},
+		{XPT_CLOCK_POLARITY4}, {XPT_CLOCK_POLARITY5},
+		{XPT_CLOCK_POLARITY6}, {XPT_CLOCK_POLARITY7} };
 	static const struct MXL_REG_FIELD_T xpt_valid_polarity[MXL_HYDRA_DEMOD_MAX] = {
-		{0x90700014, 0, 1}, {0x90700014, 1, 1},
-		{0x90700014, 2, 1}, {0x90700014, 3, 1},
-		{0x90700014, 4, 1}, {0x90700014, 5, 1},
-		{0x90700014, 6, 1}, {0x90700014, 7, 1} };
+		{XPT_VALID_POLARITY0}, {XPT_VALID_POLARITY1},
+		{XPT_VALID_POLARITY2}, {XPT_VALID_POLARITY3},
+		{XPT_VALID_POLARITY4}, {XPT_VALID_POLARITY5},
+		{XPT_VALID_POLARITY6}, {XPT_VALID_POLARITY7} };
 	static const struct MXL_REG_FIELD_T xpt_ts_clock_phase[MXL_HYDRA_DEMOD_MAX] = {
-		{0x90700018, 0, 3}, {0x90700018, 4, 3},
-		{0x90700018, 8, 3}, {0x90700018, 12, 3},
-		{0x90700018, 16, 3}, {0x90700018, 20, 3},
-		{0x90700018, 24, 3}, {0x90700018, 28, 3} };
+		{XPT_TS_CLK_PHASE0}, {XPT_TS_CLK_PHASE1},
+		{XPT_TS_CLK_PHASE2}, {XPT_TS_CLK_PHASE3},
+		{XPT_TS_CLK_PHASE4}, {XPT_TS_CLK_PHASE5},
+		{XPT_TS_CLK_PHASE6}, {XPT_TS_CLK_PHASE7} };
 	static const struct MXL_REG_FIELD_T xpt_lsb_first[MXL_HYDRA_DEMOD_MAX] = {
-		{0x9070000C, 16, 1}, {0x9070000C, 17, 1},
-		{0x9070000C, 18, 1}, {0x9070000C, 19, 1},
-		{0x9070000C, 20, 1}, {0x9070000C, 21, 1},
-		{0x9070000C, 22, 1}, {0x9070000C, 23, 1} };
+		{XPT_LSB_FIRST0}, {XPT_LSB_FIRST1},
+		{XPT_LSB_FIRST2}, {XPT_LSB_FIRST3},
+		{XPT_LSB_FIRST4}, {XPT_LSB_FIRST5},
+		{XPT_LSB_FIRST6}, {XPT_LSB_FIRST7} };
 	static const struct MXL_REG_FIELD_T xpt_sync_byte[MXL_HYDRA_DEMOD_MAX] = {
-		{0x90700010, 0, 1}, {0x90700010, 1, 1},
-		{0x90700010, 2, 1}, {0x90700010, 3, 1},
-		{0x90700010, 4, 1}, {0x90700010, 5, 1},
-		{0x90700010, 6, 1}, {0x90700010, 7, 1} };
+		{XPT_SYNC_FULL_BYTE0}, {XPT_SYNC_FULL_BYTE1},
+		{XPT_SYNC_FULL_BYTE2}, {XPT_SYNC_FULL_BYTE3},
+		{XPT_SYNC_FULL_BYTE4}, {XPT_SYNC_FULL_BYTE5},
+		{XPT_SYNC_FULL_BYTE6}, {XPT_SYNC_FULL_BYTE7} };
 	static const struct MXL_REG_FIELD_T xpt_enable_output[MXL_HYDRA_DEMOD_MAX] = {
-		{0x9070000C, 0, 1}, {0x9070000C, 1, 1},
-		{0x9070000C, 2, 1}, {0x9070000C, 3, 1},
-		{0x9070000C, 4, 1}, {0x9070000C, 5, 1},
-		{0x9070000C, 6, 1}, {0x9070000C, 7, 1} };
+		{XPT_ENABLE_OUTPUT0}, {XPT_ENABLE_OUTPUT1},
+		{XPT_ENABLE_OUTPUT2}, {XPT_ENABLE_OUTPUT3},
+		{XPT_ENABLE_OUTPUT4}, {XPT_ENABLE_OUTPUT5},
+		{XPT_ENABLE_OUTPUT6}, {XPT_ENABLE_OUTPUT7} };
 	static const struct MXL_REG_FIELD_T xpt_err_replace_sync[MXL_HYDRA_DEMOD_MAX] = {
-		{0x9070000C, 24, 1}, {0x9070000C, 25, 1},
-		{0x9070000C, 26, 1}, {0x9070000C, 27, 1},
-		{0x9070000C, 28, 1}, {0x9070000C, 29, 1},
-		{0x9070000C, 30, 1}, {0x9070000C, 31, 1} };
+		{XPT_ERROR_REPLACE_SYNC0}, {XPT_ERROR_REPLACE_SYNC1},
+		{XPT_ERROR_REPLACE_SYNC2}, {XPT_ERROR_REPLACE_SYNC3},
+		{XPT_ERROR_REPLACE_SYNC4}, {XPT_ERROR_REPLACE_SYNC5},
+		{XPT_ERROR_REPLACE_SYNC6}, {XPT_ERROR_REPLACE_SYNC7} };
 	static const struct MXL_REG_FIELD_T xpt_err_replace_valid[MXL_HYDRA_DEMOD_MAX] = {
-		{0x90700014, 8, 1}, {0x90700014, 9, 1},
-		{0x90700014, 10, 1}, {0x90700014, 11, 1},
-		{0x90700014, 12, 1}, {0x90700014, 13, 1},
-		{0x90700014, 14, 1}, {0x90700014, 15, 1} };
+		{XPT_ERROR_REPLACE_VALID0}, {XPT_ERROR_REPLACE_VALID1},
+		{XPT_ERROR_REPLACE_VALID2}, {XPT_ERROR_REPLACE_VALID3},
+		{XPT_ERROR_REPLACE_VALID4}, {XPT_ERROR_REPLACE_VALID5},
+		{XPT_ERROR_REPLACE_VALID6}, {XPT_ERROR_REPLACE_VALID7} };
 	static const struct MXL_REG_FIELD_T xpt_continuous_clock[MXL_HYDRA_DEMOD_MAX] = {
-		{0x907001D4, 0, 1}, {0x907001D4, 1, 1},
-		{0x907001D4, 2, 1}, {0x907001D4, 3, 1},
-		{0x907001D4, 4, 1}, {0x907001D4, 5, 1},
-		{0x907001D4, 6, 1}, {0x907001D4, 7, 1} };
+		{XPT_TS_CLK_OUT_EN0}, {XPT_TS_CLK_OUT_EN1},
+		{XPT_TS_CLK_OUT_EN2}, {XPT_TS_CLK_OUT_EN3},
+		{XPT_TS_CLK_OUT_EN4}, {XPT_TS_CLK_OUT_EN5},
+		{XPT_TS_CLK_OUT_EN6}, {XPT_TS_CLK_OUT_EN7} };
 	static const struct MXL_REG_FIELD_T xpt_nco_clock_rate[MXL_HYDRA_DEMOD_MAX] = {
-		{0x90700044, 16, 8}, {0x90700238, 0, 8},
-		{0x90700238, 8, 8}, {0x90700238, 16, 8},
-		{0x90700238, 24, 8}, {0x9070023C, 0, 8},
-		{0x9070023C, 8, 8}, {0x9070023C, 16, 8} };
+		{XPT_NCO_COUNT_MIN0}, {XPT_NCO_COUNT_MIN1},
+		{XPT_NCO_COUNT_MIN2}, {XPT_NCO_COUNT_MIN3},
+		{XPT_NCO_COUNT_MIN4}, {XPT_NCO_COUNT_MIN5},
+		{XPT_NCO_COUNT_MIN6}, {XPT_NCO_COUNT_MIN7} };
 
 	demod_id = state->base->ts_map[demod_id];
 
@@ -1444,8 +1354,7 @@ static int config_ts(struct mxl *state, enum MXL_HYDRA_DEMOD_ID_E demod_id,
 		    MXL_HYDRA_MPEG_MODE_PARALLEL) {
 		} else {
 			cfg_ts_pad_mux(state, MXL_TRUE);
-			update_by_mnemonic(state,
-				0x90700010, 27, 1, MXL_FALSE);
+			SET_REG_FIELD_DATA(XPT_ENABLE_PARALLEL_OUTPUT, MXL_FALSE);
 		}
 	}
 
@@ -1459,7 +1368,7 @@ static int config_ts(struct mxl *state, enum MXL_HYDRA_DEMOD_ID_E demod_id,
 			xpt_nco_clock_rate[demod_id].num_of_bits, /* Num of bits */
 			nco_count_min); /* Data */
 	} else
-		update_by_mnemonic(state, 0x90700044, 16, 8, nco_count_min);
+		SET_REG_FIELD_DATA(XPT_NCO_COUNT_MIN, nco_count_min);
 
 	if (mpeg_out_param_ptr->mpeg_clk_type == MXL_HYDRA_MPEG_CLK_CONTINUOUS)
 		clk_type = 1;
@@ -1471,7 +1380,7 @@ static int config_ts(struct mxl *state, enum MXL_HYDRA_DEMOD_ID_E demod_id,
 			xpt_continuous_clock[demod_id].num_of_bits,
 			clk_type);
 	} else
-		update_by_mnemonic(state, 0x907001D4, 8, 1, clk_type);
+		SET_REG_FIELD_DATA(XPT_TS_CLK_OUT_EN_PARALLEL, clk_type);
 
 	status |= update_by_mnemonic(state,
 		xpt_sync_polarity[demod_id].reg_addr,
@@ -1567,16 +1476,16 @@ static int config_ts(struct mxl *state, enum MXL_HYDRA_DEMOD_ID_E demod_id,
 
 static int config_mux(struct mxl *state)
 {
-	update_by_mnemonic(state, 0x9070000C, 0, 1, 0);
-	update_by_mnemonic(state, 0x9070000C, 1, 1, 0);
-	update_by_mnemonic(state, 0x9070000C, 2, 1, 0);
-	update_by_mnemonic(state, 0x9070000C, 3, 1, 0);
-	update_by_mnemonic(state, 0x9070000C, 4, 1, 0);
-	update_by_mnemonic(state, 0x9070000C, 5, 1, 0);
-	update_by_mnemonic(state, 0x9070000C, 6, 1, 0);
-	update_by_mnemonic(state, 0x9070000C, 7, 1, 0);
-	update_by_mnemonic(state, 0x90700008, 0, 2, 1);
-	update_by_mnemonic(state, 0x90700008, 2, 2, 1);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT0, 0);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT1, 0);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT2, 0);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT3, 0);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT4, 0);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT5, 0);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT6, 0);
+	SET_REG_FIELD_DATA(XPT_ENABLE_OUTPUT7, 0);
+	SET_REG_FIELD_DATA(XPT_STREAM_MUXMODE0, 1);
+	SET_REG_FIELD_DATA(XPT_STREAM_MUXMODE1, 1);
 	return 0;
 }
 
@@ -1773,8 +1682,8 @@ static int probe(struct mxl *state, struct mxl5xx_cfg *cfg)
 	if (status)
 		return status;
 
-	update_by_mnemonic(state, 0x80030014, 9, 1, 1);
-	update_by_mnemonic(state, 0x8003003C, 12, 1, 1);
+	SET_REG_FIELD_DATA(PRCM_AFE_REG_CLOCK_ENABLE, 1);
+	SET_REG_FIELD_DATA(PRCM_PRCM_AFE_REG_SOFT_RST_N, 1);
 	status = GET_REG_FIELD_DATA(PRCM_CHIP_VERSION, &chipver);
 	if (status)
 		state->base->chipversion = 0;
diff --git a/drivers/media/dvb-frontends/mxl5xx_defs.h b/drivers/media/dvb-frontends/mxl5xx_defs.h
index c33c7e6b4ed1..615b0acb5b4c 100644
--- a/drivers/media/dvb-frontends/mxl5xx_defs.h
+++ b/drivers/media/dvb-frontends/mxl5xx_defs.h
@@ -149,6 +149,7 @@ enum MXL_HYDRA_HOST_CMD_ID_E {
 #define MXL_GET_REG_MASK_32(lsb_loc, num_of_bits) ((0xFFFFFFFF >> (32 - (num_of_bits))) << (lsb_loc))
 
 #define GET_REG_FIELD_DATA(field_name, data_ptr) read_by_mnemonic(state, field_name, data_ptr)
+#define SET_REG_FIELD_DATA(field_name, data) update_by_mnemonic(state, field_name, data)
 
 #define FW_DL_SIGN (0xDEADBEEF)
 
diff --git a/drivers/media/dvb-frontends/mxl5xx_regs.h b/drivers/media/dvb-frontends/mxl5xx_regs.h
index 61d6f5b2d23c..d614309e9528 100644
--- a/drivers/media/dvb-frontends/mxl5xx_regs.h
+++ b/drivers/media/dvb-frontends/mxl5xx_regs.h
@@ -195,19 +195,167 @@
 
 /***************************************************************************/
 
+#define AFE_REG_D2A_XTAL_EN_CLKOUT_1P8                           0x90200054, 23, 1
+
 #define PAD_MUX_GPIO_00_SYNC_BASEADDR                            0x90000188
 
 #define PRCM_AFE_SOC_ID                                          0x80030004, 24, 8
 
 #define PAD_MUX_UART_RX_C_PINMUX_BASEADDR                        0x9000001C
 #define PAD_MUX_BOND_OPTION                                      0x90000190, 0, 3
+#define PAD_MUX_DIGIO_01_PINMUX_SEL                              0x9000016C, 4, 3
+#define PAD_MUX_DIGIO_02_PINMUX_SEL                              0x9000016C, 8, 3
+#define PAD_MUX_DIGIO_03_PINMUX_SEL                              0x9000016C, 12, 3
+#define PAD_MUX_DIGIO_04_PINMUX_SEL                              0x9000016C, 16, 3
+#define PAD_MUX_DIGIO_05_PINMUX_SEL                              0x9000016C, 20, 3
+#define PAD_MUX_DIGIO_06_PINMUX_SEL                              0x9000016C, 24, 3
+#define PAD_MUX_DIGIO_07_PINMUX_SEL                              0x9000016C, 28, 3
+#define PAD_MUX_DIGIO_08_PINMUX_SEL                              0x90000170, 0, 3
+#define PAD_MUX_DIGIO_09_PINMUX_SEL                              0x90000170, 4, 3
+#define PAD_MUX_DIGIO_10_PINMUX_SEL                              0x90000170, 8, 3
+#define PAD_MUX_DIGIO_11_PINMUX_SEL                              0x90000170, 12, 3
+#define PAD_MUX_DIGIO_12_PINMUX_SEL                              0x90000170, 16, 3
+#define PAD_MUX_DIGIO_13_PINMUX_SEL                              0x90000170, 20, 3
+#define PAD_MUX_DIGIO_14_PINMUX_SEL                              0x90000170, 24, 3
+#define PAD_MUX_DIGIO_15_PINMUX_SEL                              0x90000170, 28, 3
+#define PAD_MUX_DIGIO_16_PINMUX_SEL                              0x90000174, 0, 3
+#define PAD_MUX_DIGIO_17_PINMUX_SEL                              0x90000174, 4, 3
+#define PAD_MUX_DIGIO_18_PINMUX_SEL                              0x90000174, 8, 3
+#define PAD_MUX_DIGIO_19_PINMUX_SEL                              0x90000174, 12, 3
+#define PAD_MUX_DIGIO_20_PINMUX_SEL                              0x90000174, 16, 3
+#define PAD_MUX_DIGIO_21_PINMUX_SEL                              0x90000174, 20, 3
+#define PAD_MUX_DIGIO_22_PINMUX_SEL                              0x90000174, 24, 3
+#define PAD_MUX_DIGIO_23_PINMUX_SEL                              0x90000174, 28, 3
+#define PAD_MUX_DIGIO_24_PINMUX_SEL                              0x90000178, 0, 3
+#define PAD_MUX_DIGIO_25_PINMUX_SEL                              0x90000178, 4, 3
+#define PAD_MUX_DIGIO_26_PINMUX_SEL                              0x90000178, 8, 3
+#define PAD_MUX_DIGIO_27_PINMUX_SEL                              0x90000178, 12, 3
+#define PAD_MUX_DIGIO_28_PINMUX_SEL                              0x90000178, 16, 3
+#define PAD_MUX_DIGIO_29_PINMUX_SEL                              0x90000178, 20, 3
+#define PAD_MUX_DIGIO_30_PINMUX_SEL                              0x90000178, 24, 3
+#define PAD_MUX_DIGIO_31_PINMUX_SEL                              0x90000178, 28, 3
+#define PAD_MUX_DIGIO_32_PINMUX_SEL                              0x9000017C, 0, 3
+#define PAD_MUX_DIGIO_33_PINMUX_SEL                              0x9000017C, 4, 3
+#define PAD_MUX_PAD_DRV_DIGIO_00                                 0x90000194, 0, 3
+#define PAD_MUX_PAD_DRV_DIGIO_05                                 0x90000194, 20, 3
+#define PAD_MUX_PAD_DRV_DIGIO_06                                 0x90000194, 24, 3
+#define PAD_MUX_PAD_DRV_DIGIO_11                                 0x90000198, 12, 3
+#define PAD_MUX_PAD_DRV_DIGIO_12                                 0x90000198, 16, 3
+#define PAD_MUX_PAD_DRV_DIGIO_13                                 0x90000198, 20, 3
+#define PAD_MUX_PAD_DRV_DIGIO_14                                 0x90000198, 24, 3
+#define PAD_MUX_PAD_DRV_DIGIO_16                                 0x9000019C, 0, 3
+#define PAD_MUX_PAD_DRV_DIGIO_17                                 0x9000019C, 4, 3
+#define PAD_MUX_PAD_DRV_DIGIO_18                                 0x9000019C, 8, 3
+#define PAD_MUX_PAD_DRV_DIGIO_22                                 0x9000019C, 24, 3
+#define PAD_MUX_PAD_DRV_DIGIO_23                                 0x9000019C, 28, 3
+#define PAD_MUX_PAD_DRV_DIGIO_24                                 0x900001A0, 0, 3
+#define PAD_MUX_PAD_DRV_DIGIO_25                                 0x900001A0, 4, 3
+#define PAD_MUX_PAD_DRV_DIGIO_29                                 0x900001A0, 20, 3
+#define PAD_MUX_PAD_DRV_DIGIO_30                                 0x900001A0, 24, 3
+#define PAD_MUX_PAD_DRV_DIGIO_31                                 0x900001A0, 28, 3
+#define PRCM_AFE_REG_CLOCK_ENABLE                                0x80030014, 9, 1
 #define PRCM_CHIP_VERSION                                        0x80030000, 12, 4
 #define PRCM_AFE_CHIP_MMSK_VER                                   0x80030004, 8, 8
-
-#define   XPT_PACKET_GAP_MIN_BASEADDR                            0x90700044
-#define   XPT_NCO_COUNT_BASEADDR                                 0x90700238
-
-#define   XPT_NCO_COUNT_BASEADDR1                                0x9070023C
+#define PRCM_PRCM_AFE_REG_SOFT_RST_N                             0x8003003C, 12, 1
+#define PRCM_PRCM_CPU_SOFT_RST_N                                 0x8003003C, 0, 1
+#define XPT_CLOCK_POLARITY0                                      0x90700010, 16, 1
+#define XPT_CLOCK_POLARITY1                                      0x90700010, 17, 1
+#define XPT_CLOCK_POLARITY2                                      0x90700010, 18, 1
+#define XPT_CLOCK_POLARITY3                                      0x90700010, 19, 1
+#define XPT_CLOCK_POLARITY4                                      0x90700010, 20, 1
+#define XPT_CLOCK_POLARITY5                                      0x90700010, 21, 1
+#define XPT_CLOCK_POLARITY6                                      0x90700010, 22, 1
+#define XPT_CLOCK_POLARITY7                                      0x90700010, 23, 1
+#define XPT_ENABLE_OUTPUT0                                       0x9070000C, 0, 1
+#define XPT_ENABLE_OUTPUT1                                       0x9070000C, 1, 1
+#define XPT_ENABLE_OUTPUT2                                       0x9070000C, 2, 1
+#define XPT_ENABLE_OUTPUT3                                       0x9070000C, 3, 1
+#define XPT_ENABLE_OUTPUT4                                       0x9070000C, 4, 1
+#define XPT_ENABLE_OUTPUT5                                       0x9070000C, 5, 1
+#define XPT_ENABLE_OUTPUT6                                       0x9070000C, 6, 1
+#define XPT_ENABLE_OUTPUT7                                       0x9070000C, 7, 1
+#define XPT_ENABLE_PARALLEL_OUTPUT                               0x90700010, 27, 1
+#define XPT_ERROR_REPLACE_SYNC0                                  0x9070000C, 24, 1
+#define XPT_ERROR_REPLACE_SYNC1                                  0x9070000C, 25, 1
+#define XPT_ERROR_REPLACE_SYNC2                                  0x9070000C, 26, 1
+#define XPT_ERROR_REPLACE_SYNC3                                  0x9070000C, 27, 1
+#define XPT_ERROR_REPLACE_SYNC4                                  0x9070000C, 28, 1
+#define XPT_ERROR_REPLACE_SYNC5                                  0x9070000C, 29, 1
+#define XPT_ERROR_REPLACE_SYNC6                                  0x9070000C, 30, 1
+#define XPT_ERROR_REPLACE_SYNC7                                  0x9070000C, 31, 1
+#define XPT_ERROR_REPLACE_VALID0                                 0x90700014, 8, 1
+#define XPT_ERROR_REPLACE_VALID1                                 0x90700014, 9, 1
+#define XPT_ERROR_REPLACE_VALID2                                 0x90700014, 10, 1
+#define XPT_ERROR_REPLACE_VALID3                                 0x90700014, 11, 1
+#define XPT_ERROR_REPLACE_VALID4                                 0x90700014, 12, 1
+#define XPT_ERROR_REPLACE_VALID5                                 0x90700014, 13, 1
+#define XPT_ERROR_REPLACE_VALID6                                 0x90700014, 14, 1
+#define XPT_ERROR_REPLACE_VALID7                                 0x90700014, 15, 1
+#define XPT_LSB_FIRST0                                           0x9070000C, 16, 1
+#define XPT_LSB_FIRST1                                           0x9070000C, 17, 1
+#define XPT_LSB_FIRST2                                           0x9070000C, 18, 1
+#define XPT_LSB_FIRST3                                           0x9070000C, 19, 1
+#define XPT_LSB_FIRST4                                           0x9070000C, 20, 1
+#define XPT_LSB_FIRST5                                           0x9070000C, 21, 1
+#define XPT_LSB_FIRST6                                           0x9070000C, 22, 1
+#define XPT_LSB_FIRST7                                           0x9070000C, 23, 1
+#define XPT_NCO_COUNT_MIN                                        0x90700044, 16, 8
+#define XPT_STREAM_MUXMODE0                                      0x90700008, 0, 2
+#define XPT_STREAM_MUXMODE1                                      0x90700008, 2, 2
+#define XPT_SYNC_FULL_BYTE0                                      0x90700010, 0, 1
+#define XPT_SYNC_FULL_BYTE1                                      0x90700010, 1, 1
+#define XPT_SYNC_FULL_BYTE2                                      0x90700010, 2, 1
+#define XPT_SYNC_FULL_BYTE3                                      0x90700010, 3, 1
+#define XPT_SYNC_FULL_BYTE4                                      0x90700010, 4, 1
+#define XPT_SYNC_FULL_BYTE5                                      0x90700010, 5, 1
+#define XPT_SYNC_FULL_BYTE6                                      0x90700010, 6, 1
+#define XPT_SYNC_FULL_BYTE7                                      0x90700010, 7, 1
+#define XPT_SYNC_POLARITY0                                       0x90700010, 8, 1
+#define XPT_SYNC_POLARITY1                                       0x90700010, 9, 1
+#define XPT_SYNC_POLARITY2                                       0x90700010, 10, 1
+#define XPT_SYNC_POLARITY3                                       0x90700010, 11, 1
+#define XPT_SYNC_POLARITY4                                       0x90700010, 12, 1
+#define XPT_SYNC_POLARITY5                                       0x90700010, 13, 1
+#define XPT_SYNC_POLARITY6                                       0x90700010, 14, 1
+#define XPT_SYNC_POLARITY7                                       0x90700010, 15, 1
+#define XPT_TS_CLK_OUT_EN0                                       0x907001D4, 0, 1
+#define XPT_TS_CLK_OUT_EN1                                       0x907001D4, 1, 1
+#define XPT_TS_CLK_OUT_EN2                                       0x907001D4, 2, 1
+#define XPT_TS_CLK_OUT_EN3                                       0x907001D4, 3, 1
+#define XPT_TS_CLK_OUT_EN4                                       0x907001D4, 4, 1
+#define XPT_TS_CLK_OUT_EN5                                       0x907001D4, 5, 1
+#define XPT_TS_CLK_OUT_EN6                                       0x907001D4, 6, 1
+#define XPT_TS_CLK_OUT_EN7                                       0x907001D4, 7, 1
+#define XPT_TS_CLK_OUT_EN_PARALLEL                               0x907001D4, 8, 1
+#define XPT_TS_CLK_PHASE0                                        0x90700018, 0, 3
+#define XPT_TS_CLK_PHASE1                                        0x90700018, 4, 3
+#define XPT_TS_CLK_PHASE2                                        0x90700018, 8, 3
+#define XPT_TS_CLK_PHASE3                                        0x90700018, 12, 3
+#define XPT_TS_CLK_PHASE4                                        0x90700018, 16, 3
+#define XPT_TS_CLK_PHASE5                                        0x90700018, 20, 3
+#define XPT_TS_CLK_PHASE6                                        0x90700018, 24, 3
+#define XPT_TS_CLK_PHASE7                                        0x90700018, 28, 3
+#define XPT_VALID_POLARITY0                                      0x90700014, 0, 1
+#define XPT_VALID_POLARITY1                                      0x90700014, 1, 1
+#define XPT_VALID_POLARITY2                                      0x90700014, 2, 1
+#define XPT_VALID_POLARITY3                                      0x90700014, 3, 1
+#define XPT_VALID_POLARITY4                                      0x90700014, 4, 1
+#define XPT_VALID_POLARITY5                                      0x90700014, 5, 1
+#define XPT_VALID_POLARITY6                                      0x90700014, 6, 1
+#define XPT_VALID_POLARITY7                                      0x90700014, 7, 1
+
+#define XPT_PACKET_GAP_MIN_BASEADDR                              0x90700044
+#define XPT_NCO_COUNT_MIN0                                       XPT_PACKET_GAP_MIN_BASEADDR, 16, 8
+#define XPT_NCO_COUNT_BASEADDR                                   0x90700238
+#define XPT_NCO_COUNT_MIN1                                       XPT_NCO_COUNT_BASEADDR, 0, 8
+#define XPT_NCO_COUNT_MIN2                                       XPT_NCO_COUNT_BASEADDR, 8, 8
+#define XPT_NCO_COUNT_MIN3                                       XPT_NCO_COUNT_BASEADDR, 16, 8
+#define XPT_NCO_COUNT_MIN4                                       XPT_NCO_COUNT_BASEADDR, 24, 8
+
+#define XPT_NCO_COUNT_BASEADDR1                                  0x9070023C
+#define XPT_NCO_COUNT_MIN5                                       XPT_NCO_COUNT_BASEADDR1, 0, 8
+#define XPT_NCO_COUNT_MIN6                                       XPT_NCO_COUNT_BASEADDR1, 8, 8
+#define XPT_NCO_COUNT_MIN7                                       XPT_NCO_COUNT_BASEADDR1, 16, 8
 
 /* V2 DigRF status register */
 #define   PRCM_PRCM_CHIP_ID                                      0x80030000, 0, 12

-- 
2.56.1

