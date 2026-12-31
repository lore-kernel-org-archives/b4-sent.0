From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 31 Dec 2026 23:28:01 +0000
Subject: [PATCH rdma-next] RDMA/siw: Don't report private data that was
 never received
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-siw-mpa-reply-v1-1-cba8f4dc3941@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6W8swtJhAr+iniIzUZXbAy7VSul/
 27U4zDMLDBWYcO+W6D8FJN7aeA3HYZLLGcmSY0RXOh92HoyedFYIynX25tC77JLO+dTjmhNVc4
 y/34HaBojFZ4nHP/KHqcrD9P3h3X9AEHpvVd8AAAA
X-Change-ID: 20261231-siw-mpa-reply-260f0d701dfa
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798759685; l=2563;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=MY2UknnWHmAyh7T5bETTYQOMo6FfuGkSAJkY8E5/jqw=;
 b=ic8zqFMRHznVPbmqju7FHLKy7xQJBFqHSigVycshoBA9xfPWTKiEjI+3yhp/Abw/IJY/UxRBq
 egG0HjipkYgC/itNVKWCg2iyuq1dJIkkTJTsJIVzgIY8UTGJfqEWGjS
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

siw_recv_mpa_rr() rejects an MPA reply with a private data length above
MPA_MAX_PRIVDATA before it allocates cep->mpa.pdata. siw_proc_mpareply()
then reports the failure with an IW_CM_EVENT_CONNECT_REPLY event, and
siw_cm_upcall() takes the length from the rejected header. The event has a
length but no data, and the IWCM copies from the NULL pointer:

  BUG: kernel NULL pointer dereference, address: 0000000000000004
  Workqueue: siw_cm_wq siw_cm_work_handler
  RIP: 0010:memcpy_orig+0x16/0x140
   kmemdup_noprof+0x36/0x50
   cm_event_handler+0x129/0x180
   siw_cm_upcall+0x104/0x160
   siw_cm_work_handler+0x578/0xb30

The server that a client connects to can trigger this with one 20 byte
reply. The worker dies with cm_id_priv->lock held and interrupts disabled.

Pass private data on only if there is a buffer for it.

The bug was found, and the fix and this text were written, with AI
assistance (Claude). The fix was tested in a VM.

Fixes: 6c52fdc244b5 ("rdma/siw: connection management")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Tested in a VM on mainline f69035c81d74, with an NVMe/RDMA host connecting
over siw to a test server. siw_cm.c is the same there and in for-next. A
reply with a private data length of 513 oopses the unpatched kernel. With
the patch the connect fails with -ECONNRESET and the kernel keeps running.
A reply with a length of 4 does not crash either kernel. Not tested with
other consumers or with a real iWARP peer.

Commit d0249cf2185a ("RDMA/siw: Reject an MPA reply too short for the
IRD/ORD block") fixed the other end of the range, lengths 0 to 3. It does
not cover lengths above MPA_MAX_PRIVDATA.

I have a reproducer and can send it privately.
---
 drivers/infiniband/sw/siw/siw_cm.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/infiniband/sw/siw/siw_cm.c b/drivers/infiniband/sw/siw/siw_cm.c
index 0fe1d16f291c..9fbf01d7b89b 100644
--- a/drivers/infiniband/sw/siw/siw_cm.c
+++ b/drivers/infiniband/sw/siw/siw_cm.c
@@ -391,7 +391,7 @@ static int siw_cm_upcall(struct siw_cep *cep, enum iw_cm_event_type reason,
 	    reason == IW_CM_EVENT_CONNECT_REPLY) {
 		u16 pd_len = be16_to_cpu(cep->mpa.hdr.params.pd_len);
 
-		if (pd_len) {
+		if (pd_len && cep->mpa.pdata) {
 			/*
 			 * hand over MPA private data
 			 */

---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261231-siw-mpa-reply-260f0d701dfa

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

