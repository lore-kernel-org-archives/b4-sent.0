From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 24 Dec 2026 13:32:10 +0000
Subject: [PATCH rdma-next 1/2] RDMA/siw: Advance the ORQ when a READ
 completes in error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-siw-flush-reads-v1-1-b850c41c4194@jamessawyer.co.uk>
References: <20261224-siw-flush-reads-v1-0-b850c41c4194@jamessawyer.co.uk>
In-Reply-To: <20261224-siw-flush-reads-v1-0-b850c41c4194@jamessawyer.co.uk>
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798119132; l=1794;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=hS7K51uhXHkRyOxx8fCCCTTSgB2SoWFypE/EiLi0UAk=;
 b=Ocogx73GANQsTWz0DeS3V6EPdHim/da0ZeSxgESQSNfTNrVae/ACLnPfp+667twBo1+7i0Gw6
 juvXCwVdNWrCtwhN+wOEZRbxSafo3tKoTDpvndp99F6yhnvQj+J/yWS
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an RDMA READ fails after its first response segment,
siw_rdmap_complete() completes it and clears the flags of its ORQ entry,
but does not advance qp->orq_get. siw_sq_flush() stops at the first ORQ
entry without flags, so the READs queued behind the failed one are never
completed.

With nvmet-rdma, a peer can cause this before it is accepted as a host:
send two Connect commands, answer the first READ with two response
segments, then send a header that siw rejects. The second READ keeps a
reference on the queue, and the release worker stays in D state:

  nvmet_sq_destroy_killed+0x24/0xb0
  nvmet_rdma_free_queue+0x77/0x330
  nvmet_rdma_release_queue_work+0x2c/0x40

Advance qp->orq_get as siw_check_tx_fence() does for a READ that
completes without error.

This issue was found and the fix written with AI assistance (Claude).

Fixes: 8b6a361b8c48 ("rdma/siw: receive path")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 drivers/infiniband/sw/siw/siw_qp_rx.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/infiniband/sw/siw/siw_qp_rx.c b/drivers/infiniband/sw/siw/siw_qp_rx.c
index 92110132ee56..2df74be69ddd 100644
--- a/drivers/infiniband/sw/siw/siw_qp_rx.c
+++ b/drivers/infiniband/sw/siw/siw_qp_rx.c
@@ -1319,8 +1319,14 @@ static int siw_rdmap_complete(struct siw_qp *qp, int error)
 			rv = siw_check_tx_fence(qp);
 		} else {
 			/* Disable current ORQ element */
-			if (qp->attrs.orq_size)
+			if (qp->attrs.orq_size) {
+				unsigned long flags;
+
+				spin_lock_irqsave(&qp->orq_lock, flags);
 				WRITE_ONCE(orq_get_current(qp)->flags, 0);
+				qp->orq_get++;
+				spin_unlock_irqrestore(&qp->orq_lock, flags);
+			}
 		}
 		break;
 

-- 
2.98.0

