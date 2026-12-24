From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 24 Dec 2026 13:32:11 +0000
Subject: [PATCH rdma-next 2/2] RDMA/siw: Flush outstanding work when
 closing the connection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-siw-flush-reads-v1-2-b850c41c4194@jamessawyer.co.uk>
References: <20261224-siw-flush-reads-v1-0-b850c41c4194@jamessawyer.co.uk>
In-Reply-To: <20261224-siw-flush-reads-v1-0-b850c41c4194@jamessawyer.co.uk>
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798119132; l=1702;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=lvRw0m2U5wGyde/yK3KFQb21Yp7NvpRf2R52U5ntR6U=;
 b=1FO7XeBlA6HX3yHEKfGv6EsA5wZ8JUvWurNn1EAuQ/k5lm3oUNpm52iigt9hpzjXeh8KsyLE5
 9vZQQ92eGQ8DRIYj3BqnGsqfY+8TbBg4MATH9Dvgj5+bLmXUi+ptjgZ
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

With a peer that fails one READ while a second one is outstanding, 8 of
20 connections left a stuck worker with only the previous patch, and
none of 20 with both.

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

