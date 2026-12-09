MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-sched-tfilter-v2b-v2-1-987a05c47ded@certik.com>
X-B4-Tracking: v=1; b=H4sIAGDOGWsC/yWMSwoCMRAFrzL02oYYNESvIi7y6ZiWISPpOAjD3
 N1El1W8VxsIVSaB67RBpZWFl9JBHyYI2ZUHIcfOoJU2R60uKCFTxJZ4blRx1R7N2ZyStcqqmKD
 /XpUSf37NGxRqcP9LefsnhTZqY+adEPrqSshDCZXYlmXG4WHfv1mb20aaAAAA
X-Change-ID: 20261209-sched-tfilter-v2b-6564f88080df
From: Dickson Wu <dickson.wu@certik.com>
Date: Wed, 09 Dec 2026 14:37:30 +0000
Subject: [PATCH net v2] net/sched: reject a filter action reservation held
 by the current task
To: netdev@vger.kernel.org
Cc: jhs@mojatatu.com, jiri@resnulli.us, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org, marcelo.leitner@gmail.com, vladbu@mellanox.com, 
 druth@chromium.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796853344; l=6786;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Vv6Y3QTafFINvzj9s58cYWVBSwdCUvj50D1I02UCjQI=;
 b=OhLZtT3rCNGjV2pS181hQQqUV1DbpybtI6FYNyAXvf2DaKsvkxYe6PPqaxOOQfKt6z0bNSauh
 Y5f1A8FKeShASbX0KhyIjI3x17K2Bi8YjlXT/K/RBHrVIGRY5nuPTUR
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A filter request can reserve an action index and name the same kind and
index again before the request commits. The second action sees an EBUSY
placeholder and returns EAGAIN. Filter replay rebuilds the same request
indefinitely.

Track the task that owns each pending action reservation. Return a
permanent error with extack when that task encounters its own placeholder.
Keep EAGAIN for reservations held by other tasks, so transient contention
can still replay. This also replaces the v1 replay cap, which could fail
valid requests under contention.

A reproducer is available on request.

Fixes: d864319871b0 ("net/sched: act_api: fix possible infinite loop in tcf_idr_check_alloc()")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v2:
- Detect a reservation held by the executing task and return EEXIST with
  extack, addressing Sashiko's deterministic-collision finding.
- Keep unlimited replay for reservations held by other tasks, addressing
  Sashiko's transient-contention finding.
- Correct Fixes to d864319871b0 as Sashiko suggested.
- v1: https://lore.kernel.org/r/20261205-sched-tfilter3-v1-1-ec7237e72988@certik.com

Tested: W=1 x86_64 and i386 builds of act_api.o, act_gact.o and
cls_matchall.o had zero warnings on base and v2. Strict checkpatch
found no issues. In KVM, the original flower request hung on base and
returned EEXIST with extack on v2. A matchall collision showed the
same result. Distinct indices, concurrent requests and 50 action
teardown cycles completed on both. Matched gact/matchall tdc: 52 passes
and no failures on both; four selected flower cases also passed on
both. The v2 guest booted and shut down normally.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis, the review
and the patch before signing off.

 include/net/act_api.h |  3 +++
 net/sched/act_api.c   | 39 ++++++++++++++++++++++++++++++++++++++-
 2 files changed, 41 insertions(+), 1 deletion(-)

diff --git a/include/net/act_api.h b/include/net/act_api.h
index fd03f6319..59b7f5c99 100644
--- a/include/net/act_api.h
+++ b/include/net/act_api.h
@@ -7,6 +7,7 @@
 */
 
 #include <linux/refcount.h>
+#include <linux/xarray.h>
 #include <net/flow_offload.h>
 #include <net/sch_generic.h>
 #include <net/pkt_sched.h>
@@ -16,6 +17,7 @@
 struct tcf_idrinfo {
 	struct mutex	lock;
 	struct idr	action_idr;
+	struct xarray	pending_owners;
 	struct net	*net;
 };
 
@@ -168,6 +170,7 @@ int tc_action_net_init(struct net *net, struct tc_action_net *tn,
 	tn->idrinfo->net = net;
 	mutex_init(&tn->idrinfo->lock);
 	idr_init(&tn->idrinfo->action_idr);
+	xa_init(&tn->idrinfo->pending_owners);
 	return err;
 }
 
diff --git a/net/sched/act_api.c b/net/sched/act_api.c
index e142d33dc..da1c1e287 100644
--- a/net/sched/act_api.c
+++ b/net/sched/act_api.c
@@ -15,6 +15,7 @@
 #include <linux/kmod.h>
 #include <linux/err.h>
 #include <linux/module.h>
+#include <linux/sched/task.h>
 #include <net/net_namespace.h>
 #include <net/sock.h>
 #include <net/sch_generic.h>
@@ -366,6 +367,15 @@ static void tcf_action_cleanup(struct tc_action *p)
 	free_tcf(p);
 }
 
+static void tcf_idr_release_owner(struct tcf_idrinfo *idrinfo, u32 index)
+{
+	struct task_struct *owner;
+
+	owner = xa_erase(&idrinfo->pending_owners, index);
+	if (owner)
+		put_task_struct(owner);
+}
+
 static int __tcf_action_put(struct tc_action *p, bool bind)
 {
 	struct tcf_idrinfo *idrinfo = p->idrinfo;
@@ -375,6 +385,7 @@ static int __tcf_action_put(struct tc_action *p, bool bind)
 		atomic_dec(&p->tcfa_bindcnt);
 	if (refcount_dec_and_test(&p->tcfa_refcnt)) {
 		idr_remove(&idrinfo->action_idr, p->tcfa_index);
+		tcf_idr_release_owner(idrinfo, p->tcfa_index);
 		mutex_unlock(&idrinfo->lock);
 
 		tcf_action_cleanup(p);
@@ -875,6 +886,7 @@ void tcf_idr_cleanup(struct tc_action_net *tn, u32 index)
 	mutex_lock(&idrinfo->lock);
 	/* Remove ERR_PTR(-EBUSY) allocated by tcf_idr_check_alloc */
 	WARN_ON(!IS_ERR(idr_remove(&idrinfo->action_idr, index)));
+	tcf_idr_release_owner(idrinfo, index);
 	mutex_unlock(&idrinfo->lock);
 }
 EXPORT_SYMBOL(tcf_idr_cleanup);
@@ -893,6 +905,7 @@ int tcf_idr_check_alloc(struct tc_action_net *tn, u32 *index,
 {
 	struct tcf_idrinfo *idrinfo = tn->idrinfo;
 	struct tc_action *p;
+	struct task_struct *owner;
 	int ret;
 	u32 max;
 
@@ -904,8 +917,9 @@ int tcf_idr_check_alloc(struct tc_action_net *tn, u32 *index,
 			/* This means that another process allocated
 			 * index but did not assign the pointer yet.
 			 */
+			owner = xa_load(&idrinfo->pending_owners, *index);
 			rcu_read_unlock();
-			return -EAGAIN;
+			return owner == current ? -EDEADLK : -EAGAIN;
 		}
 
 		if (!p) {
@@ -940,6 +954,18 @@ int tcf_idr_check_alloc(struct tc_action_net *tn, u32 *index,
 	mutex_lock(&idrinfo->lock);
 	ret = idr_alloc_u32(&idrinfo->action_idr, ERR_PTR(-EBUSY), index, max,
 			    GFP_KERNEL);
+	if (!ret) {
+		get_task_struct(current);
+		owner = xa_store(&idrinfo->pending_owners, *index, current,
+				 GFP_KERNEL);
+		if (xa_is_err(owner)) {
+			idr_remove(&idrinfo->action_idr, *index);
+			put_task_struct(current);
+			ret = xa_err(owner);
+		} else if (WARN_ON_ONCE(owner)) {
+			put_task_struct(owner);
+		}
+	}
 	mutex_unlock(&idrinfo->lock);
 
 	/* N binds raced for action allocation,
@@ -958,6 +984,7 @@ void tcf_idrinfo_destroy(const struct tc_action_ops *ops,
 	struct idr *idr = &idrinfo->action_idr;
 	bool mutex_taken = false;
 	struct tc_action *p;
+	struct task_struct *owner;
 	unsigned long id = 1;
 	unsigned long tmp;
 	int ret;
@@ -978,6 +1005,10 @@ void tcf_idrinfo_destroy(const struct tc_action_ops *ops,
 	if (mutex_taken)
 		rtnl_unlock();
 	idr_destroy(&idrinfo->action_idr);
+	id = 0;
+	xa_for_each(&idrinfo->pending_owners, id, owner)
+		put_task_struct(owner);
+	xa_destroy(&idrinfo->pending_owners);
 }
 EXPORT_SYMBOL(tcf_idrinfo_destroy);
 
@@ -1354,6 +1385,7 @@ void tcf_idr_insert_many(struct tc_action *actions[], int init_res[])
 		mutex_lock(&idrinfo->lock);
 		/* Replace ERR_PTR(-EBUSY) allocated by tcf_idr_check_alloc */
 		idr_replace(&idrinfo->action_idr, a, a->tcfa_index);
+		tcf_idr_release_owner(idrinfo, a->tcfa_index);
 		mutex_unlock(&idrinfo->lock);
 	}
 }
@@ -1463,6 +1495,11 @@ struct tc_action *tcf_action_init_1(struct net *net, struct tcf_proto *tp,
 		err = a_o->init(net, nla, est, &a, tp, userflags.value | flags,
 				extack);
 	}
+	if (err == -EDEADLK) {
+		NL_SET_ERR_MSG_MOD(extack,
+				   "Action index already reserved by this request");
+		err = -EEXIST;
+	}
 	if (err < 0)
 		goto err_out;
 	*init_res = err;
-- 
2.43.0

