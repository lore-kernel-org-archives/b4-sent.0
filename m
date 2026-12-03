From: Zijie Zhao <zzjas98@gmail.com>
Date: Wed, 02 Dec 2026 21:41:02 -0600
Subject: [PATCH] scsi: lpfc: Zero the RAS firmware log buffer before
 copying it out
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-kbug-l979-v1-1-a100dc314740@gmail.com>
X-B4-Tracking: v=1; b=H4sIAM3kEGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKGbnVSarptjaW6pa25immxgmpiYmpxopgRUX1CUmpZZATYrOhbCLy5
 NykpNLgEZoFRbCwC8wK34bQAAAA==
X-Change-ID: 20261202-kbug-l979-745c05aaeca6
To: Justin Tee <justin.tee@broadcom.com>, Paul Ely <paul.ely@broadcom.com>
Cc: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>, 
 Dick Kennedy <dick.kennedy@broadcom.com>, 
 James Smart <jsmart2021@gmail.com>, linux-scsi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796269262; l=1500;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=0fYJ2ouElYmZj+Q8aAcuZE0VSpiFaHFHgSXIhOfzdBk=;
 b=Ry4RgtKTUhYezYdKU85N/Jzvz6wlWmtDwoJpl/iGPmyBh5X8Q73Ax20LIbZYZZ/tU+k2hepAQ
 iAy77vm4SWHAXHxPE5zEaNfLPo+4m+b9M0AWaEZ7ys5KlcTejLkWj7h
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lpfc_bsg_get_ras_fwlog() allocates fwlog_buff with vmalloc() and fills
it from the firmware log entry selected by read_offset. If no entry is
found, the reply is copied from the uninitialized buffer, leaking
kernel memory to user space.

Allocate the buffer with vzalloc() instead.

Found by a static analysis tool.

Fixes: d2cc9bcd7fa3 ("scsi: lpfc: add support to retrieve firmware logs")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/scsi/lpfc/lpfc_bsg.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/scsi/lpfc/lpfc_bsg.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/scsi/lpfc/lpfc_bsg.c b/drivers/scsi/lpfc/lpfc_bsg.c
index 7354ae9ba8e5..511a968c47eb 100644
--- a/drivers/scsi/lpfc/lpfc_bsg.c
+++ b/drivers/scsi/lpfc/lpfc_bsg.c
@@ -5489,7 +5489,7 @@ lpfc_bsg_get_ras_fwlog(struct bsg_job *job)
 	rd_offset = ras_req->read_offset;
 
 	/* Allocate memory to read fw log*/
-	fwlog_buff = vmalloc(ras_req->read_size);
+	fwlog_buff = vzalloc(ras_req->read_size);
 	if (!fwlog_buff) {
 		rc = -ENOMEM;
 		goto ras_job_error;

---
base-commit: 4be084ac36f95f95e21a1e39207e87326967a73d
change-id: 20261202-kbug-l979-745c05aaeca6

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

