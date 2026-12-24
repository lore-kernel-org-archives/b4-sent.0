From: Vangelis Tasoulas <vangelis@tasoulas.net>
Subject: [PATCH v2 0/3] RDMA/rxe: Fix send-queue completion error statuses
Date: Thu, 24 Dec 2026 20:03:13 +0200
Message-Id: <20261224-b4-rxe-send-queue-errors-v2-0-1f7e227d54ba@tasoulas.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGFeLWsC/x3MQQqDQAxG4atI1g20QVR6leKi4/yj2YyaoAji3
 R1cfov3TnKYwulbnWTY1XXOBfKqaJj+eQRrLCZ5S/MRqTnUbAfYkSOvGzYwzGZzHlLXhhi7gDZ
 RyRdD0uNZ//rrugHhH2wRagAAAA==
X-Change-ID: 20261224-b4-rxe-send-queue-errors-cf87bdd8be7f
To: Zhu Yanjun <zyjzyj2000@gmail.com>, Jason Gunthorpe <jgg@ziepe.ca>, 
 Leon Romanovsky <leon@kernel.org>, Bob Pearson <rpearsonhpe@gmail.com>
Cc: linux-rdma@vger.kernel.org, Vangelis Tasoulas <vangelis@meta.com>, 
 Wei Lin Guay <wguay@meta.com>, Dag Moxnes <dagmoxnes@meta.com>, 
 Vangelis Tasoulas <vangelis@tasoulas.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=2552; i=vangelis@tasoulas.net;
 s=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF; h=from:subject:message-id;
 bh=9TPpgW2Gp7acSfjkhXPfrC9Ayl7ihYztIk7I4Aapfzk=;
 b=owGbwMvMwMUo6mQVvnLGrUTG02pJDNm6cYV396qdXDrxm7hDyZbAi38/aG2pfZJe662dFD8rS
 bXglZlRJ6MxCwMjF4OsmCJLTeOrnbMT7RhOvPxxG2YQKxPIFAYuTgGYSLExB8OEApHdFx9WKqTc
 qfZqqXTcwx5U+S5I7VKk6vdop/jqc56+hQklV29kVWSsOfvRKUjvz4U4gXTJvZ/ebEl5zVJW+/6
 D/ne+uSp77GdJ3eWS/h4Sq/rzm96uhlmv/JgVrjb5B59JttheM3tz6cV1xV9u64Uvr+vnvfK08+
 bD3qym0+ozc8K5k9Pmmfw+9EKWx+j3xIDySOnjv7l+HlJdnS2z3MCjNu7gynT/jsMCHGvPl3T3X
 H7Eukv3d2b9tmf2Xu7Zknen2tjZaXVe6BLY/MsvlV9YR+/wpMsvn+6zzX8jVtFsLrTX7qQy39R/
 LqbluvMC11lpVX2sWx0vkN3UcFwpIWe13hrFueWmOwokAA==
X-Developer-Key: i=vangelis@tasoulas.net; a=openpgp;
 fpr=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF
X-Endpoint-Received: by B4 Relay for vangelis@tasoulas.net/DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF with auth_id=1991
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three send-queue completion behaviors in rdma_rxe to
match the IBTA spec 11.6.2 and Table 83.

The flush fix is a prerequisite for the two status fixes: the send-queue
flush completed every drained WQE with IB_WC_WR_FLUSH_ERR, including the
WQE the error occurred in, overwriting the status rxe_requester() had
assigned it. It now keeps that WQE's own status and flushes all other
uncompleted WQEs.

With that in place: return -EFAULT for an invalid MR lookup in
copy_data(), so the request path completes the work request with a
Local Protection Error (IB_WC_LOC_PROT_ERR) instead of a
Local QP Operation Error (IB_WC_LOC_QP_OP_ERR); and complete a SEND whose
data segments sum past the port's maximum message size with a
Local Length Error (IB_WC_LOC_LEN_ERR), which rxe_requester() previously
did not detect.

To: Zhu Yanjun <zyjzyj2000@gmail.com>
To: Jason Gunthorpe <jgg@ziepe.ca>
To: Leon Romanovsky <leon@kernel.org>
To: Bob Pearson <rpearsonhpe@gmail.com>
Cc: linux-rdma@vger.kernel.org
Cc: Vangelis Tasoulas <vangelis@meta.com>
Cc: Wei Lin Guay <wguay@meta.com>
Cc: Dag Moxnes <dagmoxnes@meta.com>
Signed-off-by: Vangelis Tasoulas <vangelis@tasoulas.net>

Changes in v2:
- Addressed Sashiko review comments from v1
  https://lore.kernel.org/linux-rdma/20261219190033.1659786-1-vangelis@tasoulas.net/
- Patch 1: keep only the first errored WQE's status by adding a
  seen_error latch - only the first errored WQE keeps its status;
  read state with smp_load_acquire(), read status once; Fix the comment.
  Add 'Fixes: 98e891b5e4d9' in the commit message.
- Patch 2: add 'Fixes: c1a411268a4b' in the commit message.
- Patch 3: move the length check after the fence check; gate the
  error check on RC/UC only as required by the IBTA spec; recompute
  the SGE sum in 64 bits and reject dma.resid past the sum.

---
Vangelis Tasoulas (3):
      RDMA/rxe: Respect WC statuses when flushing SEND WQEs
      RDMA/rxe: Return -EFAULT for an invalid MR lookup in copy_data()
      RDMA/rxe: Complete over-length SENDs with IB_WC_LOC_LEN_ERR

 drivers/infiniband/sw/rxe/rxe_comp.c | 37 +++++++++++++++++++++++++++++++-----
 drivers/infiniband/sw/rxe/rxe_mr.c   |  9 +++++++--
 drivers/infiniband/sw/rxe/rxe_req.c  | 31 ++++++++++++++++++++++++++++++
 3 files changed, 70 insertions(+), 7 deletions(-)
---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261224-b4-rxe-send-queue-errors-cf87bdd8be7f

Best regards,
--  
Vangelis Tasoulas <vangelis@tasoulas.net>

