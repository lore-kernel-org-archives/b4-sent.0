From: Igor Velkov <iav@iav.lv>
Date: Wed, 23 Dec 2026 23:48:06 +0000
Subject: [PATCH 2/8] scsi: fix READ CAPACITY(16)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-scsi-above-2tib-v1-2-9d4eb81deb03@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2853; i=iav@iav.lv;
 h=from:subject:message-id; bh=LGUb4hquwyq7X5XGNkhc5u/RWhKQgtPOycMlGGroBPE=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sft5jkr8M36gqP5We9ERubjnKX1Xs+2LfR0tgyKYe
 Wb/t5ToKGVhEONikBVTZJlwSONWxpKrf/09zB/AzGFlAhnCwMUpABPpOczwhzNAXPBRKscfjiU7
 2c7GXlpnq9YuPlUvZ1nV9ms9/2u3sDEyTJszpWf6/aZJIhuVYn0E38xc2JbwrIBjwmbTqR3xuzw
 WcAMA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The command is sent with a zero allocation length, so a device returns no
data. The block length is then read as 8 bytes, but it is a 4-byte field
at offset 8. "scsi scan" hangs on a 17 TiB UFS disk in QEMU.

AHCI disks are not affected, because the SCSI emulation in ahci.c ignores
the allocation length and returns an 8-byte block length. Fix both sides.

Tested in QEMU with a 17 TiB UFS disk and a 3 TiB AHCI disk.

Fixes: b4c5bbce49a0 ("ahci: Support 64-bit LBA option when reading capacity")
Fixes: 19d1d41e844e ("ahci: Make the AHCI code find the capacity of disks > 128 GB properly")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/ata/ahci.c  |  8 +++++---
 drivers/scsi/scsi.c | 13 +++++--------
 2 files changed, 10 insertions(+), 11 deletions(-)

diff --git a/drivers/ata/ahci.c b/drivers/ata/ahci.c
index fd32b04db6c..6bc3d883c30 100644
--- a/drivers/ata/ahci.c
+++ b/drivers/ata/ahci.c
@@ -786,7 +786,7 @@ static int ata_scsiop_read_capacity16(struct ahci_uc_priv *uc_priv,
 				      struct scsi_cmd *pccb)
 {
 	u64 cap;
-	u64 block_size;
+	u32 block_size;
 
 	if (!uc_priv->ataid[pccb->target]) {
 		printf("scsi_ahci: SCSI READ CAPACITY16 command failure. "
@@ -795,12 +795,14 @@ static int ata_scsiop_read_capacity16(struct ahci_uc_priv *uc_priv,
 		return -EPERM;
 	}
 
+	memset(pccb->pdata, 0, 16);
+
 	cap = ata_id_n_sectors(uc_priv->ataid[pccb->target]);
 	cap = cpu_to_be64(cap);
 	memcpy(pccb->pdata, &cap, sizeof(cap));
 
-	block_size = cpu_to_be64((u64)512);
-	memcpy(&pccb->pdata[8], &block_size, 8);
+	block_size = cpu_to_be32((u32)512);
+	memcpy(&pccb->pdata[8], &block_size, 4);
 
 	return 0;
 }
diff --git a/drivers/scsi/scsi.c b/drivers/scsi/scsi.c
index 9b22eb6968e..fe453ae42a1 100644
--- a/drivers/scsi/scsi.c
+++ b/drivers/scsi/scsi.c
@@ -404,6 +404,7 @@ static int scsi_read_capacity(struct udevice *dev, struct scsi_cmd *pccb,
 	memset(pccb->cmd, '\0', sizeof(pccb->cmd));
 	pccb->cmd[0] = SCSI_RD_CAPAC16;
 	pccb->cmd[1] = 0x10;
+	pccb->cmd[13] = 16;	/* allocation length */
 	pccb->cmdlen = 16;
 	pccb->msgout[0] = SCSI_IDENTIFY; /* NOT USED */
 
@@ -422,14 +423,10 @@ static int scsi_read_capacity(struct udevice *dev, struct scsi_cmd *pccb,
 		    ((uint64_t)pccb->pdata[7]);
 	*capacity += 1;
 
-	*blksz = ((uint64_t)pccb->pdata[8]  << 56) |
-		 ((uint64_t)pccb->pdata[9]  << 48) |
-		 ((uint64_t)pccb->pdata[10] << 40) |
-		 ((uint64_t)pccb->pdata[11] << 32) |
-		 ((uint64_t)pccb->pdata[12] << 24) |
-		 ((uint64_t)pccb->pdata[13] << 16) |
-		 ((uint64_t)pccb->pdata[14] << 8)  |
-		 ((uint64_t)pccb->pdata[15]);
+	*blksz = ((unsigned long)pccb->pdata[8]  << 24) |
+		 ((unsigned long)pccb->pdata[9]  << 16) |
+		 ((unsigned long)pccb->pdata[10] << 8)  |
+		 ((unsigned long)pccb->pdata[11]);
 
 	return 0;
 }

-- 
2.53.0

