From: Igor Velkov <iav@iav.lv>
Date: Wed, 23 Dec 2026 23:48:10 +0000
Subject: [PATCH 6/8] disk: efi: fix the protective MBR above 2^32 blocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-scsi-above-2tib-v1-6-9d4eb81deb03@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1054; i=iav@iav.lv;
 h=from:subject:message-id; bh=SzBfuFCIZaG9Nzz+/8PZBywFeceqiL/MDC1Z/xHR7So=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sQebD55+f01lVVDHtHKV1Lxtqw06xDduylP4Xe42z
 X4Sw2nDjlIWBjEuBlkxRZYJhzRuZSy5+tffw/wBzBxWJpAhDFycAjAR7z8M/1RYBC3mR+2Iq8g6
 Hfula3btDPMnUudkXxt4JykcCrE3LGH4n3w7U/a2/v71l5yOMslYTmPidCwO/8ScvF/nQ8MLo/O
 efAA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The size in the protective MBR is truncated to 32 bits. It has to be
0xffffffff if the disk is larger than that. sfdisk reports a PMBR size
mismatch on a 6 TB disk after "gpt write".

Fixes: 40684ddb83a5 ("gpt: Support for GPT (GUID Partition Table) restoration")
Signed-off-by: Igor Velkov <iav@iav.lv>
---
 disk/part_efi.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/disk/part_efi.c b/disk/part_efi.c
index d8751297fbe..7492e5faa5e 100644
--- a/disk/part_efi.c
+++ b/disk/part_efi.c
@@ -380,7 +380,8 @@ static int set_protective_mbr(struct blk_desc *desc)
 	p_mbr->signature = cpu_to_le16(MSDOS_MBR_SIGNATURE);
 	p_mbr->partition_record[0].sys_ind = EFI_PMBR_OSTYPE_EFI_GPT;
 	p_mbr->partition_record[0].start_sect = cpu_to_le32(1);
-	p_mbr->partition_record[0].nr_sects = cpu_to_le32((u32)desc->lba - 1);
+	p_mbr->partition_record[0].nr_sects =
+		cpu_to_le32(min_t(u64, desc->lba - 1, U32_MAX));
 
 	/* Write MBR sector to the MMC device */
 	if (blk_dwrite(desc, 0, 1, p_mbr) != 1) {

-- 
2.53.0

