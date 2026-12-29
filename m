From: Jiasheng Jiang <jiashengjiangcool@gmail.com>
Date: Mon, 28 Dec 2026 22:31:56 -0500
Subject: [PATCH] scsi: scsi_transport_fc: Complete bsg job if the rport is
 not ready
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-fc-bsg-rport-prep-v1-1-86732c843e9f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKwpM2sC/yXMwQqDMBCE4VeRPXdBU0htX6X0YOLErgcNuyoF8
 d2b1uM3MP9OBhUYPaqdFJuYzFNBc6kovrtpAEtfTK52vnGu5RQ52MCaZ104KzLfcG3v0QckeCq
 /Mib5/JvP12lbw4i4/EJ0HF9ZgHADdQAAAA==
X-Change-ID: 20261228-fc-bsg-rport-prep-7e389c6befe6
To: "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 "Martin K. Petersen" <mkp@kernel.org>, 
 Johannes Thumshirn <jthumshirn@suse.de>, Jens Axboe <axboe@kernel.dk>, 
 Hannes Reinecke <hare@suse.com>, Omar Sandoval <osandov@fb.com>
Cc: linux-block@vger.kernel.org, linux-scsi@vger.kernel.org, 
 stable@vger.kernel.org, Jiasheng Jiang <jiashengjiangcool@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798515118; l=2845;
 i=jiashengjiangcool@gmail.com; h=from:subject:message-id;
 bh=zMdV6rOQsY8X1QXRCyH10CjWLsf7ATn5+c/lBXYvnNs=;
 b=I/MjdwEWEI5iexLpmUrfk5SiPsv7v7Y+DeUABMaNe5y5MgHE8Xf+WznmZTKEHVBWzWeNLsDgB
 EaMq1tsQqO5D96cZTQUvz0n+VlSHacT1wvmWDvBaMF7eVyynqVHQc28
X-Developer-Key: i=jiashengjiangcool@gmail.com; a=ed25519;
 pk=lrFAlNKofvrA4qAFkZ63F8OfpfzLX64KYGCzxbSx0jk=
X-Endpoint-Received: by B4 Relay for jiashengjiangcool@gmail.com/default with auth_id=2032
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a BSG request is sent to an rport that is not ready, for example one
that is blocked after its link was lost, fc_bsg_dispatch_prep() returns
-EAGAIN or -EIO without calling bsg_job_done(). bsg_queue_rq() then ends
the request with BLK_STS_IOERR without running bsg_complete(), so
bsg_teardown_job() is never called.

This leaks the request and reply scatterlists and the job's reference on
the rport device. bsg_transport_sg_io_fn() also ignores the return value
of blk_execute_rq() and only looks at job->result, which is still zero.
So SG_IO reports success to user space and copies back whatever a
previous request left in the reply buffer.

Complete the job with the error code and return zero, as the other error
paths in this file do. SG_IO now fails with -EAGAIN or -EIO. A blocked
rport still does not cause the request to be requeued.

Found by AI-assisted code review. Compile tested only.

Fixes: cd2f076f1d7a ("bsg: convert to use blk-mq")
Cc: stable@vger.kernel.org
Signed-off-by: Jiasheng Jiang <jiashengjiangcool@gmail.com>
---
This was found by static analysis and has not been run on FC hardware.
It was compile tested with W=1 on x86_64.

The issue is visible from the block layer's bsg-lib contract as well, so
linux-block is copied.

A blocked rport returned BLKPREP_DEFER before the blk-mq conversion. This
patch fixes the leak and the false success only, and does not restore the
requeue behaviour.
---
 drivers/scsi/scsi_transport_fc.c | 22 +++++++++++++++-------
 1 file changed, 15 insertions(+), 7 deletions(-)

diff --git a/drivers/scsi/scsi_transport_fc.c b/drivers/scsi/scsi_transport_fc.c
index a935e0c723c2..76bba4aa9d38 100644
--- a/drivers/scsi/scsi_transport_fc.c
+++ b/drivers/scsi/scsi_transport_fc.c
@@ -4309,19 +4309,27 @@ static blk_status_t fc_bsg_rport_prep(struct fc_rport *rport)
 static int fc_bsg_dispatch_prep(struct bsg_job *job)
 {
 	struct fc_rport *rport = fc_bsg_to_rport(job);
-	blk_status_t ret;
+	struct fc_bsg_reply *bsg_reply = job->reply;
+	int ret;
 
-	ret = fc_bsg_rport_prep(rport);
-	switch (ret) {
+	switch (fc_bsg_rport_prep(rport)) {
 	case BLK_STS_OK:
-		break;
+		return fc_bsg_dispatch(job);
 	case BLK_STS_RESOURCE:
-		return -EAGAIN;
+		ret = -EAGAIN;
+		break;
 	default:
-		return -EIO;
+		ret = -EIO;
+		break;
 	}
 
-	return fc_bsg_dispatch(job);
+	/* return the errno failure code as the only status */
+	bsg_reply->reply_payload_rcv_len = 0;
+	bsg_reply->result = ret;
+	job->reply_len = sizeof(uint32_t);
+	bsg_job_done(job, bsg_reply->result,
+		     bsg_reply->reply_payload_rcv_len);
+	return 0;
 }
 
 /**

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261228-fc-bsg-rport-prep-7e389c6befe6

Best regards,
--  
Jiasheng Jiang <jiashengjiangcool@gmail.com>

