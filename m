From: Vangelis Tasoulas <vangelis@tasoulas.net>
Subject: [PATCH v3 0/2] RDMA/rxe: Fix send-queue completion error statuses
Date: Sat, 26 Dec 2026 14:56:06 +0200
Message-Id: <20261226-b4-rxe-send-queue-errors-v3-0-9ea40b0f9b97@tasoulas.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAGa5L2sC/42NQQ6CMBBFr0K6dgyMaIkr72FYtHQqTUyrM0Awp
 He3cgKX7yX//U0JcSBR12pTTEuQkGKB06FSw2jigyC4wgprvDSILdgWeCUQig7eM80ExJxYYPC
 dts51lrRXZf5i8mHd0/e+8BhkSvzZnxb82T+iC0INjdeEqN25teY2GUnz08gx0qT6nPMX/lyws
 8MAAAA=
X-Change-ID: 20261224-b4-rxe-send-queue-errors-cf87bdd8be7f
To: Zhu Yanjun <zyjzyj2000@gmail.com>, Jason Gunthorpe <jgg@ziepe.ca>, 
 Leon Romanovsky <leon@kernel.org>, Bob Pearson <rpearsonhpe@gmail.com>
Cc: linux-rdma@vger.kernel.org, Vangelis Tasoulas <vangelis@meta.com>, 
 Wei Lin Guay <wguay@meta.com>, Dag Moxnes <dagmoxnes@meta.com>, 
 Vangelis Tasoulas <vangelis@tasoulas.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3575; i=vangelis@tasoulas.net;
 s=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF; h=from:subject:message-id;
 bh=s/UjdAWKyaeWj9iSP2whAVOiug4LES5UCyenem9CelM=;
 b=owEBbQGS/pANAwAKARVCOlepmNphAcsmYgBrL7l2PljEmCAGpRT7irp9XFwT7m7NAJv+PLBjA
 gQkPUsg1+GJATMEAAEKAB0WIQR8geq5m2E+AMjp+NsVQjpXqZjaYQUCay+5dgAKCRAVQjpXqZja
 YTtlB/48ZAvY3mpdrlhgaQTrw2HzW7fezohCVoqVEa5/hZtQaPKVXm6svCkKoLVUC4ZLKjRula1
 2XExYMAlwZwg9FWRfQPyK7IxlvN1N2wP5SsdbvqFgjRLm84PYlyckq4GzXn1PP3XbaWCN4l4Ka5
 Xp1jcBYnc64DCSZkGA0PoEzviQyhj55N/fKJHeS3dYyBkwx3dmTSq61DvfEK+kG2GhSM+lhLPmU
 raPyxVF+81Z+37L9b8MEKO3RURmuc0Nfst9HI7jv6P/Z+hTPVt/fT9uj5uAWwLkXm4IU74qx06W
 Xd8QZd2GxdfsfTLepNMR/TnEwHvk7K75SPd/bgWKYTDuClXa
X-Developer-Key: i=vangelis@tasoulas.net; a=openpgp;
 fpr=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF
X-Endpoint-Received: by B4 Relay for vangelis@tasoulas.net/DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF with auth_id=1991
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two send-queue completion behaviors in rdma_rxe to
match the IBTA spec.

The flush fix is a prerequisite for the two status fix: the send-queue
flush completed every drained WQE with IB_WC_WR_FLUSH_ERR, including the
WQE the error occurred in, overwriting the status rxe_requester() had
assigned it. It now keeps that WQE's own status and flushes all other
uncompleted WQEs (C9-209, C10-160.2.1/Table 95).

With that in place: return -EFAULT for an invalid MR lookup in
copy_data(), so the request path completes the work request with a
Local Protection Error (IB_WC_LOC_PROT_ERR) instead of a
Local QP Operation Error (IB_WC_LOC_QP_OP_ERR) (11.6.2, Table 83).

Sashiko-bot flagged patch 1 in v1 and v2 in this series and questioned
if the status of the errored WQE can follow IB_WC_WR_FLUSH_ERR
completions of WQEs posted before it. The IBTA spec allows this
behavior:
- C9-209: "For locally detected transport errors that are detected
  during transmission of request packets, a CA shall stop transmission
  for the affected QP, shall store the state associated with the error
  until any previous incomplete WQEs are completed, and finally complete
  the affected WQE". C9-209 asks for stopping of transmission and
  completion ordering requirements - it does not require the completed
  WQEs preceding the errored WQE to complete successfully.
- Table 95 (C10-160.2.1): "other WQEs: Work Request Flushed Error
  completion". This is not limited to the WQEs following the failing
  one.
- C10-142: "In the case of local send queue errors, any and all Work
  Requests on the Send Queue in which the error occurred are completed
  in error".

To: Zhu Yanjun <zyjzyj2000@gmail.com>
To: Jason Gunthorpe <jgg@ziepe.ca>
To: Leon Romanovsky <leon@kernel.org>
To: Bob Pearson <rpearsonhpe@gmail.com>
Cc: linux-rdma@vger.kernel.org
Cc: Vangelis Tasoulas <vangelis@meta.com>
Cc: Wei Lin Guay <wguay@meta.com>
Cc: Dag Moxnes <dagmoxnes@meta.com>
Signed-off-by: Vangelis Tasoulas <vangelis@tasoulas.net>

Changes in v3:
- Patch 1: read wqe->status with READ_ONCE(); explain why WQEs posted
  before the failing one are flushed as well.
- Patch 2: no changes.
- Patch 3: dropped, to be sent separately.
- Link to v2: https://lore.kernel.org/linux-rdma/20261224-b4-rxe-send-queue-errors-v2-0-1f7e227d54ba@tasoulas.net/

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
Vangelis Tasoulas (2):
      RDMA/rxe: Respect WC statuses when flushing SEND WQEs
      RDMA/rxe: Return -EFAULT for an invalid MR lookup in copy_data()

 drivers/infiniband/sw/rxe/rxe_comp.c | 41 +++++++++++++++++++++++++++++++-----
 drivers/infiniband/sw/rxe/rxe_mr.c   |  9 ++++++--
 2 files changed, 43 insertions(+), 7 deletions(-)
---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261224-b4-rxe-send-queue-errors-cf87bdd8be7f

Best regards,
--  
Vangelis Tasoulas <vangelis@tasoulas.net>

