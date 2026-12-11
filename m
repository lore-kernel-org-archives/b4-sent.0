From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 08:03:15 +0100
Subject: [PATCH v2 2/4] ceph: don't read the mdsmap without mdsc->mutex on
 an MDS peer reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-mdsmap-dispatch-stall-v2-2-34a0793914af@clyso.com>
References: <20261211-ceph-mdsmap-dispatch-stall-v2-0-34a0793914af@clyso.com>
In-Reply-To: <20261211-ceph-mdsmap-dispatch-stall-v2-0-34a0793914af@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972606; l=3252;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=gTSms1rg9kK2iiTvxlYbGCKld5yECc5uDaamd7MLWpI=;
 b=eCQsHOAV61GmfKCBGAjExKsMW4raOlj/y2iInXcdcDZKXo+2ScCU2+PioMen9qvz90Y4quCD2
 ZTs6aU9aIw4DWdLV7jmrsziIL1aBtNC8mQYlCUQrRl1NaXxguYMuqzd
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
index 1f63ef0736de..f1c025b8b814 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -5264,6 +5264,8 @@ static int encode_snap_realms(struct ceph_mds_client *mdsc,
 static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 			      struct ceph_mds_session *session)
 {
+	struct ceph_entity_addr addr;
+	struct ceph_entity_addr *maddr;
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_msg *reply;
 	int mds = session->s_mds;
@@ -5310,6 +5312,18 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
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
@@ -5341,9 +5355,7 @@ static int send_mds_reconnect(struct ceph_mds_client *mdsc,
 		shrink_dcache_parent(mdsc->fsc->sb->s_root);
 
 	ceph_con_close(&session->s_con);
-	ceph_con_open(&session->s_con,
-		      CEPH_ENTITY_TYPE_MDS, mds,
-		      ceph_mdsmap_get_addr(mdsc->mdsmap, mds));
+	ceph_con_open(&session->s_con, CEPH_ENTITY_TYPE_MDS, mds, &addr);
 
 	/* replay unsafe requests */
 	replay_unsafe_requests(mdsc, session);
@@ -7239,13 +7251,18 @@ static void mds_peer_reset(struct ceph_connection *con)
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

