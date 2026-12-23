From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 18:24:06 +0900
Subject: [PATCH 2/3] nfsd: keep a layout whose recall has no backchannel to
 go out on
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-nfsd-layout-recall-lost-v1-2-8ba00d1a531e@samsung.com>
References: <20261223-nfsd-layout-recall-lost-v1-0-8ba00d1a531e@samsung.com>
In-Reply-To: <20261223-nfsd-layout-recall-lost-v1-0-8ba00d1a531e@samsung.com>
To: Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>
Cc: Christoph Hellwig <hch@lst.de>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798017844; l=10262;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=TRYYT8MK8r19WIFSsMXIWhcJQuwlXxk9nLmcXstKja4=;
 b=yQUYQ5EP9UF+rO4TtPrfVnqvFVC2TBwggxtAxld3J8EXbKcBAnG3fWfdnRf1JPYFGFuhggonT
 X7ES8+Q2mkNCv/yLwi+0yH8rv5wbPqRJUaxtae+m94lWkYQw5+d4I7D
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a client has no backchannel, for example right after its TCP
connection broke, nfsd4_run_cb_work() destroys a layout recall without
sending it. The client's layouts and lease are dropped, and the truncate
that caused the recall frees blocks the client still writes to.

Keep the recall and try again every second, until the client returns the
layout or is fenced. It is fenced when the lease break times out, when
it becomes a courtesy client, or two lease periods after the first
failed try, or after its first answer if there was one. Conflicting
operations now wait for that.

Commit c1ccfcf1a9bf ("NFSD: Reschedule CB operations when backchannel
rpc_clnt is shut down") kept every callback without a limit, and was
reverted because a dead client held up the callbacks of all others. This
retry stops when the layout is returned or fenced, and each client has
its own workqueue now.

Fixes: c5c707f96fc9 ("nfsd: implement pNFS layout recalls")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
A retry from ->release, as Chuck proposed in the report that led to the
revert, would need its own count in cl_cb_inflight while its timer is
pending: https://bugzilla.kernel.org/show_bug.cgi?id=218735

Tested by cutting the TCP connection of a client that writes with
O_DIRECT, and then truncating the file on the server. The client wrote
to freed blocks in 8 of 8 runs on the base, and in none of 15 with this
series.
---
 fs/nfsd/nfs4callback.c | 15 ++++++++--
 fs/nfsd/nfs4layouts.c  | 79 +++++++++++++++++++++++++++++++++++++++++++-------
 fs/nfsd/state.h        | 12 +++++++-
 3 files changed, 92 insertions(+), 14 deletions(-)

diff --git a/fs/nfsd/nfs4callback.c b/fs/nfsd/nfs4callback.c
index ac65ba4c4b7..ea159fd98ce 100644
--- a/fs/nfsd/nfs4callback.c
+++ b/fs/nfsd/nfs4callback.c
@@ -1165,7 +1165,13 @@ static int max_cb_time(struct net *net)
 	return max(((u32)nn->nfsd4_lease)/10, 1u) * HZ;
 }
 
-static bool nfsd4_queue_cb(struct nfsd4_callback *cb)
+/**
+ * nfsd4_queue_cb - requeue a callback that nfsd4_run_cb() has started
+ * @cb: callback to requeue
+ *
+ * Return: false if @cb was already queued.
+ */
+bool nfsd4_queue_cb(struct nfsd4_callback *cb)
 {
 	struct nfs4_client *clp = cb->cb_clp;
 
@@ -1870,8 +1876,13 @@ nfsd4_run_cb_work(struct work_struct *work)
 	if (!clnt || clp->cl_state == NFSD4_COURTESY) {
 		/*
 		 * Callback channel broken, client killed or
-		 * nfs4_client in courtesy state; give up.
+		 * nfs4_client in courtesy state; give up, unless the
+		 * callback has to wait for the client to come back.
 		 */
+		if (!test_bit(NFSD4_CLIENT_CB_KILL, &clp->cl_flags) &&
+		    cb->cb_ops && cb->cb_ops->undelivered &&
+		    cb->cb_ops->undelivered(cb))
+			return;
 		nfsd41_destroy_cb(cb);
 		return;
 	}
diff --git a/fs/nfsd/nfs4layouts.c b/fs/nfsd/nfs4layouts.c
index b9f9d20c021..e3bf39d628f 100644
--- a/fs/nfsd/nfs4layouts.c
+++ b/fs/nfsd/nfs4layouts.c
@@ -47,6 +47,8 @@ static const struct nfsd4_callback_ops nfsd4_cb_layout_ops;
 static const struct lease_manager_operations nfsd4_layouts_lm_ops;
 
 static void nfsd4_layout_fence_worker(struct work_struct *work);
+static void nfsd4_layout_recall_retry(struct work_struct *work);
+static bool nfsd4_layout_start_fence(struct nfs4_layout_stateid *ls);
 
 const struct nfsd4_layout_ops *nfsd4_layout_ops[LAYOUT_TYPE_MAX] =  {
 #ifdef CONFIG_NFSD_FLEXFILELAYOUT
@@ -392,11 +394,13 @@ nfsd4_alloc_layout_stateid(struct nfsd4_compound_state *cstate,
 	}
 
 	ls->ls_recall_start = 0;
+	ls->ls_unsent_start = 0;
 	ls->ls_fenced = false;
 	ls->ls_fence_inflight = false;
 	ls->ls_fence_stopped = false;
 	ls->ls_fence_delay = 0;
 	INIT_DELAYED_WORK(&ls->ls_fence_work, nfsd4_layout_fence_worker);
+	INIT_DELAYED_WORK(&ls->ls_recall_retry, nfsd4_layout_recall_retry);
 
 	if (nfsd4_layout_setlease(ls)) {
 		nfs4_put_stid(stp);
@@ -827,6 +831,8 @@ nfsd4_return_all_client_layouts(struct nfs4_client *clp)
 
 		nfsd4_stop_layout_fence(ls);
 		nfsd4_return_all_layouts(ls, &reaplist);
+		/* Do not wait for the timer of a recall with nothing left */
+		flush_delayed_work(&ls->ls_recall_retry);
 		nfs4_put_stid(&ls->ls_stid);
 	}
 
@@ -961,19 +967,21 @@ static bool nfsd4_layout_fenced(struct nfs4_layout_stateid *ls)
 }
 
 /*
- * Client gets 2 lease periods to return the layout, counted from its first
- * answer. task->tk_start is reset each time the RPC task is restarted, so it
- * cannot anchor the limit.
+ * Client gets 2 lease periods to return the layout, counted from @start: its
+ * first answer, or the first time that a recall could not be sent to it.
+ * task->tk_start is reset each time the RPC task is restarted, so it cannot
+ * anchor the limit.
  */
-static bool nfsd4_layout_recall_expired(struct nfs4_layout_stateid *ls)
+static bool nfsd4_layout_recall_expired(struct nfs4_layout_stateid *ls,
+					ktime_t *start)
 {
 	struct nfsd_net *nn = net_generic(ls->ls_stid.sc_client->net,
 					  nfsd_net_id);
 	ktime_t now = ktime_get_boottime();
 
-	if (!ls->ls_recall_start)
-		ls->ls_recall_start = now;
-	return !ktime_before(now, ktime_add_ns(ls->ls_recall_start,
+	if (!*start)
+		*start = now;
+	return !ktime_before(now, ktime_add_ns(*start,
 				(u64)nn->nfsd4_lease * NSEC_PER_SEC * 2));
 }
 
@@ -1014,9 +1022,9 @@ nfsd4_cb_layout_done(struct nfsd4_callback *cb, struct rpc_task *task)
 		if (list_empty(&ls->ls_layouts))
 			return 1;
 		/*
-		 * The fence worker of a lease break is done: revoke the
-		 * layouts (RFC 8881 section 12.5.6), before one lease period
-		 * (section 12.5.5) when fs.lease-break-time is shorter.
+		 * The fence worker is done: revoke the layouts (RFC 8881
+		 * section 12.5.6), before one lease period (section 12.5.5)
+		 * when fs.lease-break-time is shorter.
 		 */
 		if (nfsd4_layout_fenced(ls)) {
 			trace_nfsd_layout_recall_fail(&ls->ls_stid.sc_stateid);
@@ -1024,7 +1032,7 @@ nfsd4_cb_layout_done(struct nfsd4_callback *cb, struct rpc_task *task)
 		}
 
 		/* Poll the client until it's done with the layout */
-		if (!nfsd4_layout_recall_expired(ls)) {
+		if (!nfsd4_layout_recall_expired(ls, &ls->ls_recall_start)) {
 			rpc_delay(task, HZ/100); /* 10 mili-seconds */
 			return 0;
 		}
@@ -1078,10 +1086,59 @@ nfsd4_cb_layout_release(struct nfsd4_callback *cb)
 	nfs4_put_stid(&ls->ls_stid);
 }
 
+static void nfsd4_layout_recall_retry(struct work_struct *work)
+{
+	struct nfs4_layout_stateid *ls =
+		container_of(to_delayed_work(work), struct nfs4_layout_stateid,
+			     ls_recall_retry);
+
+	nfsd4_queue_cb(&ls->ls_recall);
+}
+
+/*
+ * The client can still write through its layouts while it has no
+ * backchannel, so do not drop them. Try again until the client is back,
+ * once a second like the first retry of the fence worker, and have it
+ * fenced if that takes too long, or if its lease has expired.
+ */
+static bool
+nfsd4_cb_layout_undelivered(struct nfsd4_callback *cb)
+{
+	struct nfs4_layout_stateid *ls =
+		container_of(cb, struct nfs4_layout_stateid, ls_recall);
+	struct nfs4_client *clp = ls->ls_stid.sc_client;
+	ktime_t *start;
+	bool finished;
+
+	/* Such a layout type takes no lease and has no blocks to protect */
+	if (nfsd4_layout_ops[ls->ls_layout_type]->disable_recalls)
+		return false;
+	/* Returned or fenced, or the layout is being revoked or torn down */
+	spin_lock(&ls->ls_lock);
+	finished = list_empty(&ls->ls_layouts) || ls->ls_fenced ||
+		   ls->ls_fence_stopped;
+	spin_unlock(&ls->ls_lock);
+	if (finished)
+		return false;
+	/*
+	 * The first answer starts the client's time, as in ->done, however
+	 * long it took to reach the client (RFC 8881 section 12.5.5).
+	 */
+	start = ls->ls_recall_start ? &ls->ls_recall_start :
+				      &ls->ls_unsent_start;
+	if ((clp->cl_state == NFSD4_COURTESY ||
+	     nfsd4_layout_recall_expired(ls, start)) &&
+	    nfsd4_layout_start_fence(ls))
+		return false;
+	queue_delayed_work(clp->cl_callback_wq, &ls->ls_recall_retry, HZ);
+	return true;
+}
+
 static const struct nfsd4_callback_ops nfsd4_cb_layout_ops = {
 	.prepare	= nfsd4_cb_layout_prepare,
 	.done		= nfsd4_cb_layout_done,
 	.release	= nfsd4_cb_layout_release,
+	.undelivered	= nfsd4_cb_layout_undelivered,
 	.opcode		= OP_CB_LAYOUTRECALL,
 };
 
diff --git a/fs/nfsd/state.h b/fs/nfsd/state.h
index c5ae9ae34f0..8d10fd51132 100644
--- a/fs/nfsd/state.h
+++ b/fs/nfsd/state.h
@@ -122,6 +122,12 @@ struct nfsd4_callback_ops {
 	bool (*prepare)(struct nfsd4_callback *cb);
 	int (*done)(struct nfsd4_callback *cb, struct rpc_task *task);
 	void (*release)(struct nfsd4_callback *cb);
+	/*
+	 * Called when @cb cannot be sent, because the client has no
+	 * backchannel or is in courtesy state. Return true to keep @cb,
+	 * and call nfsd4_queue_cb() to try again.
+	 */
+	bool (*undelivered)(struct nfsd4_callback *cb);
 	uint32_t opcode;
 };
 
@@ -867,8 +873,11 @@ struct nfs4_layout_stateid {
 	u32				ls_layout_type;
 	struct nfsd_file		*ls_file;
 	struct nfsd4_callback		ls_recall;
+	struct delayed_work		ls_recall_retry;
 	stateid_t			ls_recall_sid;
 	ktime_t				ls_recall_start;
+	/* The first time that the recall could not be sent */
+	ktime_t				ls_unsent_start;
 	/* The client has answered NFS4_OK to the recall */
 	bool				ls_recall_accepted;
 	bool				ls_recalled;
@@ -877,7 +886,7 @@ struct nfs4_layout_stateid {
 	struct delayed_work		ls_fence_work;
 	struct mutex			ls_fence_mutex; /* serializes fence shutdown */
 	unsigned int			ls_fence_delay;
-	/* Set once a lease break's fence worker is done */
+	/* Set once the fence worker is done */
 	bool				ls_fenced;
 	bool				ls_fence_inflight;
 	bool				ls_fence_stopped;
@@ -966,6 +975,7 @@ extern void nfsd41_cb_destroy_referring_call_list(struct nfsd4_callback *cb);
 extern void nfsd4_init_cb(struct nfsd4_callback *cb, struct nfs4_client *clp,
 		const struct nfsd4_callback_ops *ops, enum nfsd4_cb_op op);
 extern bool nfsd4_run_cb(struct nfsd4_callback *cb);
+extern bool nfsd4_queue_cb(struct nfsd4_callback *cb);
 
 static inline void nfsd4_try_run_cb(struct nfsd4_callback *cb)
 {

-- 
2.43.0

