From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 09:39:53 +0100
Subject: [PATCH 1/4] ceph: don't add caps to a session that has been torn
 down
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-session-reset-fixes-v1-1-63caba1e7917@clyso.com>
References: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
In-Reply-To: <20261211-ceph-session-reset-fixes-v1-0-63caba1e7917@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796978402; l=4641;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=WmhuSVLPS0qYrb2M+urYRnrqYci2A36saWzhIu6RMJA=;
 b=yDXVQpClxE7qkS8g1JwgwMCFfqLSGAS5Q7zZtYh+PTLXotJ+uYi0OeYQmj1C0/KNkVVT5dZ9k
 KmuQxTXVKxmC1EhQqij990R5IJotawNZd9av+prOpmTy8xZPiJihnnB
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
 - ceph_fill_inode() adds the cap a reply carries.

Nothing sends or frees what is queued on a session that is no longer
OPEN, so the cap is leaked when the session is freed:

  BUG ceph_cap: Objects remaining on __kmem_cache_shutdown()

and when the session is freed before the inode is evicted,
__ceph_remove_cap() uses it after free (KASAN slab-use-after-free on
the session allocated by register_session()).  Both were seen on a
stress run with manual session resets and MDS failovers, the second
with a delay injected before s_mutex is taken.

Have every teardown mark the session CLOSED before it removes the caps
under s_mutex; the manual reset already does.  Then check the state
once s_mutex is held: a cap added before that is removed by the
teardown, and with the session CLOSED drop the cap message, and take a
reply on it as one without a cap.  The MDS has dropped the session
together with its caps.

Fixes: 2f2dc053404f ("ceph: MDS client")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 14 ++++++++++++++
 fs/ceph/inode.c      | 14 ++++++++++++++
 fs/ceph/mds_client.c |  4 ++++
 3 files changed, 32 insertions(+)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index cc8748f7e0bd..9f30de8673b7 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -4872,6 +4872,20 @@ void ceph_handle_caps(struct ceph_mds_session *session,
 
 	mutex_lock(&session->s_mutex);
 
+	/*
+	 * The session may have been torn down while we waited for
+	 * s_mutex: its caps are removed, and nothing would ever remove a
+	 * cap added to it now (by an import), or send a cap release
+	 * queued on it.  Every teardown marks the session CLOSED before
+	 * it removes the caps under s_mutex, so a cap added before we see
+	 * CLOSED is removed by it.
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
index 151879b402c4..ab8524556f41 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -1136,6 +1136,20 @@ int ceph_fill_inode(struct inode *inode, struct folio *locked_folio,
 
 	info_caps = le32_to_cpu(info->cap.caps);
 
+	/*
+	 * The session may have been torn down while the reply waited for
+	 * its s_mutex: its caps are removed, and nothing would ever remove
+	 * a cap added to it now, or send the release of it.  Take the
+	 * reply as one without a cap.
+	 */
+	if (info_caps && !ceph_in_snap(inode) && session &&
+	    READ_ONCE(session->s_state) == CEPH_MDS_SESSION_CLOSED) {
+		doutc(cl, "%p %llx.%llx mds%d session closed, ignoring caps %s\n",
+		      inode, ceph_vinop(inode), session->s_mds,
+		      ceph_cap_string(info_caps));
+		info_caps = 0;
+	}
+
 	/* prealloc new cap struct */
 	if (info_caps && !ceph_in_snap(inode)) {
 		new_cap = ceph_get_cap(mdsc, caps_reservation);
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 1f63ef0736de..27c08a9661b5 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -6000,6 +6000,8 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			mutex_unlock(&mdsc->mutex);
 
 			mutex_lock(&s->s_mutex);
+			/* see ceph_handle_caps() */
+			s->s_state = CEPH_MDS_SESSION_CLOSED;
 			cleanup_session_requests(mdsc, s);
 			remove_session_caps(s);
 			mutex_unlock(&s->s_mutex);
@@ -6951,6 +6953,8 @@ void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc)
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

