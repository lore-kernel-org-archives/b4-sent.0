From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:45:59 +0000
Subject: [PATCH] scsi: ufs: core: Stop reading
 dCurrentWriteBoosterBufferSize once it is unsupported
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-ufs-wb-v1-1-b1067b70486f@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOQQ7CIBBFr9KwdqKAGuJVjAsGpzIuqGGo1jTcX
 dC4fD8vL39VQplJ1GlYVaYnC0+pgd4MKkSfbgR8bazMzhy10Q5wD/Mo8EIwhMFZJOvsQTX/kWn
 k5ds6X34sM94plB7oBnohwOxTiH3quE20FPjXuxRZypTf/VGt9QOzOk1LoQAAAA==
X-Change-ID: 20261218-b4-ufs-wb-2ebc83be3835
To: "Martin K. Petersen" <mkp@kernel.org>, 
 "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>
Cc: Alim Akhtar <alim.akhtar@samsung.com>, 
 Bart Van Assche <bvanassche@acm.org>, Bean Huo <beanhuo@micron.com>, 
 Stanley Jhu <stanleyjhu@google.com>, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839225; l=2777;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=8OgBr0fHvE+DkebHHFvb1/KFlWFn+KYkSKq2IgBbqEM=;
 b=vjvbJuLZMdCoxrL2jIm0tyDkDKqRPlBWh4z8ob3iIquc0mH9pgv+FsrZstlKwaTbDzSWXtSLL
 R7GEVSPdlU2Bmf+EnGz1imSNAGyivMOx9HXz8UfG13HO5otcDwM+10c
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With WriteBooster in "preserve user space" mode, ufshcd_wb_need_flush()
reads dCurrentWriteBoosterBufferSize on every runtime suspend. Some
devices do not implement this attribute. Since "scsi: ufs: core:
Fast-abort unsupported Query IDNs" [1], ufshcd_query_attr() returns
-EOPNOTSUPP for it, and every runtime suspend logs an error.

On a Samsung Galaxy Tab S7+ (wManufacturerID 0x01CE, wSpecVersion
0x0310, LU-dedicated WriteBooster) running next-20261218, this logged
240 errors in the first 28 minutes after boot:

  ufshcd-qcom 1d84000.ufshc: ufshcd_wb_curr_buff_threshold_check: dCurWriteBoosterBufferSize read failed -95

dAvailableWriteBoosterBufferSize and bWriteBoosterBufferLifeTimeEst
read without error at the same index.

Remember that the attribute is unsupported, as
ufshcd_set_timestamp_attr() does for the timestamp attribute. Log this
once and return false without reading again. The failed read already
returned false, so the flush decision does not change. Other errors are
still logged.

[1] https://lore.kernel.org/r/20260911024319.1346706-2-stanleyjhu@google.com

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
---
 drivers/ufs/core/ufshcd.c | 8 ++++++++
 include/ufs/ufs.h         | 1 +
 2 files changed, 9 insertions(+)

diff --git a/drivers/ufs/core/ufshcd.c b/drivers/ufs/core/ufshcd.c
index ff3a2bc49d86..07c200fa69fe 100644
--- a/drivers/ufs/core/ufshcd.c
+++ b/drivers/ufs/core/ufshcd.c
@@ -6567,10 +6567,18 @@ static bool ufshcd_wb_curr_buff_threshold_check(struct ufs_hba *hba,
 	int ret;
 	u8 index;
 
+	if (hba->dev_info.wb_cur_buf_unsupported)
+		return false;
+
 	index = ufshcd_wb_get_query_index(hba);
 	ret = ufshcd_query_attr_retry(hba, UPIU_QUERY_OPCODE_READ_ATTR,
 					      QUERY_ATTR_IDN_CURR_WB_BUFF_SIZE,
 					      index, 0, &cur_buf);
+	if (ret == -EOPNOTSUPP) {
+		dev_info(hba->dev, "dCurWriteBoosterBufferSize is not supported\n");
+		hba->dev_info.wb_cur_buf_unsupported = true;
+		return false;
+	}
 	if (ret) {
 		dev_err(hba->dev, "%s: dCurWriteBoosterBufferSize read failed %d\n",
 			__func__, ret);
diff --git a/include/ufs/ufs.h b/include/ufs/ufs.h
index b0207e694911..823fd6f7620c 100644
--- a/include/ufs/ufs.h
+++ b/include/ufs/ufs.h
@@ -648,6 +648,7 @@ struct ufs_dev_info {
 	u8	wb_dedicated_lu;
 	u8      wb_buffer_type;
 	u16	ext_wb_sup;
+	bool	wb_cur_buf_unsupported;
 
 	bool	b_rpm_dev_flush_capable;
 	u8	b_presrv_uspc_en;

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-ufs-wb-2ebc83be3835

Best regards,
--  
Erik Peterson <emcp@enser.io>

