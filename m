From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 08:31:15 +0100
Subject: [PATCH v4 3/9] ceph: don't bounce an async request back once it
 was submitted
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-3-6c17ad3aa2de@clyso.com>
References: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
In-Reply-To: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=7625;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=qHDxKRH1OzqCNuVbXo0coOJuwLaeqHDw1fNRZ1Vp1Sk=;
 b=XOUok60VHWzKYNRqanQU+NpgbM1eIPZa5541/HECTd/KTR6EuZG3G077fw9JB8Q3pRhtmCD3h
 20PCsXyQkPUDcFxVT55hCfuGub4VLdmNHVLE7L/1hNHzGfIC6jzDDRN
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__do_request() fails an async request with -EJUKEBOX when its MDS is
not active or has no open session, so that the caller redoes it as a
sync request.  That only works on the first try: a forwarded request,
or one kicked after a reconnect, has already returned to user space,
and ceph_async_create_cb() and ceph_async_unlink_cb() take -EJUKEBOX
as "the caller resubmits": the create or unlink is lost without an
error.

Mark a request CEPH_MDS_R_SUBMITTED once ceph_mdsc_submit_request()
has queued it, and bounce it only before that; later it waits for the
session like a sync request.  wait_requests() fails one still parked
at umount with -EIO, so that its callback marks the error.

An async create whose session goes away (cleanup_session_requests())
names an inode number delegated to that session, which the MDS may have
handed out again since.  Sent from another session, a tentacle MDS
asserts on it in InoTable::project_alloc_id(); main since df466e8568d
("mds: allocate a new ino for a replayed create whose ino is not free")
creates the inode under another number.  Mark such a create
CEPH_MDS_R_DELEG_LOST and fail it with -EIO when it is kicked.

Tested with a tentacle MDS and test-only hooks: an async create is held
back in the client, the client is evicted without blocklisting, and the
kicked create goes on after another client has created a file:

  +----------------+----------------------------------+----------------+
  | kernel         | the held create                  | MDS            |
  +----------------+----------------------------------+----------------+
  | before         | lost, without an error           | fine           |
  | resent on a    | the other client got its inode   | asserts; so    |
  | new session    | number; sent again with it       | does the one   |
  |                |                                  | taking over    |
  | after          | fails with -EIO                  | fine           |
  +----------------+----------------------------------+----------------+

The middle row is this patch without CEPH_MDS_R_DELEG_LOST.  Without
the other client's create, the resent one succeeds: the number is free
again by then.

Fixes: 3bb48b4142bb ("ceph: add flag to designate that a request is asynchronous")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/file.c       |  4 +++-
 fs/ceph/mds_client.c | 54 +++++++++++++++++++++++++++++++++++++++++++++++++---
 fs/ceph/mds_client.h |  2 ++
 3 files changed, 56 insertions(+), 4 deletions(-)

diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index b3e6da844762..c6620906b1d0 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -608,7 +608,9 @@ static void wake_async_create_waiters(struct inode *inode,
 				      &ci->i_ceph_flags))
 			check_cap = true;
 	}
-	ceph_kick_flushing_inode_caps(session, ci);
+	/* no session when the create failed before it was sent */
+	if (session)
+		ceph_kick_flushing_inode_caps(session, ci);
 	spin_unlock(&ci->i_ceph_lock);
 
 	if (check_cap)
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 6124b8e543a1..2e708adba2af 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1949,8 +1949,15 @@ static void cleanup_session_requests(struct ceph_mds_client *mdsc,
 		req = rb_entry(p, struct ceph_mds_request, r_node);
 		p = rb_next(p);
 		if (req->r_session &&
-		    req->r_session->s_mds == session->s_mds)
+		    req->r_session->s_mds == session->s_mds) {
 			req->r_attempts = 0;
+			/* its inode number goes with it, see __do_request() */
+			if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
+			    test_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags) &&
+			    req->r_deleg_ino)
+				set_bit(CEPH_MDS_R_DELEG_LOST,
+					&req->r_req_flags);
+		}
 	}
 	mutex_unlock(&mdsc->mutex);
 }
@@ -3708,6 +3715,23 @@ static int __send_request(struct ceph_mds_session *session,
 	return err;
 }
 
+/*
+ * An async request can't wait for a session: its caps and delegated inode
+ * are bound to the one it was meant for.  On the first try, return
+ * -EJUKEBOX and the caller redoes it as a sync request.  Once submitted
+ * (forwarded, or kicked after a reconnect or a stopped rank), the caller
+ * has gone on as if it had been sent, and nothing would redo it or wake
+ * the waiters on the async create: wait for the session like a sync
+ * request does.  Except an async create whose session went away
+ * (CEPH_MDS_R_DELEG_LOST): it names an inode number that session was
+ * delegated, which no other session can use.
+ */
+static bool async_may_bounce(struct ceph_mds_request *req)
+{
+	return test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
+	       !test_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags);
+}
+
 /*
  * send request, or put it on the appropriate wait list.
  */
@@ -3762,13 +3786,22 @@ static void __do_request(struct ceph_mds_client *mdsc,
 			goto finish;
 		}
 	}
+	/*
+	 * The MDS takes an inode number it did not delegate to the session
+	 * from its free ones, and that of a closed session is not free.
+	 */
+	if (test_bit(CEPH_MDS_R_DELEG_LOST, &req->r_req_flags)) {
+		doutc(cl, "async create lost its session\n");
+		err = -EIO;
+		goto finish;
+	}
 
 	put_request_session(req);
 
 	mds = __choose_mds(mdsc, req, &random);
 	if (mds < 0 ||
 	    ceph_mdsmap_get_state(mdsc->mdsmap, mds) < CEPH_MDS_STATE_ACTIVE) {
-		if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags)) {
+		if (async_may_bounce(req)) {
 			err = -EJUKEBOX;
 			goto finish;
 		}
@@ -3809,7 +3842,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 		 * inodes are bound to the session. Just return -EJUKEBOX and
 		 * let the caller retry a sync request in that case.
 		 */
-		if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags)) {
+		if (async_may_bounce(req)) {
 			err = -EJUKEBOX;
 			goto out_session;
 		}
@@ -4034,6 +4067,9 @@ int ceph_mdsc_submit_request(struct ceph_mds_client *mdsc, struct inode *dir,
 	trace_ceph_mdsc_submit_request(mdsc, req);
 	__do_request(mdsc, req);
 	err = req->r_err;
+	/* from now on the caller relies on it, see async_may_bounce() */
+	if (!err)
+		set_bit(CEPH_MDS_R_SUBMITTED, &req->r_req_flags);
 	mutex_unlock(&mdsc->mutex);
 	return err;
 }
@@ -6591,6 +6627,18 @@ static void wait_requests(struct ceph_mds_client *mdsc)
 		while ((req = __get_oldest_req(mdsc))) {
 			doutc(cl, "timed out on tid %llu\n", req->r_tid);
 			list_del_init(&req->r_wait);
+			/*
+			 * Nobody waits for an async one: fail it, so that
+			 * its callback marks the inode and wakes its waiters.
+			 */
+			if (test_bit(CEPH_MDS_R_ASYNC, &req->r_req_flags) &&
+			    !test_bit(CEPH_MDS_R_GOT_UNSAFE,
+				      &req->r_req_flags) &&
+			    !test_bit(CEPH_MDS_R_GOT_RESULT,
+				      &req->r_req_flags)) {
+				req->r_err = -EIO;
+				complete_request(mdsc, req);
+			}
 			__unregister_request(mdsc, req);
 		}
 	}
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ff9ba09f3b59..8ad7ac4af78b 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -361,6 +361,8 @@ struct ceph_mds_request {
 #define CEPH_MDS_R_ASYNC		(8) /* async request */
 #define CEPH_MDS_R_FSCRYPT_FILE		(9) /* must marshal fscrypt_file field */
 #define CEPH_MDS_R_LOOKUP_HANDOFF	(10) /* r_dentry in-lookup, owned by the reply */
+#define CEPH_MDS_R_SUBMITTED		(11) /* submit returned it as queued */
+#define CEPH_MDS_R_DELEG_LOST		(12) /* its delegating session went away */
 	unsigned long	r_req_flags;
 
 	struct mutex r_fill_mutex;

-- 
2.53.0

