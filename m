From: Vangelis Tasoulas <vangelis@tasoulas.net>
Date: Thu, 24 Dec 2026 20:03:14 +0200
Subject: [PATCH v2 1/3] RDMA/rxe: Respect WC statuses when flushing SEND
 WQEs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-rxe-send-queue-errors-v2-1-1f7e227d54ba@tasoulas.net>
References: <20261224-b4-rxe-send-queue-errors-v2-0-1f7e227d54ba@tasoulas.net>
In-Reply-To: <20261224-b4-rxe-send-queue-errors-v2-0-1f7e227d54ba@tasoulas.net>
To: Zhu Yanjun <zyjzyj2000@gmail.com>, Jason Gunthorpe <jgg@ziepe.ca>, 
 Leon Romanovsky <leon@kernel.org>, Bob Pearson <rpearsonhpe@gmail.com>
Cc: linux-rdma@vger.kernel.org, Vangelis Tasoulas <vangelis@meta.com>, 
 Wei Lin Guay <wguay@meta.com>, Dag Moxnes <dagmoxnes@meta.com>, 
 Vangelis Tasoulas <vangelis@tasoulas.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3958; i=vangelis@tasoulas.net;
 s=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF; h=from:subject:message-id;
 bh=cPOdrLCjhTOAwKPfWMsb7eWaPqAMlJBbdle9B1PDqsw=;
 b=owEBbQGS/pANAwAKARVCOlepmNphAcsmYgBrLV52xKQ9y+S0NM+LjhLomdHiBWhbKtVDQDnD5
 fZWt1D9sNqJATMEAAEKAB0WIQR8geq5m2E+AMjp+NsVQjpXqZjaYQUCay1edgAKCRAVQjpXqZja
 YTHSB/97VKWKTQFb7diWImfYWxlaKUBMrFHyoadutsO1NTWDKGzmsK8zOEgzQ5jrIBP/I54tQ9D
 BCMRu1zJNmDub147SFkCb6qM8/YahQU7BN61BTtFqVTC03poZ/Jr/sRxGQhp1ROwhXGFmH+9QEX
 y4oVYO+YFwJTPquyQ6ebCrlWka5/MoTy/QnC/+2UkZzDYMwmaWiPevEiJiOWpkTMVs/yVqL3iWv
 waQKEmT7UviMzQqSeHlt+egho7GO/duTW8d5xVruxkU0hketNRkKStt6F3Jp6hfqmJiBhTm59y5
 4J/Js7qrsDOIH45nwIERtqIoWhTk9+1hvADerylSzKOIohe/
X-Developer-Key: i=vangelis@tasoulas.net; a=openpgp;
 fpr=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF
X-Endpoint-Received: by B4 Relay for vangelis@tasoulas.net/DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF with auth_id=1991
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

flush_send_wqe() completes every SEND WQE it drains with
IB_WC_WR_FLUSH_ERR, including the WQE the error actually occurred
in. By the time the flush runs, rxe_requester() has already
given that WQE its own status but the flush overwrites it.

The IBTA spec requires the work request in which a send-queue error
occurred to be completed with that error, and all other uncompleted
work requests on the Send Queue to flush with IB_WC_WR_FLUSH_ERR
(IBTA spec 11.6.2, Table 83, C10-142). Keep the status of the first
WQE in flush order in the error state, and flush the rest.

Tested in this patch series: a verbs test that posts
a failing SEND WQE (bad LKEY) followed by a second good SEND WQE, now
sees the failing WQE complete with the status (IB_WC_LOC_PROT_ERR) the
request path gave it rather than IB_WC_WR_FLUSH_ERR, and the QP moves
to the error state. The second SEND WQE is flushed with the expected
IB_WC_WR_FLUSH_ERR status.

Fixes: 98e891b5e4d9 ("RDMA/rxe: Remove qp->req.state")
Signed-off-by: Vangelis Tasoulas <vangelis@tasoulas.net>

---
Changes in v2:
- Keep only the first errored WQE's status by adding a
  seen_error latch; all other uncompleted WQEs flush.
- Read wqe->state with smp_load_acquire()
- Read wqe->status once in wqe_status.
- Fix the code comment to reflect the changes.
- Add 'Fixes: 98e891b5e4d9' in the commit message.

v1: https://lore.kernel.org/linux-rdma/20261219190033.1659786-2-vangelis@tasoulas.net/
---
 drivers/infiniband/sw/rxe/rxe_comp.c | 37 +++++++++++++++++++++++++++++++-----
 1 file changed, 32 insertions(+), 5 deletions(-)

diff --git a/drivers/infiniband/sw/rxe/rxe_comp.c b/drivers/infiniband/sw/rxe/rxe_comp.c
index 2021e7301c8a..2477159179e8 100644
--- a/drivers/infiniband/sw/rxe/rxe_comp.c
+++ b/drivers/infiniband/sw/rxe/rxe_comp.c
@@ -623,8 +623,9 @@ static void drain_resp_pkts(struct rxe_qp *qp)
 	}
 }
 
-/* complete send wqe with flush error */
-static int flush_send_wqe(struct rxe_qp *qp, struct rxe_send_wqe *wqe)
+/* complete a send wqe during the QP error flush with the given status */
+static int flush_send_wqe(struct rxe_qp *qp, struct rxe_send_wqe *wqe,
+			  enum ib_wc_status status)
 {
 	struct rxe_cqe cqe = {};
 	struct ib_wc *wc = &cqe.ibwc;
@@ -633,11 +634,11 @@ static int flush_send_wqe(struct rxe_qp *qp, struct rxe_send_wqe *wqe)
 
 	if (qp->is_user) {
 		uwc->wr_id = wqe->wr.wr_id;
-		uwc->status = IB_WC_WR_FLUSH_ERR;
+		uwc->status = status;
 		uwc->qp_num = qp->ibqp.qp_num;
 	} else {
 		wc->wr_id = wqe->wr.wr_id;
-		wc->status = IB_WC_WR_FLUSH_ERR;
+		wc->status = status;
 		wc->qp = &qp->ibqp;
 	}
 
@@ -657,6 +658,8 @@ static void flush_send_queue(struct rxe_qp *qp, bool notify)
 	struct rxe_send_wqe *wqe;
 	struct rxe_queue *q = qp->sq.queue;
 	int err;
+	bool seen_error = false;
+	u32 state;
 
 	/* send queue never got created. nothing to do. */
 	if (!qp->sq.queue)
@@ -664,7 +667,31 @@ static void flush_send_queue(struct rxe_qp *qp, bool notify)
 
 	while ((wqe = queue_head(q, q->type))) {
 		if (notify) {
-			err = flush_send_wqe(qp, wqe);
+			enum ib_wc_status status = IB_WC_WR_FLUSH_ERR;
+
+			/* The requester publishes the status before
+			 * releasing the state in
+			 * rxe_req_writeback_wqe(); acquiring on the
+			 * state makes that status visible here.
+			 */
+			state = smp_load_acquire(&wqe->state);
+
+			/* The first wqe in flush order in the error
+			 * state keeps the status the requester
+			 * assigned it; all other uncompleted wqes
+			 * flush with IB_WC_WR_FLUSH_ERR (IBTA spec
+			 * 11.6.2, Table 83).
+			 */
+			if (!seen_error && state == wqe_state_error) {
+				enum ib_wc_status wqe_status = wqe->status;
+
+				if (wqe_status != IB_WC_SUCCESS) {
+					status = wqe_status;
+					seen_error = true;
+				}
+			}
+
+			err = flush_send_wqe(qp, wqe, status);
 			if (err)
 				notify = 0;
 		}

-- 
2.43.0

