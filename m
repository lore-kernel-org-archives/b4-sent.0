From: Vangelis Tasoulas <vangelis@tasoulas.net>
Date: Sat, 26 Dec 2026 14:56:08 +0200
Subject: [PATCH v3 2/2] RDMA/rxe: Return -EFAULT for an invalid MR lookup
 in copy_data()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-b4-rxe-send-queue-errors-v3-2-9ea40b0f9b97@tasoulas.net>
References: <20261226-b4-rxe-send-queue-errors-v3-0-9ea40b0f9b97@tasoulas.net>
In-Reply-To: <20261226-b4-rxe-send-queue-errors-v3-0-9ea40b0f9b97@tasoulas.net>
To: Zhu Yanjun <zyjzyj2000@gmail.com>, Jason Gunthorpe <jgg@ziepe.ca>, 
 Leon Romanovsky <leon@kernel.org>, Bob Pearson <rpearsonhpe@gmail.com>
Cc: linux-rdma@vger.kernel.org, Vangelis Tasoulas <vangelis@meta.com>, 
 Wei Lin Guay <wguay@meta.com>, Dag Moxnes <dagmoxnes@meta.com>, 
 Vangelis Tasoulas <vangelis@tasoulas.net>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1819; i=vangelis@tasoulas.net;
 s=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF; h=from:subject:message-id;
 bh=erRN/ijR2X5mnlDRW1hwY9jc6Q3nJX1fkwBNdLjfaTM=;
 b=owEBbQGS/pANAwAKARVCOlepmNphAcsmYgBrL7l3RGMbIbs2IqgK/jfETDnry+8abgj7O6wei
 rG5WDBUmh6JATMEAAEKAB0WIQR8geq5m2E+AMjp+NsVQjpXqZjaYQUCay+5dwAKCRAVQjpXqZja
 YRQ+B/9lfTYF0hp3r+OO838/OcGjineSSUHORUSahmEKJMxh6kHrDqbDgYSB6zKGkP0qeHaHQMW
 epsfbCk9Cxf6WlFTJmrENx+bjnye8IjS7xg9ySxwonkZ+5Qf5bE5LEGSSa4QA2kAmssnAnnr8Oc
 lB5eiA+aC9OL7C7WyhKEE57On6PeAcqcZU2nn3qK2x54plzeJAHHf/xKu/0yzYGRVLBcnWn5Zqw
 loEgsMzBrO/eAbfHS+yjxYgJ/OjTjPmuikne2ydyzFp/FO24nvVYycoNt0E5peua29OV+59Zrzt
 YliqHYbeteBc/PVdkZav6YAOhydFyh+YoHAD5UX6xfb327gr
X-Developer-Key: i=vangelis@tasoulas.net; a=openpgp;
 fpr=DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF
X-Endpoint-Received: by B4 Relay for vangelis@tasoulas.net/DFD13EC46ADDA93B67251F7316E6E1DB52D8B4AF with auth_id=1991
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An lkey that does not reference a memory region valid for the
operation is a Local Protection Error (IBTA spec 11.6.2), and
must be completed with IB_WC_LOC_PROT_ERR. rxe_requester()
already handles this by expecting finish_packet() to return
-EFAULT, but copy_data() returns -EINVAL for an invalid MR
lookup. This sets the WQE error status to IB_WC_LOC_QP_OP_ERR
instead of the expected IB_WC_LOC_PROT_ERR.

Fixes: c1a411268a4b ("RDMA/rxe: Move local ops to subroutine")
Signed-off-by: Vangelis Tasoulas <vangelis@tasoulas.net>

---
No changes in v3.

Changes in v2:
- Add 'Fixes: c1a411268a4b' in the commit message.

v2: https://lore.kernel.org/linux-rdma/20261224-b4-rxe-send-queue-errors-v2-2-1f7e227d54ba@tasoulas.net/
v1: https://lore.kernel.org/linux-rdma/20261219190033.1659786-3-vangelis@tasoulas.net/
---
 drivers/infiniband/sw/rxe/rxe_mr.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/infiniband/sw/rxe/rxe_mr.c b/drivers/infiniband/sw/rxe/rxe_mr.c
index 4b111aad4f4d..f84a1a27a9eb 100644
--- a/drivers/infiniband/sw/rxe/rxe_mr.c
+++ b/drivers/infiniband/sw/rxe/rxe_mr.c
@@ -442,7 +442,12 @@ int copy_data(
 	if (sge->length && (offset < sge->length)) {
 		mr = lookup_mr(pd, access, sge->lkey, RXE_LOOKUP_LOCAL);
 		if (!mr) {
-			err = -EINVAL;
+			/* IBTA spec 11.6.2: an lkey that does not reference a
+			 * memory region valid for the operation is a local
+			 * protection error; rxe_requester() maps -EFAULT to
+			 * IB_WC_LOC_PROT_ERR.
+			 */
+			err = -EFAULT;
 			goto err1;
 		}
 	}
@@ -468,7 +473,7 @@ int copy_data(
 				mr = lookup_mr(pd, access, sge->lkey,
 					       RXE_LOOKUP_LOCAL);
 				if (!mr) {
-					err = -EINVAL;
+					err = -EFAULT;
 					goto err1;
 				}
 			} else {

-- 
2.43.0

