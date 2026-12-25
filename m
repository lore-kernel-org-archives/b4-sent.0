From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 25 Dec 2026 17:34:59 +0000
Subject: [PATCH rdma-next v2 4/4] RDMA/siw: Flush outstanding work when
 closing the connection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-siw-reject-hdr-v2-4-f1aee2357498@jamessawyer.co.uk>
References: <20261225-siw-reject-hdr-v2-0-f1aee2357498@jamessawyer.co.uk>
In-Reply-To: <20261225-siw-reject-hdr-v2-0-f1aee2357498@jamessawyer.co.uk>
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Bommarito <michael.bommarito@gmail.com>, 
 linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798220098; l=1712;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=s04CK62N1N6mjuLm475ApgLJnczupqsuCpu89FerS5o=;
 b=k8bYTbZiDhLFoLsh1fLKBnPv0HnoJQQtNCEfRxLYUdUshBK/aQRlNZRCl5IO7hxLisjutpYdX
 68HfEhdh+cpBo8HW+b21s0iM7pCgB+Fy9ybIuPHKZZidomQOWV2CkBn
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the move from RTS to CLOSING, siw_qp_nextstate_from_rts() should go
to ERROR and flush if the SQ or the ORQ is not empty, as its comment
says. It only checks the current TX WQE. That is idle again once a READ
Request is sent, so READs waiting for a response are not completed until
the consumer moves the QP to ERROR.

nvmet-rdma waits for its READs in nvmet_sq_destroy() before it calls
ib_drain_qp(), so its release worker waits forever if it disconnects
with a READ outstanding.

Check the SQ and the ORQ too.

With a peer that fails one READ while a second one is outstanding, 4 of
18 connections left a stuck worker with only the previous patches, and
none of 19 with this one too.

This issue was found and the fix written with AI assistance (Claude).

Fixes: f29dd55b0236 ("rdma/siw: queue pair methods")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/infiniband/sw/siw/siw_qp.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/drivers/infiniband/sw/siw/siw_qp.c b/drivers/infiniband/sw/siw/siw_qp.c
index 31e7a6b4dd03..65815f8d2942 100644
--- a/drivers/infiniband/sw/siw/siw_qp.c
+++ b/drivers/infiniband/sw/siw/siw_qp.c
@@ -686,7 +686,9 @@ static int siw_qp_nextstate_from_rts(struct siw_qp *qp,
 		 * and wait for the socket state change upcall to
 		 * come back closed.
 		 */
-		if (tx_wqe(qp)->wr_status == SIW_WR_IDLE) {
+		if (tx_wqe(qp)->wr_status == SIW_WR_IDLE &&
+		    (!qp->attrs.sq_size || siw_sq_empty(qp)) &&
+		    (!qp->attrs.orq_size || siw_orq_empty(qp))) {
 			qp->attrs.state = SIW_QP_STATE_CLOSING;
 		} else {
 			qp->attrs.state = SIW_QP_STATE_ERROR;

-- 
2.98.0

