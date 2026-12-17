From: Eric Davis <eric.davis@broadcom.com>
Date: Thu, 17 Dec 2026 10:48:59 -0800
Subject: [PATCH rdma-next v4 01/14] RDMA/mthca: zero the MR allocations
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-uet-ib-core-v4-1-e4e3e9075b44@broadcom.com>
References: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
In-Reply-To: <20261217-uet-ib-core-v4-0-e4e3e9075b44@broadcom.com>
To: Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Margolin <mrgolin@amazon.com>, linux-rdma@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Eric Davis <eric.davis@broadcom.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797533358; l=1380;
 i=eric.davis@broadcom.com; s=20261014; h=from:subject:message-id;
 bh=o+JUksad8JOZrg0n1RrhkbECynC6JfJKgqA7z5E2lQk=;
 b=aJQ20jscqfmjL11/hxXCYzj/0Bu3NexPrhMnShcC5muEUH/EaKTtpgpn347jdo+I5qO7uJQCS
 2rFVfWeylUyDt5bstkCWwxdaLqLuu8SiINFtLBMIxXzGba3+f5NbfbM
X-Developer-Key: i=eric.davis@broadcom.com; a=ed25519;
 pk=uy3oCTOYBipIPjryXGMynBmtPvbO6qN2FOrduzpiI4A=
X-Endpoint-Received: by B4 Relay for eric.davis@broadcom.com/20261014 with auth_id=1186
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mthca_get_dma_mr() and mthca_reg_user_mr() allocate their MR with
kmalloc, but core expects a zeroed ib_mr from the driver. The
UVERBS_METHOD_REG_MR ioctl doesn't set mr->dm or mr->sig_attrs, which
the write() command clears, and mr->dmah is set only when the region is
registered with a DMA handle. So on mthca, ib_dereg_mr_user() can kfree
a garbage sig_attrs and decrement the usecnt of a garbage dm or dmah.

Fixes: 5b2e45049dc0 ("IB/core: Add UVERBS_METHOD_REG_MR on the MR object")
Signed-off-by: Eric Davis <eric.davis@broadcom.com>
---
 drivers/infiniband/hw/mthca/mthca_provider.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/infiniband/hw/mthca/mthca_provider.c b/drivers/infiniband/hw/mthca/mthca_provider.c
index 8989e572e32c..81231cbb4893 100644
--- a/drivers/infiniband/hw/mthca/mthca_provider.c
+++ b/drivers/infiniband/hw/mthca/mthca_provider.c
@@ -824,7 +824,7 @@ static struct ib_mr *mthca_get_dma_mr(struct ib_pd *pd, int acc)
 	struct mthca_mr *mr;
 	int err;
 
-	mr = kmalloc_obj(*mr);
+	mr = kzalloc_obj(*mr);
 	if (!mr)
 		return ERR_PTR(-ENOMEM);
 
@@ -874,7 +874,7 @@ static struct ib_mr *mthca_reg_user_mr(struct ib_pd *pd, u64 start, u64 length,
 			return ERR_PTR(err);
 	}
 
-	mr = kmalloc_obj(*mr);
+	mr = kzalloc_obj(*mr);
 	if (!mr)
 		return ERR_PTR(-ENOMEM);
 

-- 
2.56.1

