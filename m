From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 01 Dec 2026 21:26:35 -0600
Subject: [PATCH] scsi: qla2xxx: Fix heap overflow in
 qla2x00_get_tgt_stats()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-kbug-l941-v1-1-f18d98e4ca0b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOqPD2sC/yXM3wpAMBSA8VfRubbaWfLvVeRim4OD0IaUvLvh8
 ldf3wWeHJOHMrrA0cGelzkA4whsr+eOBDfBoKRKUUkUo9k7MRUJikRnaWFkIzG3EPrVUcvn96r
 q3343A9ntHcB9P/Z8Yq1tAAAA
X-Change-ID: 20261201-kbug-l941-4a769b0d018c
To: Nilesh Javali <njavali@marvell.com>, 
 GR-QLogic-Storage-Upstream@marvell.com, 
 "Martin K. Petersen" <mkp@kernel.org>
Cc: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 Saurav Kashyap <skashyap@marvell.com>, 
 Himanshu Madhani <himanshu.madhani@oracle.com>, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796181994; l=1862;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=WRmWixsqw/rt5yQfzoRFN9QHXc6cag8pj60vfnZ49nU=;
 b=PEBxtOjFsRZQPZkEK3nPjg60zqDnjoEOtXkmbX6XL+/29Xdkxkl62k8JNiiREuLIWSJ0TZUAo
 GCDl1q8Jf36CjkjZVymo1OD5ALOXIpNRVcROeIC/ZRlU5cNp0FzcaDF
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

qla2x00_get_tgt_stats() requires a 16-byte request payload
(sizeof(struct ql_vnd_stat_entry)) but copies it into an 8-byte
struct ql_vnd_tgt_stats_param. Every accepted QL_VND_GET_TGT_STATS
request therefore writes 8 bytes of caller data past the end of the
allocation, which can corrupt adjacent slab memory.

The handler only uses tgt_id and stat_type, so copy just
sizeof(*req_data) bytes. Keep the length check so that the 16-byte
requests user space sends today are still accepted.

Found by a static analysis tool.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: dbf1f53cfd23 ("scsi: qla2xxx: Implementation to get and manage host, target stats and initiator port")
Cc: stable@vger.kernel.org
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/scsi/qla2xxx/qla_bsg.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/scsi/qla2xxx/qla_bsg.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/scsi/qla2xxx/qla_bsg.c b/drivers/scsi/qla2xxx/qla_bsg.c
index ab559048dbb8..65dbe71ff309 100644
--- a/drivers/scsi/qla2xxx/qla_bsg.c
+++ b/drivers/scsi/qla2xxx/qla_bsg.c
@@ -3258,7 +3258,7 @@ qla2x00_get_tgt_stats(struct bsg_job *bsg_job)
 	/* Copy the request buffer in req_data */
 	sg_copy_to_buffer(bsg_job->request_payload.sg_list,
 			  bsg_job->request_payload.sg_cnt,
-			  req_data, req_data_len);
+			  req_data, sizeof(*req_data));
 
 	response_len = sizeof(struct ql_vnd_tgt_stats_resp) +
 		sizeof(struct ql_vnd_stat_entry);

---
base-commit: 4be084ac36f95f95e21a1e39207e87326967a73d
change-id: 20261201-kbug-l941-4a769b0d018c

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

