From: Vangelis Tasoulas <vangelis@tasoulas.net>
Date: Thu, 24 Dec 2026 20:03:16 +0200
Subject: [PATCH v2 3/3] RDMA/rxe: Complete over-length SENDs with
 IB_WC_LOC_LEN_ERR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-b4-rxe-send-queue-errors-v2-3-1f7e227d54ba@tasoulas.net>
References: <20261224-b4-rxe-send-queue-errors-v2-0-1f7e227d54ba@tasoulas.net>
In-Reply-To: <20261224-b4-rxe-send-queue-errors-v2-0-1f7e227d54ba@tasoulas.net>
To: Zhu Yanjun <zyjzyj2000@gmail.com>, Jason Gunthorpe <jgg@ziepe.ca>, 
 Leon Romanovsky <leon@kernel.org>, Bob Pearson <rpearsonhpe@gmail.com>
Cc: linux-rdma@vger.kernel.org, Vangelis Tasoulas <vangelis@meta.com>, 
 Wei Lin Guay <wguay@meta.com>, Dag Moxnes <dagmoxnes@meta.com>, 
 Vangelis Tasoulas <vangelis@tasoulas.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3101; i=vangelis@tasoulas.net;
 s=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF; h=from:subject:message-id;
 bh=gvit/cR4ngKRRnrV8kgtuot8UGVoZhZo0PkM/UYRqG8=;
 b=owGbwMvMwMUo6mQVvnLGrUTG02pJDNm6ceU1/ILOf1WeHJR8VM3UIrBZtGXZm8W/XNaLnL7+S
 vCoTsTvTkZjFgZGLgZZMUWWmsZXO2cn2jGcePnjNswgViaQKQxcnAIwka8+7H9F8mUSNLvn2G+N
 sAs0FZfPWaLN2+L1UeSVKru5y1KO+Gv+8/qndC9cwKkU92yfVNzawkWtF5XTVYR2NN1u2b4uJ/b
 v72+pPdETJjk6bzf+ZmSu/POeoP2Vdj4mk/f1J65saNiXOinpR7/j2jTeXx7L5TuydQ1+aESZHu
 HkbvdaUn3lFb+hhrGTyb9FrucbT0h45Wsw7jWRfSS4Z8sXswBFbZO6QplqPen4XYaRZy2qso+0P
 u9ROjxLb2aJa/umgO3r0v+dsUzNSgtwnlT16ntN78yujcsnumcYCx6zX5LMualPaecD4x0/apW6
 Ahq/t13bGJa/Zr3w9DXpGy2b2q7fK3sqL8Dcs3LeuSABAA==
X-Developer-Key: i=vangelis@tasoulas.net; a=openpgp;
 fpr=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF
X-Endpoint-Received: by B4 Relay for vangelis@tasoulas.net/DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF with auth_id=1991
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A SEND whose data segments sum past the port's maximum message size
is a Local Length Error (IBTA spec 11.6.2, C10-93), and the work
request is to be completed with IB_WC_LOC_LEN_ERR. rxe_requester()
has no check for it: the WQE instead fails later, in the DMA copy,
when the length runs past the memory region, and the request path
stamps it IB_WC_LOC_QP_OP_ERR.

Check the WQE's length sum in rxe_requester(), after the fence
check, and complete it with IB_WC_LOC_LEN_ERR, placing the QP in
the error state so all other uncompleted WQEs flush. The check
applies to RC and UC QPs only (C10-93); UD messages past the
maximum are not an error (C10-93.1.1). Sum the SGE lengths in
64 bits rather than trusting the 32-bit dma.length of a
user-mapped WQE, and reject a dma.resid past that sum.

Signed-off-by: Vangelis Tasoulas <vangelis@tasoulas.net>

---
Changes in v2:
- Move the length check after rxe_wqe_is_fenced() (IBTA spec 10.8.3.3).
- Gate the length check on RC/UC (C10-93); UD is exempt (C10-93.1.1).
- Recompute the SGE sum in 64 bits instead of trusting dma.length
  (inline WQEs use dma.length; finish_packet() bounds their payload).
- Reject dma.resid past the SGE sum.

v1: https://lore.kernel.org/linux-rdma/20261219190033.1659786-4-vangelis@tasoulas.net/
---
 drivers/infiniband/sw/rxe/rxe_req.c | 31 +++++++++++++++++++++++++++++++
 1 file changed, 31 insertions(+)

diff --git a/drivers/infiniband/sw/rxe/rxe_req.c b/drivers/infiniband/sw/rxe/rxe_req.c
index add15708dc29..692718d590a2 100644
--- a/drivers/infiniband/sw/rxe/rxe_req.c
+++ b/drivers/infiniband/sw/rxe/rxe_req.c
@@ -717,6 +717,8 @@ int rxe_requester(struct rxe_qp *qp)
 	struct rxe_ah *ah;
 	struct rxe_av *av;
 	unsigned long flags;
+	u64 length_sum;
+	unsigned int i;
 
 	spin_lock_irqsave(&qp->state_lock, flags);
 	if (unlikely(!qp->valid)) {
@@ -787,6 +789,35 @@ int rxe_requester(struct rxe_qp *qp)
 		goto exit;
 	}
 
+	/* C10-93: an RC/UC message whose data segment lengths
+	 * sum past the port maximum is a Local Length Error
+	 * (11.6.2). UD is exempt (C10-93.1.1). Sum the SGE
+	 * lengths in 64 bits instead of trusting the derived,
+	 * 32-bit dma.length. Inline WQEs carry no SGEs, so
+	 * dma.length is the only total recorded; finish_packet()
+	 * bounds their payload by max_inline regardless.
+	 */
+	length_sum = 0;
+	if (wqe->wr.send_flags & IB_SEND_INLINE)
+		length_sum = wqe->dma.length;
+	else
+		for (i = 0; i < wqe->dma.num_sge; i++)
+			length_sum += wqe->dma.sge[i].length;
+
+	if (unlikely(wqe->dma.resid > length_sum)) {
+		rxe_dbg_qp(qp, "invalid dma.resid in send wqe\n");
+		wqe->status = IB_WC_LOC_QP_OP_ERR;
+		goto err;
+	}
+
+	if ((qp_type(qp) == IB_QPT_RC || qp_type(qp) == IB_QPT_UC) &&
+	    unlikely(length_sum > RXE_PORT_MAX_MSG_SZ)) {
+		rxe_dbg_qp(qp,
+			   "message length exceeds the port maximum (local length error)\n");
+		wqe->status = IB_WC_LOC_LEN_ERR;
+		goto err;
+	}
+
 	if (wqe->mask & WR_LOCAL_OP_MASK) {
 		err = rxe_do_local_ops(qp, wqe);
 		if (unlikely(err))

-- 
2.43.0

