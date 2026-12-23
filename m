From: Igor Velkov <iav@iav.lv>
Date: Wed, 23 Dec 2026 23:48:07 +0000
Subject: [PATCH 3/8] ata: ahci: support WRITE(16)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-scsi-above-2tib-v1-3-9d4eb81deb03@iav.lv>
References: <20261223-scsi-above-2tib-v1-0-9d4eb81deb03@iav.lv>
In-Reply-To: <20261223-scsi-above-2tib-v1-0-9d4eb81deb03@iav.lv>
To: Tom Rini <trini@konsulko.com>, 
 Mark Langsdorf <mark.langsdorf@gmail.com>, Andre Przywara <osp@andrep.de>, 
 u-boot@lists.u-boot-project.org, Gabe Black <gabeblack@chromium.org>, 
 Hung-Te Lin <hungte@chromium.org>, 
 Varadarajan Narayanan <quic_varada@quicinc.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Piotr Wilczek <p.wilczek@samsung.com>
Cc: Aswin Murugan <aswin.murugan@oss.qualcomm.com>, 
 Aristo Chen <aristo.chen@canonical.com>, 
 Jorge Ramirez-Ortiz <jorge.ramirez@oss.qualcomm.com>, 
 Alexey Charkov <alchark@flipper.net>, 
 =?utf-8?q?=C5=81ukasz_Majewski?= <l.majewski@samsung.com>, 
 Peng Fan <peng.fan@nxp.com>, Casey Connolly <casey.connolly@linaro.org>, 
 Denis Mukhin <dmukhin@ford.com>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Ricardo Pardini <ricardo@pardini.net>, Shi Liang <dolphine1209@gmail.com>, 
 Urvashi Sharma <urvashi.sharma@oss.qualcomm.com>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3902; i=iav@iav.lv;
 h=from:subject:message-id; bh=vO5Y+dYosDvFB7v5u8zJMocJmCSp+ciohQIcAcV+4No=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sfun7JgybYPg3gW/ngnZ1lx8fTbzV0rsbYO/G07Vn
 Jrh7cau3lHKwiDGxSArpsgy4ZDGrYwlV//6e5g/gJnDygQyhIGLUwAmYpvD8M/iX/ahSdtnJbsL
 lraq9IR7qYZ/+Gu/ZOJlkwW6Ujuy+DIZGaZxi/JEHCuc8myFx6/pjqvm7Lgl+23DIener+pGc0y
 3arMAAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SCSI emulation has no 16-byte write command, so a sector above 2 TiB
cannot be written. Add WRITE(16).

Always pass all 48 bits of the LBA to the disk, not only for READ(16) with
CONFIG_SYS_64BIT_LBA.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/ata/ahci.c | 28 +++++++++++++---------------
 include/scsi.h     |  1 +
 2 files changed, 14 insertions(+), 15 deletions(-)

diff --git a/drivers/ata/ahci.c b/drivers/ata/ahci.c
index 6bc3d883c30..b01b9a42acd 100644
--- a/drivers/ata/ahci.c
+++ b/drivers/ata/ahci.c
@@ -650,19 +650,21 @@ static int ata_scsiop_inquiry(struct ahci_uc_priv *uc_priv,
 }
 
 /*
- * SCSI READ10/WRITE10 command operation.
+ * SCSI READ/WRITE (10) and (16) command operation.
  */
 static int ata_scsiop_read_write(struct ahci_uc_priv *uc_priv,
 				 struct scsi_cmd *pccb, u8 is_write)
 {
-	lbaint_t lba = 0;
+	bool is_16 = pccb->cmd[0] == SCSI_READ16 ||
+		     pccb->cmd[0] == SCSI_WRITE16;
+	u64 lba = 0;
 	u16 blocks = 0;
 	u8 fis[20];
 	u8 *user_buffer = pccb->pdata;
 	u32 user_buffer_size = pccb->datalen;
 
 	/* Retrieve the base LBA number from the ccb structure. */
-	if (pccb->cmd[0] == SCSI_READ16) {
+	if (is_16) {
 		memcpy(&lba, pccb->cmd + 2, 8);
 		lba = be64_to_cpu(lba);
 	} else {
@@ -682,12 +684,12 @@ static int ata_scsiop_read_write(struct ahci_uc_priv *uc_priv,
 	 *
 	 * WARNING: one or two older ATA drives treat 0 as 0...
 	 */
-	if (pccb->cmd[0] == SCSI_READ16)
+	if (is_16)
 		blocks = (((u16)pccb->cmd[12]) << 8) | ((u16) pccb->cmd[13]);
 	else
 		blocks = (((u16)pccb->cmd[7]) << 8) | ((u16) pccb->cmd[8]);
 
-	debug("scsi_ahci: %s %u blocks starting from lba 0x" LBAFU "\n",
+	debug("scsi_ahci: %s %u blocks starting from lba 0x%llx\n",
 	      is_write ?  "write" : "read", blocks, lba);
 
 	/* Preset the FIS */
@@ -710,21 +712,16 @@ static int ata_scsiop_read_write(struct ahci_uc_priv *uc_priv,
 		}
 
 		/*
-		 * LBA48 SATA command but only use 32bit address range within
-		 * that (unless we've enabled 64bit LBA support). The next
-		 * smaller command range (28bit) is too small.
+		 * LBA48 SATA command. The next smaller command range (28bit)
+		 * is too small.
 		 */
 		fis[4] = (lba >> 0) & 0xff;
 		fis[5] = (lba >> 8) & 0xff;
 		fis[6] = (lba >> 16) & 0xff;
 		fis[7] = 1 << 6; /* device reg: set LBA mode */
 		fis[8] = ((lba >> 24) & 0xff);
-#ifdef CONFIG_SYS_64BIT_LBA
-		if (pccb->cmd[0] == SCSI_READ16) {
-			fis[9] = ((lba >> 32) & 0xff);
-			fis[10] = ((lba >> 40) & 0xff);
-		}
-#endif
+		fis[9] = ((lba >> 32) & 0xff);
+		fis[10] = ((lba >> 40) & 0xff);
 
 		fis[3] = 0xe0; /* features */
 
@@ -736,7 +733,7 @@ static int ata_scsiop_read_write(struct ahci_uc_priv *uc_priv,
 		if (ahci_device_data_io(uc_priv, pccb->target, (u8 *)&fis,
 					sizeof(fis), user_buffer, transfer_size,
 					is_write)) {
-			debug("scsi_ahci: SCSI %s10 command failure.\n",
+			debug("scsi_ahci: SCSI %s command failure.\n",
 			      is_write ? "WRITE" : "READ");
 			return -EIO;
 		}
@@ -826,6 +823,7 @@ static int ahci_scsi_exec(struct udevice *dev, struct scsi_cmd *pccb)
 	case SCSI_READ10:
 		ret = ata_scsiop_read_write(uc_priv, pccb, 0);
 		break;
+	case SCSI_WRITE16:
 	case SCSI_WRITE10:
 		ret = ata_scsiop_read_write(uc_priv, pccb, 1);
 		break;
diff --git a/include/scsi.h b/include/scsi.h
index b88720ce3c9..42903ca519b 100644
--- a/include/scsi.h
+++ b/include/scsi.h
@@ -177,6 +177,7 @@ struct scsi_cmd {
 #define SCSI_VERIFY		0x2F		/* Verify (O) */
 #define SCSI_WRITE6		0x0A		/* Write 6-Byte (MANDATORY) */
 #define SCSI_WRITE10	0x2A		/* Write 10-Byte (MANDATORY) */
+#define SCSI_WRITE16	0x8A		/* Write 16-Byte (O) */
 #define SCSI_WRT_VERIFY	0x2E		/* Write and Verify (O) */
 #define SCSI_WRITE_LONG	0x3F		/* Write Long (O) */
 #define SCSI_WRITE_SAME	0x41		/* Write Same (O) */

-- 
2.53.0

