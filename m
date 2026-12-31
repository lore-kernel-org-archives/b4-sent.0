From: Peder Bergan <peder.bergan@gmail.com>
Date: Thu, 31 Dec 2026 15:47:34 +0100
Subject: [PATCH] eventpoll: reuse the insertion point found by ep_find()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-perf-epoll-reuse-insertion-point-v1-1-33d3b37013a2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAVrNmsC/yWN0Q6CMAxFf4X02UY2hKC/QnzYZic1ZCzbMCaEf
 7fTx3N7e+4OmRJThluzQ6I3Z16DgDo14GYTnoT8EAbd6kHpTmGk5JHiuiyYaMtyD6Io8oZx5VC
 wHwfr20t/HZUB0cREnj+/ien+57zZF7lSvbVhjWhsMsHNNaoLqjvXFI7jC3EzfzWiAAAA
X-Change-ID: 20261231-perf-epoll-reuse-insertion-point-586bf045981a
To: Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>
Cc: Jan Kara <jack@suse.cz>, linux-fsdevel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728458; l=4578;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=rPD6D31T9iTKQb1xeA1URUpsM367gTAeu17rDMwDXng=;
 b=b2fjD0KJj34qKTJEsI5WxxXmQhPtgzJuQwnubiujghNlfSMTNW5+zprJuiKgNqO92csAgKCfr
 IBFlBZ/BSsRDh3VJOew4tsotUEszGM87Ins0vR3hiedcRPBl51elkSR
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

EPOLL_CTL_ADD walks the watch tree twice for a new watch. Since
ep->mtx protects the tree throughout, reuse the insertion point
from the duplicate check. This keeps duplicate detection ahead
of watch accounting and allocation.

I removed and re-added random batches of 256 eventfds. Across ten
pairs of single-vCPU x86-64 KVM boots, median paired time per add
fell by 18% at 4,096 watches and 16% at 65,536. Small sets and
eventfd creation through close showed no consistent gain.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 fs/eventpoll.c | 77 ++++++++++++++++++++++++++--------------------------------
 1 file changed, 34 insertions(+), 43 deletions(-)

diff --git a/fs/eventpoll.c b/fs/eventpoll.c
index cdc9defb482e6f..e5e906f1bd755b 100644
--- a/fs/eventpoll.c
+++ b/fs/eventpoll.c
@@ -418,12 +418,18 @@ static u64 loop_check_gen = 0;
 #define PATH_ARR_SIZE 5
 
 /*
- * Per-do_epoll_ctl() scratch for the loop / path checks. Allocated on
- * the caller's stack; populated by ep_ctl_lock() and the downward
- * walk; consumed by reverse_path_check(); released by ep_ctl_unlock().
- * Only valid while the caller holds epnested_mutex.
+ * Per-call state for do_epoll_ctl_file(). Only the loop and path
+ * checks require epnested_mutex.
  */
 struct ep_ctl_ctx {
+	/*
+	 * ep_find() saves the insertion point on a miss. Keep ep->mtx
+	 * held and the tree unchanged until insertion.
+	 */
+	struct rb_node **link;
+	struct rb_node *parent;
+	bool leftmost;
+
 	/*
 	 * Outer eventpoll for one ep_loop_check(); if the downward walk
 	 * reaches it the insert would form a cycle.
@@ -1461,26 +1467,33 @@ static int ep_alloc(struct eventpoll **pep)
  * are protected by the "mtx" mutex, and ep_find() must be called with
  * "mtx" held.
  */
-static struct epitem *ep_find(struct eventpoll *ep, struct epoll_key *tf)
+static struct epitem *ep_find(struct eventpoll *ep, struct epoll_key *tf,
+			      struct ep_ctl_ctx *ctx)
 {
-	int kcmp;
-	struct rb_node *rbp;
-	struct epitem *epi, *epir = NULL;
+	struct rb_node **link = &ep->rbr.rb_root.rb_node, *parent = NULL;
+	bool leftmost = true;
 
-	for (rbp = ep->rbr.rb_root.rb_node; rbp; ) {
-		epi = rb_entry(rbp, struct epitem, rbn);
+	while (*link) {
+		struct epitem *epi;
+		int kcmp;
+
+		parent = *link;
+		epi = rb_entry(parent, struct epitem, rbn);
 		kcmp = ep_cmp_ffd(tf, &epi->ffd);
-		if (kcmp > 0)
-			rbp = rbp->rb_right;
-		else if (kcmp < 0)
-			rbp = rbp->rb_left;
-		else {
-			epir = epi;
-			break;
+		if (kcmp > 0) {
+			link = &parent->rb_right;
+			leftmost = false;
+		} else if (kcmp < 0) {
+			link = &parent->rb_left;
+		} else {
+			return epi;
 		}
 	}
 
-	return epir;
+	ctx->parent = parent;
+	ctx->link = link;
+	ctx->leftmost = leftmost;
+	return NULL;
 }
 
 /*
@@ -1648,29 +1661,6 @@ static void ep_ptable_queue_proc(struct file *file, wait_queue_head_t *whead,
 	epi->pwqlist = pwq;
 }
 
-static void ep_rbtree_insert(struct eventpoll *ep, struct epitem *epi)
-{
-	int kcmp;
-	struct rb_node **p = &ep->rbr.rb_root.rb_node, *parent = NULL;
-	struct epitem *epic;
-	bool leftmost = true;
-
-	while (*p) {
-		parent = *p;
-		epic = rb_entry(parent, struct epitem, rbn);
-		kcmp = ep_cmp_ffd(&epi->ffd, &epic->ffd);
-		if (kcmp > 0) {
-			p = &parent->rb_right;
-			leftmost = false;
-		} else
-			p = &parent->rb_left;
-	}
-	rb_link_node(&epi->rbn, parent, p);
-	rb_insert_color_cached(&epi->rbn, &ep->rbr, leftmost);
-}
-
-
-
 /*
  * Upper bound on wakeup paths emanating from any one watched file,
  * indexed by path depth (1..PATH_ARR_SIZE). For example, we allow
@@ -1896,7 +1886,8 @@ static int ep_register_epitem(struct ep_ctl_ctx *ctx, struct eventpoll *ep,
 	if (full_check && !tep)
 		list_file(tfile, ctx);
 
-	ep_rbtree_insert(ep, epi);
+	rb_link_node(&epi->rbn, ctx->parent, ctx->link);
+	rb_insert_color_cached(&epi->rbn, &ep->rbr, ctx->leftmost);
 
 	if (tep)
 		mutex_unlock(&tep->mtx);
@@ -2719,7 +2710,7 @@ int do_epoll_ctl_file(struct file *f, int op, struct epoll_key *tf,
 	 * Look the target up in ep's RB tree. We hold ep->mtx, so the
 	 * item stays valid until we release.
 	 */
-	epi = ep_find(ep, tf);
+	epi = ep_find(ep, tf, &ctx);
 
 	error = -EINVAL;
 	switch (op) {

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-perf-epoll-reuse-insertion-point-586bf045981a

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

