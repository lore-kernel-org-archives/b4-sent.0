From: Igor Velkov <iav@iav.lv>
Date: Wed, 23 Dec 2026 23:48:05 +0000
Subject: [PATCH 1/8] scsi: fix the READ(16) command
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-scsi-above-2tib-v1-1-9d4eb81deb03@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3206; i=iav@iav.lv;
 h=from:subject:message-id; bh=Hu2aONL2jn62cPywxGYVou2ACfAIncV/2YZXsRG8Zv8=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sftW7zsSvr4t9+ymNwmG1cV/ZukW8MqInOAp/rZjw
 fWV3fN+dJSyMIhxMciKKbJMOKRxK2PJ1b/+HuYPYOawMoEMYeDiFICJdC9k+Cv2+HR702+v3+c6
 qp31WSUuqdbdYO76fcjVPspbaO92hiRGhg+NE+5Hti4vNVCdnVx8KOSCRdWqJ4yL3rB5lU+rUtR
 XYQIA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

SCSI_READ16 is 0x48, but the READ(16) operation code is 0x88. The
transfer length is stored in bytes 11 to 14 of the CDB instead of 10 to
13.

AHCI disks are not affected, because the SCSI emulation in ahci.c decodes
the same layout. On a UFS disk, with CONFIG_SYS_64BIT_LBA, reads that
start above block 0xfffffff fail.

Tested in QEMU with a 2 TiB UFS disk and a 3 TiB AHCI disk.

Fixes: 2b42c9317db7 ("ahci: support LBA48 data reads for 2+TB drives")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/ata/ahci.c  |  2 +-
 drivers/scsi/scsi.c | 12 ++++++------
 include/scsi.h      |  2 +-
 3 files changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/ata/ahci.c b/drivers/ata/ahci.c
index 4de13fd7a47..fd32b04db6c 100644
--- a/drivers/ata/ahci.c
+++ b/drivers/ata/ahci.c
@@ -683,7 +683,7 @@ static int ata_scsiop_read_write(struct ahci_uc_priv *uc_priv,
 	 * WARNING: one or two older ATA drives treat 0 as 0...
 	 */
 	if (pccb->cmd[0] == SCSI_READ16)
-		blocks = (((u16)pccb->cmd[13]) << 8) | ((u16) pccb->cmd[14]);
+		blocks = (((u16)pccb->cmd[12]) << 8) | ((u16) pccb->cmd[13]);
 	else
 		blocks = (((u16)pccb->cmd[7]) << 8) | ((u16) pccb->cmd[8]);
 
diff --git a/drivers/scsi/scsi.c b/drivers/scsi/scsi.c
index 736dccfcbff..9b22eb6968e 100644
--- a/drivers/scsi/scsi.c
+++ b/drivers/scsi/scsi.c
@@ -51,11 +51,11 @@ void scsi_setup_read16(struct scsi_cmd *pccb, lbaint_t start,
 	pccb->cmd[7] = (unsigned char)(start >> 16) & 0xff;
 	pccb->cmd[8] = (unsigned char)(start >> 8) & 0xff;
 	pccb->cmd[9] = (unsigned char)start & 0xff;
-	pccb->cmd[10] = 0;
-	pccb->cmd[11] = (unsigned char)(blocks >> 24) & 0xff;
-	pccb->cmd[12] = (unsigned char)(blocks >> 16) & 0xff;
-	pccb->cmd[13] = (unsigned char)(blocks >> 8) & 0xff;
-	pccb->cmd[14] = (unsigned char)blocks & 0xff;
+	pccb->cmd[10] = (unsigned char)(blocks >> 24) & 0xff;
+	pccb->cmd[11] = (unsigned char)(blocks >> 16) & 0xff;
+	pccb->cmd[12] = (unsigned char)(blocks >> 8) & 0xff;
+	pccb->cmd[13] = (unsigned char)blocks & 0xff;
+	pccb->cmd[14] = 0;
 	pccb->cmd[15] = 0;
 	pccb->cmdlen = 16;
 	pccb->msgout[0] = SCSI_IDENTIFY; /* NOT USED */
@@ -63,7 +63,7 @@ void scsi_setup_read16(struct scsi_cmd *pccb, lbaint_t start,
 	      pccb->cmd[0], pccb->cmd[1],
 	      pccb->cmd[2], pccb->cmd[3], pccb->cmd[4], pccb->cmd[5],
 	      pccb->cmd[6], pccb->cmd[7], pccb->cmd[8], pccb->cmd[9],
-	      pccb->cmd[11], pccb->cmd[12], pccb->cmd[13], pccb->cmd[14]);
+	      pccb->cmd[10], pccb->cmd[11], pccb->cmd[12], pccb->cmd[13]);
 }
 #endif
 
diff --git a/include/scsi.h b/include/scsi.h
index 17db9707f4a..b88720ce3c9 100644
--- a/include/scsi.h
+++ b/include/scsi.h
@@ -156,7 +156,7 @@ struct scsi_cmd {
 #define SCSI_MED_REMOVL	0x1E		/* Prevent/Allow medium Removal (O) */
 #define SCSI_READ6		0x08		/* Read 6-byte (MANDATORY) */
 #define SCSI_READ10		0x28		/* Read 10-byte (MANDATORY) */
-#define SCSI_READ16	0x48
+#define SCSI_READ16		0x88		/* Read 16-byte (O) */
 #define SCSI_RD_CAPAC	0x25		/* Read Capacity (MANDATORY) */
 #define SCSI_RD_CAPAC10	SCSI_RD_CAPAC	/* Read Capacity (10) */
 #define SCSI_RD_CAPAC16	0x9e		/* Read Capacity (16) */

-- 
2.53.0

