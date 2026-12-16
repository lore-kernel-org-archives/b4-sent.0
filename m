From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 16 Dec 2026 09:42:52 +0100
Subject: [PATCH 2/2] ceph: don't reconnect while a message of the old
 connection is handled
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-wip-mdsmap-reconnect-fixes-v1-2-5b3f8291a6af@clyso.com>
References: <20261216-wip-mdsmap-reconnect-fixes-v1-0-5b3f8291a6af@clyso.com>
In-Reply-To: <20261216-wip-mdsmap-reconnect-fixes-v1-0-5b3f8291a6af@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797410582; l=10520;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=9dBk7qlKMBRe/pAKKO/3BQtBLkpnmgWISozcS5RQ4Y0=;
 b=YBDOr9KNRQv+CQgNjJeWLjgKmxeZhf0g1k94LZnzLiU0n3NmlIxPbh3F6BpeXGKWmmf2jIEjX
 OR+yQI+ZxWUDrC8jxUITjZwl85/3Y/17+NtzzqpLSI1iLr7suEIEVKo
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mds_dispatch() drops a message whose connection was closed for a
reconnect since it came, but only checks that once, under mdsc->mutex,
at the start.  handle_reply() then unregisters a safe request or puts
an unsafe one on s_unsafe, drops mdsc->mutex, parses the reply and
looks up its target, and only then takes s_mutex to install the trace
and caps.  A reconnect can be built and sent in between: the map closes
the connection and the recovery work takes s_mutex first.  The reply's
ceph_fill_trace() then adds caps from the old daemon with the new
s_cap_gen, which the reconnect didn't report, so the new daemon doesn't
know them.  Dropping the reply at that point would lose the completion
of a request that is no longer registered.  ceph_handle_snap(),
handle_lease() and ceph_handle_quota() have the same gap between the
check and the state they change.

Count the session messages being handled, from the check in
mds_dispatch() (under mdsc->mutex) until the handler returns.
send_mds_reconnect() checks the count in the mdsc->mutex hold where it
decides to reconnect: if a message is being handled it drops both
mutexes, waits for it and starts over; otherwise it closes the old
connection in that same hold, so that everything the connection still
delivers is dropped as stale and the request resent, as for a message
that comes after check_new_map() closed it.  The wait is in the
recovery work or in the connection's own peer reset callback, which
can't overlap a dispatch of that connection, never in the monitor
dispatch.

A handler that closes all sessions on a corrupt message flushes the
recovery work from within the dispatch: ceph_mdsc_close_sessions() sets
sessions_closed and wakes the waiting reconnects, which then leave the
reconnect owed (delayed_work() retries it) rather than wait for that
dispatch.  They wait on one queue of the client, not of the session,
so that a reconnect whose session was unregistered meanwhile (by a
manual reset) is woken as well.

Tested on a KASAN + lockdep kernel against a vstart cluster (one
active MDS and a standby; two kernel clients), failing rank 0 over
while a message from the old daemon is held by a test-only delay,
one run each unless noted ("before" is the check_new_map() series
without this patch and the previous one, "base" the tree before it):

  held message            kernel  first               result
  OPEN reply, accepted    base    reconnect, reply    WARN cap_id
  (25 s before s_mutex)   before  reconnect, reply    WARN cap_id
                          after   reply, reconnect    clean (3 runs)
  OPEN reply, before      after   reconnect           reply dropped,
  mds_dispatch's check                                resent, open ok
                                                      (2 runs)
  quota, accepted         before  reconnect, quota    -
                          after   quota, reconnect    clean (2 runs)
  snap, accepted          before  reconnect, snap     -
                          after   snap, reconnect     clean (2 runs)
  OPEN reply, accepted,   after   reconnect waits     the waiter gives
  closes all sessions                                 up, no hang
  the same, and a manual  s_wq    reconnect waits     hung: reconnect
  reset unregisters the                               and umount -f
  session while the                                   never return
  reconnect waits         after   reconnect waits     the waiter gives
                                                      up, no hang
  peer reset (new daemon  before  2 resets, 2         no write failed
  on rank 0's address)    after   reconnects          the same (2 runs)

"first" is what ran first, the reconnect being built or the held
handler.  "WARN cap_id" is the WARN_ON(cap->cap_id != cap_id) in
ceph_add_cap() when the new daemon later sends its own cap for the
inode the stale reply installed.  "s_wq" is this patch with a wait
queue per session: the reset's session is no longer one that
ceph_mdsc_close_sessions() can wake, so the recovery work hangs in
send_mds_reconnect() (hung task report), and the connection worker
that flushes it and umount -f stay in D state.  Of the rows with
several runs, one run is with this patch as it is; the others were
with a wait queue per session, which behaves the same there.  In the
reset rows the held reply adds its cap to the session the reset tore
down, which gives KASAN use-after-free reports later on; that happens
on the tree before the check_new_map() series as well ("ceph: don't
add caps to a session that has been torn down").  A lease message
couldn't be triggered in this setup (the client held the directory's
caps), so handle_lease() is covered only by the same count.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261215134443.3658249-1-amarkuze@redhat.com/
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 42 +++++++++++++++++++++++++++---------------
 fs/ceph/mds_client.h | 10 ++++++++--
 2 files changed, 35 insertions(+), 17 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 2cacb0882531..44ac53f4f9b2 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1161,7 +1161,6 @@ static struct ceph_mds_session *register_session(struct ceph_mds_client *mdsc,
 	INIT_WORK(&s->s_cap_release_work, ceph_cap_release_work);
 	INIT_WORK(&s->s_recover_work, ceph_session_recover_work);
 	atomic_set(&s->s_dispatching, 0);
-	init_waitqueue_head(&s->s_dispatch_wq);
 
 	INIT_LIST_HEAD(&s->s_cap_dirty);
 	INIT_LIST_HEAD(&s->s_cap_flushing);
@@ -5503,11 +5502,10 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	mutex_lock(&mdsc->mutex);
 	if (session->s_state == CEPH_MDS_SESSION_CLOSED ||
 	    session->s_state == CEPH_MDS_SESSION_REJECTED ||
-	    READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_SHUTDOWN ||
-	    mdsc->sessions_closed) {
+	    READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_SHUTDOWN) {
 		/*
-		 * never reopened in place, umount -f, or all sessions are
-		 * being closed: don't retry it on every map
+		 * never reopened in place, or umount -f: don't retry it on
+		 * every map
 		 */
 		clear_bit(CEPH_MDS_SESSION_NEED_RECONNECT,
 			  &session->s_recover_flags);
@@ -5565,14 +5563,26 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 	 * a reply installs caps and a trace once it gets s_mutex, after
 	 * it has unregistered its request or put it on s_unsafe, so it
 	 * can't be dropped.  Let it finish first, without our locks, and
-	 * check again.
+	 * check again.  Once all sessions are being closed, that handler
+	 * may be the one closing them, and flushing the work we run in:
+	 * leave the reconnect owed (delayed_work() retries it while the
+	 * MDS waits for it) instead.
 	 */
 	if (atomic_read(&session->s_dispatching)) {
+		bool closed = mdsc->sessions_closed;
+
 		mutex_unlock(&mdsc->mutex);
 		mutex_unlock(&session->s_mutex);
+		if (closed) {
+			doutc(cl, "mds%d reconnect deferred, sessions closed\n",
+			      mds);
+			ceph_msg_put(reply);
+			err = -EAGAIN;
+			goto fail_return;
+		}
 		doutc(cl, "mds%d reconnect waits for messages being handled\n",
 		      mds);
-		wait_event(session->s_dispatch_wq,
+		wait_event(mdsc->dispatch_wq,
 			   !atomic_read(&session->s_dispatching) ||
 			   READ_ONCE(mdsc->sessions_closed));
 		goto retry;
@@ -7110,6 +7120,7 @@ int ceph_mdsc_init(struct ceph_fs_client *fsc)
 	atomic64_set(&mdsc->dirty_folios, 0);
 	init_waitqueue_head(&mdsc->flush_end_wq);
 	init_waitqueue_head(&mdsc->session_close_wq);
+	init_waitqueue_head(&mdsc->dispatch_wq);
 	INIT_LIST_HEAD(&mdsc->waiting_for_map);
 	mdsc->quotarealms_inodes = RB_ROOT;
 	mutex_init(&mdsc->quotarealms_inodes_mutex);
@@ -7593,13 +7604,12 @@ void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc)
 	/* a map, request or cap export must not register new ones now */
 	mdsc->sessions_closed = true;
 	/*
-	 * nor reconnect them: a reconnect waiting for a message being
-	 * handled gives up (we may be called from that handler, on a
-	 * corrupt message, and flush the work it runs in below)
+	 * and a reconnect waiting for a message being handled gives up
+	 * for now (we may be called from that handler, on a corrupt
+	 * message, and flush the work it runs in below), also on a
+	 * session no longer registered
 	 */
-	for (i = 0; i < mdsc->max_sessions; i++)
-		if (mdsc->sessions[i])
-			wake_up_all(&mdsc->sessions[i]->s_dispatch_wq);
+	wake_up_all(&mdsc->dispatch_wq);
 	for (i = 0; i < mdsc->max_sessions; i++) {
 		session = __ceph_lookup_mds_session(mdsc, i);
 		if (!session)
@@ -8021,8 +8031,10 @@ static void mds_dispatch(struct ceph_connection *con, struct ceph_msg *msg)
 		pr_err_client(cl, "received unknown message type %d %s\n",
 			      type, ceph_msg_type_name(type));
 	}
-	if (atomic_dec_and_test(&s->s_dispatching))
-		wake_up_all(&s->s_dispatch_wq);
+	/* the barrier of atomic_dec_and_test() pairs with wait_event()'s */
+	if (atomic_dec_and_test(&s->s_dispatching) &&
+	    wq_has_sleeper(&mdsc->dispatch_wq))
+		wake_up_all(&mdsc->dispatch_wq);
 out:
 	ceph_msg_put(msg);
 }
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index 0ed6fc11dfe3..96bd0561d7e2 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -310,10 +310,10 @@ struct ceph_mds_session {
 	 * Messages of s_con being handled: counted in mds_dispatch() under
 	 * mdsc->mutex, at the check that the connection wasn't closed since
 	 * they came, until their handler returns.  send_mds_reconnect()
-	 * waits for none to be left before it closes the connection.
+	 * waits for none to be left (on mdsc->dispatch_wq) before it
+	 * closes the connection.
 	 */
 	atomic_t          s_dispatching;
-	wait_queue_head_t s_dispatch_wq;
 };
 
 /* s_recover_flags bits */
@@ -533,6 +533,12 @@ struct ceph_mds_client {
 	struct ceph_mdsmap      *mdsmap;
 	struct completion       safe_umount_waiters;
 	wait_queue_head_t       session_close_wq;
+	/*
+	 * a session's s_dispatching dropped to 0, or sessions_closed was
+	 * set: one queue for all sessions, so that a reconnect waiting on
+	 * one that got unregistered meanwhile is still woken
+	 */
+	wait_queue_head_t       dispatch_wq;
 	struct list_head        waiting_for_map;
 	int 			mdsmap_err;
 

-- 
2.53.0

