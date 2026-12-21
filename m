From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 12:05:37 +0100
Subject: [PATCH v2 1/6] ceph: don't add caps to a session that has been
 torn down
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-session-reset-fixes-v2-1-1e25b17ed818@clyso.com>
References: <20261221-ceph-session-reset-fixes-v2-0-1e25b17ed818@clyso.com>
In-Reply-To: <20261221-ceph-session-reset-fixes-v2-0-1e25b17ed818@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797851142; l=11509;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=u1EAqWI2c9IncIZzbIwCsto4Eq6Wgm7eT+66rMsHgLk=;
 b=pKdBUATx1hELgte0Ki6jLx4P2puvu4Of7OZ6bR+0DCAchXtHUNckhf/mPCA4dxRwfnbZM4XdF
 QBhh+fnQrgvA65/GirV7bnNIR05nO6ZV33WhoGBls3OhhQ1N4K7a+0u
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_handle_caps() and handle_reply() check that the session is
registered, drop mdsc->mutex and only then take s_mutex.  The session
can be torn down meanwhile from another thread: by the manual session
reset, by check_new_map() for a rank that is no longer in the map, or
by ceph_mdsc_close_sessions() at unmount.  Each of them unregisters the
session and removes its caps under s_mutex.  The message handler then
goes on with the session as it is:

 - a cap import adds a cap to it, which stays on the inode and whose
   release is queued on the dead session when the inode is evicted;
 - a grant, revoke or import for an inode we don't have queues a cap
   release on it;
 - ceph_fill_inode() adds the cap a reply carries;
 - a cap export adds a placeholder cap on the session of the export
   target, which handle_cap_export() opens and locks after it dropped
   the locks.

Nothing sends or frees what is queued on a session that is no longer
OPEN, so the cap is leaked when the session is freed:

  BUG ceph_cap: Objects remaining on __kmem_cache_shutdown()

and when the session is freed before the inode is evicted,
__ceph_remove_cap() uses it after free (KASAN slab-use-after-free on
the session allocated by register_session()).  Both were seen on a
stress run with manual session resets and MDS failovers, the second
with a delay injected before s_mutex is taken.

Have every teardown that unregisters the session and removes its caps
mark it CLOSED under s_mutex before it removes them; the manual reset
marked it under mdsc->mutex only, where a handler that holds s_mutex
could set another state over it.  Then check the state once s_mutex is
held: a cap added before that is removed by the teardown, and with the
session CLOSED drop the cap message, and take a reply on it as one
without a cap.  When the export target's session is CLOSED and we have
no cap from the target yet, purge the exported cap, with the dirty and
flushing state that would have moved to the target, as the target's
teardown would have purged the cap added to it.  If the MDS has kept the
session, it still counts such a cap as ours; a cap message it sends
later for a cap we don't have makes us release it.

An OPEN can likewise come after another thread tore the session down,
since mds_dispatch() found it registered: leave the session CLOSED then,
rather than mark it OPEN again.

When the address of an MDS changes, check_new_map() marked the session
RESTARTING after it dropped s_mutex, and without checking that the
session was still registered once it had waited for s_mutex: over the
CLOSED of a teardown that ran meanwhile, and after it had put its
reference, which was then the last one.  Have it skip a session that
was torn down meanwhile, and set the state under s_mutex.

Where it then kicks the flushing caps of a rank that has gone active, it
likewise put its reference before it used the session, and the session
may have been torn down, and freed, while it sent the reconnect or
waited for s_mutex: check that it is still registered there too.

Fixes: 2f2dc053404f ("ceph: MDS client")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 44 +++++++++++++++++++++++++++++++++++++++++++-
 fs/ceph/inode.c      | 18 +++++++++++++++++-
 fs/ceph/mds_client.c | 50 ++++++++++++++++++++++++++++++++++++++++++++------
 3 files changed, 104 insertions(+), 8 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index cc8748f7e0bd..214d66c27a2b 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -4471,6 +4471,8 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 	struct ceph_mds_session *tsession = NULL;
 	struct ceph_cap *cap, *tcap, *new_cap = NULL;
 	struct ceph_inode_info *ci = ceph_inode(inode);
+	bool purged = false, invalidate = false;
+	int purge_iputs = 0;
 	u64 t_cap_id;
 	u32 t_issue_seq, t_mseq;
 	int target, issued;
@@ -4536,8 +4538,25 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 		ceph_remove_cap(mdsc, cap, ci, false);
 		goto out_unlock;
 	} else if (tsession) {
+		int flag;
+
+		/*
+		 * The target session may have been torn down while we waited
+		 * for its s_mutex: don't add a cap to it (see
+		 * ceph_handle_caps()).  Purge the exported cap instead, as
+		 * the teardown would have purged the cap we would have
+		 * added, with the dirty and flushing state that would have
+		 * moved to it.
+		 */
+		if (READ_ONCE(tsession->s_state) == CEPH_MDS_SESSION_CLOSED) {
+			purge_iputs = ceph_purge_inode_cap(inode, cap,
+							   &invalidate);
+			purged = true;
+			goto out_unlock;
+		}
+
 		/* add placeholder for the export target */
-		int flag = (cap == ci->i_auth_cap) ? CEPH_CAP_FLAG_AUTH : 0;
+		flag = (cap == ci->i_auth_cap) ? CEPH_CAP_FLAG_AUTH : 0;
 		tcap = new_cap;
 		ceph_add_cap(inode, tsession, t_cap_id, issued, 0,
 			     t_issue_seq - 1, t_mseq, (u64)-1, flag, &new_cap);
@@ -4589,6 +4608,15 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 	}
 	if (new_cap)
 		ceph_put_cap(mdsc, new_cap);
+	if (purged) {
+		/* as remove_session_caps_cb() and remove_session_caps() do */
+		wake_up_all(&ci->i_cap_wq);
+		wake_up_all(&mdsc->cap_flushing_wq);
+		if (invalidate)
+			ceph_queue_invalidate(inode);
+		while (purge_iputs--)
+			iput(inode);
+	}
 }
 
 /*
@@ -4872,6 +4900,20 @@ void ceph_handle_caps(struct ceph_mds_session *session,
 
 	mutex_lock(&session->s_mutex);
 
+	/*
+	 * The session may have been torn down while we waited for
+	 * s_mutex: its caps are removed, and nothing would ever remove a
+	 * cap added to it now (by an import), or send a cap release
+	 * queued on it.  Every teardown that removes the caps of a session
+	 * it unregisters marks it CLOSED before, under s_mutex, so a cap
+	 * added before we see CLOSED is removed by it.
+	 */
+	if (READ_ONCE(session->s_state) == CEPH_MDS_SESSION_CLOSED) {
+		doutc(cl, " mds%d session closed, dropping %s\n",
+		      session->s_mds, ceph_cap_op_name(op));
+		goto done;
+	}
+
 	if (!inode) {
 		doutc(cl, " i don't have ino %llx\n", vino.ino);
 
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index 151879b402c4..7b9dfd48fa5e 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -1105,6 +1105,7 @@ int ceph_fill_inode(struct inode *inode, struct folio *locked_folio,
 	bool queue_trunc = false;
 	bool new_version = false;
 	bool fill_inline = false;
+	bool session_closed = false;
 	umode_t mode = le32_to_cpu(info->mode);
 	dev_t rdev = le32_to_cpu(info->rdev);
 
@@ -1136,6 +1137,21 @@ int ceph_fill_inode(struct inode *inode, struct folio *locked_folio,
 
 	info_caps = le32_to_cpu(info->cap.caps);
 
+	/*
+	 * The session may have been torn down while the reply waited for
+	 * its s_mutex: its caps are removed, and nothing would ever remove
+	 * a cap added to it now, or send the release of it.  Take the
+	 * reply as one without a cap.
+	 */
+	if (info_caps && !ceph_in_snap(inode) && session &&
+	    READ_ONCE(session->s_state) == CEPH_MDS_SESSION_CLOSED) {
+		session_closed = true;
+		doutc(cl, "%p %llx.%llx mds%d session closed, ignoring caps %s\n",
+		      inode, ceph_vinop(inode), session->s_mds,
+		      ceph_cap_string(info_caps));
+		info_caps = 0;
+	}
+
 	/* prealloc new cap struct */
 	if (info_caps && !ceph_in_snap(inode)) {
 		new_cap = ceph_get_cap(mdsc, caps_reservation);
@@ -1446,7 +1462,7 @@ int ceph_fill_inode(struct inode *inode, struct folio *locked_folio,
 	}
 
 	if (cap_fmode >= 0) {
-		if (!info_caps)
+		if (!info_caps && !session_closed)
 			pr_warn_client(cl, "mds issued no caps on %llx.%llx\n",
 				       ceph_vinop(inode));
 		__ceph_touch_fmode(ci, mdsc, cap_fmode);
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 1f63ef0736de..dc0f01301bce 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4692,6 +4692,16 @@ static void handle_session(struct ceph_mds_session *session,
 
 	switch (op) {
 	case CEPH_SESSION_OPEN:
+		/*
+		 * The session may have been torn down since mds_dispatch()
+		 * found it registered: it must stay CLOSED (see
+		 * ceph_handle_caps()).
+		 */
+		if (session->s_state == CEPH_MDS_SESSION_CLOSED) {
+			doutc(cl, "mds%d open of a torn down session\n",
+			      session->s_mds);
+			break;
+		}
 		if (session->s_state == CEPH_MDS_SESSION_RECONNECTING)
 			pr_info_client(cl, "mds%d reconnect success\n",
 				       session->s_mds);
@@ -5870,6 +5880,11 @@ static void ceph_mdsc_reset_workfn(struct work_struct *work)
 		mutex_unlock(&mdsc->mutex);
 
 		mutex_lock(&sessions[i]->s_mutex);
+		/*
+		 * See ceph_handle_caps(): a handler that held s_mutex when
+		 * we marked it may have changed the state since.
+		 */
+		sessions[i]->s_state = CEPH_MDS_SESSION_CLOSED;
 		cleanup_session_requests(mdsc, sessions[i]);
 		remove_session_caps(sessions[i]);
 		mutex_unlock(&sessions[i]->s_mutex);
@@ -6000,6 +6015,8 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			mutex_unlock(&mdsc->mutex);
 
 			mutex_lock(&s->s_mutex);
+			/* see ceph_handle_caps() */
+			s->s_state = CEPH_MDS_SESSION_CLOSED;
 			cleanup_session_requests(mdsc, s);
 			remove_session_caps(s);
 			mutex_unlock(&s->s_mutex);
@@ -6019,10 +6036,20 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			mutex_unlock(&mdsc->mutex);
 			mutex_lock(&s->s_mutex);
 			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
+			if (mdsc->sessions[i] != s) {
+				/*
+				 * Torn down meanwhile: it stays CLOSED (see
+				 * ceph_handle_caps()), and our reference
+				 * may be the last one.
+				 */
+				mutex_unlock(&s->s_mutex);
+				ceph_put_mds_session(s);
+				continue;
+			}
 			ceph_con_close(&s->s_con);
-			mutex_unlock(&s->s_mutex);
 			s->s_state = CEPH_MDS_SESSION_RESTARTING;
+			mutex_unlock(&s->s_mutex);
+			ceph_put_mds_session(s);
 		} else if (oldstate == newstate) {
 			continue;  /* nothing new with this mds */
 		}
@@ -6054,16 +6081,25 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			if (oldstate != CEPH_MDS_STATE_CREATING &&
 			    oldstate != CEPH_MDS_STATE_STARTING)
 				pr_info_client(cl, "mds%d recovery completed\n",
-					       s->s_mds);
+					       i);
 			kick_requests(mdsc, i);
+			/*
+			 * The session may have been torn down, and freed,
+			 * while we sent the reconnect above, or while we wait
+			 * for its s_mutex below.
+			 */
+			if (mdsc->sessions[i] != s)
+				continue;
 			ceph_get_mds_session(s);
 			mutex_unlock(&mdsc->mutex);
 			mutex_lock(&s->s_mutex);
 			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
-			ceph_kick_flushing_caps(mdsc, s);
-			wake_up_session_caps(s, RECONNECT);
+			if (mdsc->sessions[i] == s) {
+				ceph_kick_flushing_caps(mdsc, s);
+				wake_up_session_caps(s, RECONNECT);
+			}
 			mutex_unlock(&s->s_mutex);
+			ceph_put_mds_session(s);
 		}
 	}
 
@@ -6951,6 +6987,8 @@ void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc)
 			__unregister_session(mdsc, session);
 			mutex_unlock(&mdsc->mutex);
 			mutex_lock(&session->s_mutex);
+			/* see ceph_handle_caps() */
+			session->s_state = CEPH_MDS_SESSION_CLOSED;
 			remove_session_caps(session);
 			mutex_unlock(&session->s_mutex);
 			ceph_put_mds_session(session);

-- 
2.53.0

