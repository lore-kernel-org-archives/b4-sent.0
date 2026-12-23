From: Igor Velkov <iav@iav.lv>
Date: Wed, 23 Dec 2026 23:48:09 +0000
Subject: [PATCH 5/8] scsi: pass a 64-bit block number to UNMAP
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-scsi-above-2tib-v1-5-9d4eb81deb03@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1163; i=iav@iav.lv;
 h=from:subject:message-id; bh=0F+jaPT0Z4FSG0nPtQSLAETKZly6v3AnmtrTgvdDx6M=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sQeMn70Rt1jRtbHooJ9sN7P0jUfRS/Sk3H+ui7TsK
 VfyMz7bUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACby8AAjQ2d5pnVUnekU1ZdH
 qhq4GI00Wi24Jz45H7tNZPFBzt/SkYwM/Sde7zCbceyOjHQ+L+cc/rVMO/bfX36c32j67ZTs85L
 LGQE=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

scsi_setup_erase_ext() leaves the upper half of the block number in the
UNMAP parameter list at zero. "scsi erase" above block 2^32 discards the
blocks 2^32, or a multiple of it, below the requested ones.

Tested in QEMU with a 17 TiB UFS disk.

Fixes: 7dd49a9264a6 ("drivers: scsi: Add 'erase' support")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/scsi/scsi.c | 9 +--------
 1 file changed, 1 insertion(+), 8 deletions(-)

diff --git a/drivers/scsi/scsi.c b/drivers/scsi/scsi.c
index 0bdee0999fa..cd9f2ca8050 100644
--- a/drivers/scsi/scsi.c
+++ b/drivers/scsi/scsi.c
@@ -136,14 +136,7 @@ static void scsi_setup_erase_ext(struct scsi_cmd *pccb, lbaint_t start,
 	param[2] = SCSI_UNMAP_PARAM_RESERVED;
 	param[3] = SCSI_UNMAP_PARAM_DATA_LEN;
 
-	param[8]  = 0x0;
-	param[9]  = 0x0;
-	param[10] = 0x0;
-	param[11] = 0x0;
-	param[12] = (start >> 24) & 0xff;
-	param[13] = (start >> 16) & 0xff;
-	param[14] = (start >> 8) & 0xff;
-	param[15] = (start) & 0xff;
+	put_unaligned_be64(start, &param[8]);
 	param[16] = (blocks >> 24) & 0xff;
 	param[17] = (blocks >> 16) & 0xff;
 	param[18] = (blocks >> 8) & 0xff;

-- 
2.53.0

