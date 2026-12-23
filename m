From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 18:24:05 +0900
Subject: [PATCH 1/3] nfsd: split two helpers out of the layout recall code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-nfsd-layout-recall-lost-v1-1-8ba00d1a531e@samsung.com>
References: <20261223-nfsd-layout-recall-lost-v1-0-8ba00d1a531e@samsung.com>
In-Reply-To: <20261223-nfsd-layout-recall-lost-v1-0-8ba00d1a531e@samsung.com>
To: Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>
Cc: Christoph Hellwig <hch@lst.de>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798017844; l=5600;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=lIF5T7fgz4uXAPGkqZ8jlvHMsjLAdREgDtMBTW75QtI=;
 b=eSkShmZNKLnVsm410+6xuUfEH7yf0R9ObMUaEycv6A0bJfIb+Bi4BQEUHObWbN4/Fq/dWCOMA
 EAyUf2aw610DTt96BHLbJwxZyYTSP7c86vtaPaBFJCQDYI1Z75v/LD0
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nfsd4_cb_layout_done() limits the time a client has to return a recalled
layout. nfsd4_layout_lm_breaker_timedout() hands a layout to the fence
worker. A recall that cannot be sent needs both, but it has no RPC
completion and may have no lease break.

Move the two parts into nfsd4_layout_recall_expired() and
nfsd4_layout_start_fence(). No functional change.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 fs/nfsd/nfs4layouts.c | 94 ++++++++++++++++++++++++++++-----------------------
 1 file changed, 52 insertions(+), 42 deletions(-)

diff --git a/fs/nfsd/nfs4layouts.c b/fs/nfsd/nfs4layouts.c
index d6d437f08bd..b9f9d20c021 100644
--- a/fs/nfsd/nfs4layouts.c
+++ b/fs/nfsd/nfs4layouts.c
@@ -960,13 +960,28 @@ static bool nfsd4_layout_fenced(struct nfs4_layout_stateid *ls)
 	return fenced;
 }
 
+/*
+ * Client gets 2 lease periods to return the layout, counted from its first
+ * answer. task->tk_start is reset each time the RPC task is restarted, so it
+ * cannot anchor the limit.
+ */
+static bool nfsd4_layout_recall_expired(struct nfs4_layout_stateid *ls)
+{
+	struct nfsd_net *nn = net_generic(ls->ls_stid.sc_client->net,
+					  nfsd_net_id);
+	ktime_t now = ktime_get_boottime();
+
+	if (!ls->ls_recall_start)
+		ls->ls_recall_start = now;
+	return !ktime_before(now, ktime_add_ns(ls->ls_recall_start,
+				(u64)nn->nfsd4_lease * NSEC_PER_SEC * 2));
+}
+
 static int
 nfsd4_cb_layout_done(struct nfsd4_callback *cb, struct rpc_task *task)
 {
 	struct nfs4_layout_stateid *ls =
 		container_of(cb, struct nfs4_layout_stateid, ls_recall);
-	struct nfsd_net *nn;
-	ktime_t now, cutoff;
 	const struct nfsd4_layout_ops *ops;
 	struct nfsd_file *fl;
 
@@ -1009,20 +1024,7 @@ nfsd4_cb_layout_done(struct nfsd4_callback *cb, struct rpc_task *task)
 		}
 
 		/* Poll the client until it's done with the layout */
-		now = ktime_get_boottime();
-		nn = net_generic(ls->ls_stid.sc_client->net, nfsd_net_id);
-
-		/*
-		 * Client gets 2 lease periods to return it, counted from its
-		 * first answer. task->tk_start is reset each time the RPC task
-		 * is restarted, so it cannot anchor the limit.
-		 */
-		if (!ls->ls_recall_start)
-			ls->ls_recall_start = now;
-		cutoff = ktime_add_ns(ls->ls_recall_start,
-				      (u64)nn->nfsd4_lease * NSEC_PER_SEC * 2);
-
-		if (ktime_before(now, cutoff)) {
+		if (!nfsd4_layout_recall_expired(ls)) {
 			rpc_delay(task, HZ/100); /* 10 mili-seconds */
 			return 0;
 		}
@@ -1273,34 +1275,13 @@ static void nfsd4_layout_fence_worker(struct work_struct *work)
 	spin_unlock(&ls->ls_lock);
 }
 
-/**
- * nfsd4_layout_lm_breaker_timedout - The layout recall has timed out.
- * @fl: file to check
- *
- * Schedule a worker to fence the client from accessing the block device.
- * If the layout type has no fence operation, the worker runs the fence
- * script instead.
- *
- * This function runs under the protection of the spin_lock flc_lock.
- * At this time, the file_lease associated with the layout stateid is
- * on the flc_list. A reference count is incremented on the layout
- * stateid to prevent it from being freed while the fence worker is
- * executing. Once the fence worker finishes its operation, it releases
- * this reference.
- *
- * The fence worker continues to run until either the client has been
- * fenced or the layout becomes invalid. The layout can become invalid
- * as a result of a LAYOUTRETURN or when the CB_LAYOUT recall callback
- * has completed.
- *
- * Return true if the file_lease should be disposed of by the caller;
- * otherwise, return false.
+/*
+ * Have the fence worker cut the client off. Returns true if there is nothing
+ * to fence, the fence is done, or the fence worker was stopped because the
+ * layout is being revoked or torn down.
  */
-static bool
-nfsd4_layout_lm_breaker_timedout(struct file_lease *fl)
+static bool nfsd4_layout_start_fence(struct nfs4_layout_stateid *ls)
 {
-	struct nfs4_layout_stateid *ls = fl->c.flc_owner;
-
 	/*
 	 * Make sure layout has not been returned yet before
 	 * taking a reference count on the layout stateid. The
@@ -1330,6 +1311,35 @@ nfsd4_layout_lm_breaker_timedout(struct file_lease *fl)
 	return false;
 }
 
+/**
+ * nfsd4_layout_lm_breaker_timedout - The layout recall has timed out.
+ * @fl: file to check
+ *
+ * Schedule a worker to fence the client from accessing the block device.
+ * If the layout type has no fence operation, the worker runs the fence
+ * script instead.
+ *
+ * This function runs under the protection of the spin_lock flc_lock.
+ * At this time, the file_lease associated with the layout stateid is
+ * on the flc_list. A reference count is incremented on the layout
+ * stateid to prevent it from being freed while the fence worker is
+ * executing. Once the fence worker finishes its operation, it releases
+ * this reference.
+ *
+ * The fence worker continues to run until either the client has been
+ * fenced or the layout becomes invalid. The layout can become invalid
+ * as a result of a LAYOUTRETURN or when the CB_LAYOUT recall callback
+ * has completed.
+ *
+ * Return true if the file_lease should be disposed of by the caller;
+ * otherwise, return false.
+ */
+static bool
+nfsd4_layout_lm_breaker_timedout(struct file_lease *fl)
+{
+	return nfsd4_layout_start_fence(fl->c.flc_owner);
+}
+
 static const struct lease_manager_operations nfsd4_layouts_lm_ops = {
 	.lm_break		= nfsd4_layout_lm_break,
 	.lm_change		= nfsd4_layout_lm_change,

-- 
2.43.0

