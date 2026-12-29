From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:53:19 +0200
Subject: [PATCH rdma-next] RDMA/siw: publish a new QP only after creation
 can no longer fail
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-04-v1-1-894d9ce281ff@akamai.com>
X-B4-Tracking: v=1; b=H4sIAD6tM2sC/yWMzQqDMBAGX0W+cxd0/cH2VUoPMa66QlNJrAjiu
 xv1OMwwG4J4lYBXssHLokF/LkL2SGAH43ohbSODU64y5pomSguqmJ/G5mUpDSOmk5dO12vzhm+
 /hpysMz63Cv9mFDufG+z7AThEiKpzAAAA
X-Change-ID: 20261228-p-04-6229ac355eb2
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548798; l=3182;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=iSVg2YckSfxE1Nzc5dnUNcu0UxIiVTUnyhc9CRW6qBw=;
 b=Am1c6uZW9G8+nkUvEYzIOdojkDR97WOkBCN/LL8nVXO+/pMz35YGzy+/4ORs15aeRDsNod4p+
 4qt/F/r8UIUD/3AtcU5lYONKS6Jxrg1aG5snbamT6Dpqp7N3/wQrokH
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

siw_create_qp() still inserts the QP into sdev->qp_xa (siw_qp_add())
before it writes the udata response. If that fails (udata->outlen too
small, or ib_respond_udata() faulting), the error path erases the QP
and frees its queues, and the RDMA core kfree()s it, ignoring any
reference taken by QPN meanwhile.

iw_cm_connect() and iw_cm_accept() take such a reference from the user
supplied qp_num, and siw_connect()/siw_accept() store the QP in
cep->qp. A local user can stall the response copy (e.g. on a FUSE page),
connect with the QPN, then let the copy fail; the siw CM work and the
cm_id teardown then use the freed QP.

Only reserve the QPN in siw_qp_add() (xa_alloc() of a NULL entry, which
xa_load() does not return) and store the QP once nothing can fail
anymore. The existing xa_erase() on the error path frees the slot.

Found with an AI-assisted code review.

Fixes: 303ae1cdfdf7 ("rdma/siw: application interface")
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested on a KASAN kernel in QEMU (siw on a dummy netdev) with the
reproducer; not tested on real hardware.
---
 drivers/infiniband/sw/siw/siw_qp.c    | 9 +++++++--
 drivers/infiniband/sw/siw/siw_verbs.c | 7 +++++++
 2 files changed, 14 insertions(+), 2 deletions(-)

diff --git a/drivers/infiniband/sw/siw/siw_qp.c b/drivers/infiniband/sw/siw/siw_qp.c
index 31e7a6b4dd03..06177d0911d0 100644
--- a/drivers/infiniband/sw/siw/siw_qp.c
+++ b/drivers/infiniband/sw/siw/siw_qp.c
@@ -1285,10 +1285,15 @@ void siw_rq_flush(struct siw_qp *qp)
 	}
 }
 
+/*
+ * Reserve a QPN for @qp without making the QP visible to siw_qp_id2obj().
+ * siw_create_qp() publishes it with xa_store() once creation can no
+ * longer fail.
+ */
 int siw_qp_add(struct siw_device *sdev, struct siw_qp *qp)
 {
-	int rv = xa_alloc(&sdev->qp_xa, &qp->base_qp.qp_num, qp, xa_limit_32b,
-			  GFP_KERNEL);
+	int rv = xa_alloc(&sdev->qp_xa, &qp->base_qp.qp_num, NULL,
+			  xa_limit_32b, GFP_KERNEL);
 
 	if (!rv) {
 		kref_init(&qp->ref);
diff --git a/drivers/infiniband/sw/siw/siw_verbs.c b/drivers/infiniband/sw/siw/siw_verbs.c
index b1776dca5078..0dbc40408173 100644
--- a/drivers/infiniband/sw/siw/siw_verbs.c
+++ b/drivers/infiniband/sw/siw/siw_verbs.c
@@ -489,6 +489,13 @@ int siw_create_qp(struct ib_qp *ibqp, struct ib_qp_init_attr *attrs,
 	list_add_tail(&qp->devq, &sdev->qp_list);
 	spin_unlock_irqrestore(&sdev->lock, flags);
 
+	/*
+	 * Publish the QP only now: once a QPN lookup (iWARP CM connect or
+	 * accept) can take a reference, creation must not fail anymore.
+	 * The slot was reserved by siw_qp_add(), so this cannot fail.
+	 */
+	xa_store(&sdev->qp_xa, qp_id(qp), qp, GFP_KERNEL);
+
 	return 0;
 
 err_out_xa:

---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261228-p-04-6229ac355eb2

Best regards,
--  
Shahak Morag <smorag@akamai.com>

