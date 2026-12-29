From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:52:53 +0200
Subject: [PATCH rdma-next] RDMA/rxe: do not bind a type 2 MW to a QP that
 is being destroyed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-03-v1-1-836f5e84cfce@akamai.com>
X-B4-Tracking: v=1; b=H4sIACStM2sC/yWMwQqDMBAFf0XeuQu6Smz7K8VDjGvdQlNJbAmI/
 260x2GGWRElqETcixVBfhr14zNUlwJusv4ppENmcMmmYr7STGVNpq/d6AzfWtsgp3OQUdO5eSA
 Mb0te0oLur+K3f4lbjg22bQdMas15cwAAAA==
X-Change-ID: 20261228-p-03-6b3cfc6297a4
To: Zhu Yanjun <zyjzyj2000@gmail.com>, Jason Gunthorpe <jgg@ziepe.ca>, 
 Leon Romanovsky <leon@kernel.org>, Youngsung Ahn <ays511.kr@gmail.com>
Cc: linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548772; l=4440;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=dAYihlfzuZi9Y3fdasaq1r2cnXE0HAfedJxRqSNkbZg=;
 b=uORqCSPIWODvs9C7iPhyfVou15StQj/jOLwfCEWHKJV0p+DrLHl2UY+Oea+Bwhj8vCn/D3tzI
 VznlWf0geJOBuX3GRojAq7EMh9BwjWLw/ggcrOADPX+oibHysqjhdpW
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 9e61a2ac6590 ("RDMA/rxe: refuse to destroy a QP with type 2 MWs
still bound") made rxe_destroy_qp() fail with -EBUSY while
qp->mw_bind_num is not zero, because each bound type 2 MW holds a
reference on the QP and points to it.

The bind itself runs later in the send task, which destroy does not
stop. A type 2 bind that was posted before the destroy can therefore
run after rxe_qp_chk_destroy() has seen a zero count. It takes a new
QP reference, __rxe_cleanup() times out waiting for it and the QP is
freed anyway, with mw->qp still pointing to it. Invalidating or
deallocating the MW later uses the freed QP.

Make the check and the bind exclusive: rxe_qp_chk_destroy() sets
mw_bind_num from 0 to -1 with atomic_cmpxchg(), and rxe_bind_mw() only
binds a type 2 MW if atomic_inc_unless_negative() succeeds, otherwise
the bind fails like any other invalid bind. A failed destroy does not
change the count, so the QP stays usable.

Stopping the send task in destroy was not used instead: response
packets queued for the QP hold a QP reference and are only consumed by
that task, so destroy could then wait for its own timeout.

Found with an AI-assisted code review (Claude Code).

Tested on a KASAN kernel in QEMU with a reproducer that queues many
binds ending with a type 2 bind, rings the doorbell and destroys the
QP at once: before this patch the destroy hit the 50 s timeout WARN in
__rxe_cleanup() and deallocating the MW then caused a KASAN
slab-use-after-free in rxe_mw_cleanup(); with it the destroy returned
within seconds, without the WARN, and there was no KASAN report in 4
runs (127 rounds); destroying a QP with a bound type 2 MW still fails
with -EBUSY and the QP stays usable: it binds another type 2 MW,
invalidating or deallocating the MWs works, and then the destroy
succeeds.

Fixes: 9e61a2ac6590 ("RDMA/rxe: refuse to destroy a QP with type 2 MWs still bound")
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
---
 drivers/infiniband/sw/rxe/rxe_mw.c | 12 +++++++++++-
 drivers/infiniband/sw/rxe/rxe_qp.c |  5 ++++-
 2 files changed, 15 insertions(+), 2 deletions(-)

diff --git a/drivers/infiniband/sw/rxe/rxe_mw.c b/drivers/infiniband/sw/rxe/rxe_mw.c
index 82a20a96a351..151cd44a251f 100644
--- a/drivers/infiniband/sw/rxe/rxe_mw.c
+++ b/drivers/infiniband/sw/rxe/rxe_mw.c
@@ -160,8 +160,8 @@ static void rxe_do_bind_mw(struct rxe_qp *qp, struct rxe_send_wqe *wqe,
 	}
 
 	if (mw->ibmw.type == IB_MW_TYPE_2) {
+		/* qp->mw_bind_num was raised by rxe_bind_mw() */
 		rxe_get(qp);
-		atomic_inc(&qp->mw_bind_num);
 		mw->qp = qp;
 	}
 }
@@ -214,6 +214,16 @@ int rxe_bind_mw(struct rxe_qp *qp, struct rxe_send_wqe *wqe)
 	if (ret)
 		goto err_unlock;
 
+	/* A negative count means that the QP is being destroyed, see
+	 * rxe_qp_chk_destroy(). Do not bind a type 2 MW to it then.
+	 */
+	if (mw->ibmw.type == IB_MW_TYPE_2 &&
+	    unlikely(!atomic_inc_unless_negative(&qp->mw_bind_num))) {
+		rxe_dbg_mw(mw, "attempt to bind a type 2 MW to a QP being destroyed\n");
+		ret = -EINVAL;
+		goto err_unlock;
+	}
+
 	rxe_do_bind_mw(qp, wqe, mw, mr, access);
 err_unlock:
 	spin_unlock_bh(&mw->lock);
diff --git a/drivers/infiniband/sw/rxe/rxe_qp.c b/drivers/infiniband/sw/rxe/rxe_qp.c
index 7c095fe3b73c..256549fde06e 100644
--- a/drivers/infiniband/sw/rxe/rxe_qp.c
+++ b/drivers/infiniband/sw/rxe/rxe_qp.c
@@ -865,8 +865,11 @@ int rxe_qp_chk_destroy(struct rxe_qp *qp)
 	 * bound type 2 memory windows will fail immediately.  Otherwise the
 	 * QP is freed with those references outstanding and the windows are
 	 * left pointing at freed memory (use-after-free).
+	 *
+	 * The send task can still bind a type 2 MW after this check, so
+	 * make the count negative to make rxe_bind_mw() refuse that.
 	 */
-	if (atomic_read(&qp->mw_bind_num)) {
+	if (atomic_cmpxchg(&qp->mw_bind_num, 0, -1)) {
 		rxe_dbg_qp(qp, "Attempt to destroy while type 2 MWs are bound\n");
 		return -EBUSY;
 	}

---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261228-p-03-6b3cfc6297a4

Best regards,
--  
Shahak Morag <smorag@akamai.com>

