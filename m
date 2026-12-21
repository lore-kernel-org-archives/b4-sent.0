From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 08:31:14 +0100
Subject: [PATCH v4 2/9] ceph: don't read the mdsmap without mdsc->mutex on
 an MDS peer reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-2-6c17ad3aa2de@clyso.com>
References: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
In-Reply-To: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=3252;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=fFVzKDRJgalTE44X0e3jK2+GXF58RULADT0JXMT+Em0=;
 b=pO704aS3AsS3i6UoDckscQm8HznHVL6iyQyhW2zj6QXcgplJSAwmS3NDR4hFOt9kDaE/JRJHO
 7vTupYGwWCdADJesrywfwzvwdNqG7IXTlE4W4f+z4T0FJRT+dynfF0l
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mds_peer_reset() runs from the MDS connection's worker.  It reads
mdsc->mdsmap without mdsc->mutex, and so does the send_mds_reconnect()
it calls, for the address it reopens the connection to.
ceph_mdsc_handle_mdsmap() replaces and frees the map under that mutex,
so a peer reset racing with a new mdsmap can read a freed map.

Read the MDS state under mdsc->mutex in mds_peer_reset(), and copy the
address in send_mds_reconnect() while it holds mdsc->mutex to check
the session.  A rank that is no longer in the map is skipped like an
unregistered session, instead of passing a NULL address to
ceph_con_open().

Fixes: 7e70f0ed9f3e ("ceph: attempt mds reconnect if mds closes our session")
Fixes: cbcb358b744b ("ceph: skip reconnecting if MDS is not ready")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 27 ++++++++++++++++++++++-----
 1 file changed, 22 insertions(+), 5 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 3a208accd422..6124b8e543a1 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -5279,6 +5279,8 @@ static int encode_snap_realms(struct ceph_mds_client *mdsc,
 static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 			      struct ceph_mds_session *session)
 {
+	struct ceph_entity_addr addr;
+	struct ceph_entity_addr *maddr;
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_msg *reply;
 	int mds = session->s_mds;
@@ -5325,6 +5327,18 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		err = -ENOENT;
 		goto fail_return;
 	}
+	/* the map may be replaced and freed once mdsc->mutex is dropped */
+	maddr = ceph_mdsmap_get_addr(mdsc->mdsmap, mds);
+	if (!maddr) {
+		mutex_unlock(&mdsc->mutex);
+		pr_info_client(cl, "mds%d skipping reconnect, not in mdsmap\n",
+			       mds);
+		mutex_unlock(&session->s_mutex);
+		ceph_msg_put(reply);
+		err = -ENOENT;
+		goto fail_return;
+	}
+	addr = *maddr;
 	mutex_unlock(&mdsc->mutex);
 
 	pr_info_client(cl, "mds%d reconnect start\n", mds);
@@ -5356,9 +5370,7 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		shrink_dcache_parent(mdsc->fsc->sb->s_root);
 
 	ceph_con_close(&session->s_con);
-	ceph_con_open(&session->s_con,
-		      CEPH_ENTITY_TYPE_MDS, mds,
-		      ceph_mdsmap_get_addr(mdsc->mdsmap, mds));
+	ceph_con_open(&session->s_con, CEPH_ENTITY_TYPE_MDS, mds, &addr);
 
 	/* replay unsafe requests */
 	replay_unsafe_requests(mdsc, session);
@@ -7254,13 +7266,18 @@ static void mds_peer_reset(struct ceph_connection *con)
 {
 	struct ceph_mds_session *s = con->private;
 	struct ceph_mds_client *mdsc = s->s_mdsc;
+	int mds_state;
 	int rc;
 
 	pr_warn_client(mdsc->fsc->client, "mds%d closed our session\n",
 		       s->s_mds);
 
-	if (READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_FENCE_IO ||
-	    ceph_mdsmap_get_state(mdsc->mdsmap, s->s_mds) < CEPH_MDS_STATE_RECONNECT)
+	if (READ_ONCE(mdsc->fsc->mount_state) == CEPH_MOUNT_FENCE_IO)
+		return;
+	mutex_lock(&mdsc->mutex);
+	mds_state = ceph_mdsmap_get_state(mdsc->mdsmap, s->s_mds);
+	mutex_unlock(&mdsc->mutex);
+	if (mds_state < CEPH_MDS_STATE_RECONNECT)
 		return;
 
 	/*

-- 
2.53.0

