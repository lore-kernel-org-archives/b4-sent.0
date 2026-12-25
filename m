From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 25 Dec 2026 17:34:56 +0000
Subject: [PATCH rdma-next v2 1/4] RDMA/siw: Complete the interrupted
 message, not the rejected header
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-siw-reject-hdr-v2-1-f1aee2357498@jamessawyer.co.uk>
References: <20261225-siw-reject-hdr-v2-0-f1aee2357498@jamessawyer.co.uk>
In-Reply-To: <20261225-siw-reject-hdr-v2-0-f1aee2357498@jamessawyer.co.uk>
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Bommarito <michael.bommarito@gmail.com>, 
 linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798220098; l=2797;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=5BZcWFPxHzE+D6x/a7l54wzu/sJnPoT15pgvTaImyl8=;
 b=0YDbe2EfAKVSiie6i+6TkjmsLUpCN8Ijxkmso55z9AE63FNmKAMN39TbaM3wsPZJwyoPMEbG5
 Wo3pNv52ksZBdzOnw5TnpnNcgD3vSfmAKvDqPzUsH/I/bvJn7RqHOlX
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When siw_get_hdr() rejects a header while a message with more DDP
segments is unfinished, siw_tcp_rx_data() calls siw_rdmap_complete() to
complete that message in error. siw_rdmap_complete() takes the WQE from
qp->rx_fpdu, which still belongs to the unfinished message, but the
opcode from srx->hdr, which already holds the rejected header.

A peer can answer an RDMA READ with a first segment without the LAST
flag, then send a header with opcode SEND and a bad DDP version. The
READ is then completed through siw_rqe_complete() and its ORQ entry
stays valid, so siw_sq_flush() completes the same READ again.

With nvmet-rdma, nvmet_rdma_read_data_done() then runs twice for one
request. The Connect command data is fetched with a READ, so the peer
does not need to be an allowed host:

  WARNING: drivers/nvme/target/rdma.c:766 at nvmet_rdma_read_data_done+0xc3/0x2a0
  BUG: KASAN: slab-use-after-free in rdma_rw_ctx_destroy+0x93/0x160
  BUG: KASAN: double-free in rdma_rw_ctx_destroy+0xf5/0x160

Use srx->rdmap_op, which is only set together with qp->rx_fpdu.

The READ is now left to the ORQ flush if the header is rejected after
its first segment. Drop the reference to the sink memory in that case,
since nothing else does.

Tested with a raw iWARP peer and nvmet-rdma under KASAN: the reports are
gone and complete READs still work.

This issue was found and the fix written with AI assistance (Claude).

Fixes: 8b6a361b8c48 ("rdma/siw: receive path")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/infiniband/sw/siw/siw_qp_rx.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/infiniband/sw/siw/siw_qp_rx.c b/drivers/infiniband/sw/siw/siw_qp_rx.c
index 92110132ee56..d4a680322471 100644
--- a/drivers/infiniband/sw/siw/siw_qp_rx.c
+++ b/drivers/infiniband/sw/siw/siw_qp_rx.c
@@ -1233,7 +1233,8 @@ static int siw_rdmap_complete(struct siw_qp *qp, int error)
 	struct siw_rx_stream *srx = &qp->rx_stream;
 	struct siw_wqe *wqe = rx_wqe(qp->rx_fpdu);
 	enum siw_wc_status wc_status = wqe->wc_status;
-	u8 opcode = __rdmap_get_opcode(&srx->hdr.ctrl);
+	/* srx->hdr may already hold a rejected header of the next message */
+	u8 opcode = srx->rdmap_op;
 	int rv = 0;
 
 	switch (opcode) {
@@ -1284,9 +1285,11 @@ static int siw_rdmap_complete(struct siw_qp *qp, int error)
 
 		if (error != 0) {
 			if ((srx->state == SIW_GET_HDR &&
-			     qp->rx_fpdu->first_ddp_seg) || error == -ENODATA)
+			     qp->rx_fpdu->first_ddp_seg) || error == -ENODATA) {
 				/* possible RREQ in ORQ left untouched */
+				siw_wqe_put_mem(wqe, SIW_OP_READ);
 				break;
+			}
 
 			if (wc_status == SIW_WC_SUCCESS)
 				wc_status = SIW_WC_GENERAL_ERR;

-- 
2.98.0

