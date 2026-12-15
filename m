From: Xiubo Li <xiubo.li@clyso.com>
Date: Tue, 15 Dec 2026 02:20:37 +0100
Subject: [PATCH v2 2/2] ceph: hold the session reference until its last use
 in check_new_map()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-ceph-capfix-session-close-v2-2-b87824aad2be@clyso.com>
References: <20261215-b4-ceph-capfix-session-close-v2-0-b87824aad2be@clyso.com>
In-Reply-To: <20261215-b4-ceph-capfix-session-close-v2-0-b87824aad2be@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797297646; l=4176;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ZALD2YSZVoBJzZ4d1rga7E0qfcbBgpNrtUZ3wuyleY8=;
 b=oJjX0zZyRr6e22QiZQofNZH/Rpt5eEKUKMRx33JsYVE9LZEfhXrESdJJyTMxG2KOyCMz4VQJd
 qQ9EMRmORPAA2PBDwgvCcc6Qb1Ee6J+giAHd+0lwuEcU+z5sPoYOw/N
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

check_new_map() drops mdsc->mutex to take a session's s_mutex when the
MDS address changed, when it sends a reconnect, and when the MDS went
active.  It takes a reference on the session first, but puts it right
after retaking the locks and then goes on using the session: it closes
its connection and moves it to RESTARTING, or kicks its flushing caps.
A session reset or a SESSION_CLOSE can tear the session down and
unregister it meanwhile.  The put can then drop the last reference,
and the session is used after it is freed; or, if someone else still
holds a reference, a session that was already torn down is moved from
CLOSED back to RESTARTING.

Keep the reference until the session is no longer used, and after
retaking the locks go on only if the session is still registered and
not CLOSED.  A session that was torn down meanwhile is left alone: the
teardown kicks the requests of that MDS itself.

Tested with a delay injected where check_new_map() has dropped
mdsc->mutex for an MDS whose address changed (mds fail), and a manual
session reset run in that window (KASAN + lockdep kernel, 2 active
MDSs):

  base and with the previous patch only:
    session closed and unregistered when the locks are retaken,
    then moved to RESTARTING ("now restarting, registered 0")
  with this patch:
    the torn-down session is skipped; reconnect goes to the new
    session, file system usable, no KASAN/lockdep report

The use-after-free itself did not show in these runs: another
reference to the session was still held when check_new_map() put its
own.

Fixes: b52861897be8 ("ceph: add client reset state machine and session teardown")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/mds_client.c | 37 ++++++++++++++++++++++++++++++++-----
 1 file changed, 32 insertions(+), 5 deletions(-)

diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index c0ce56cc6fa9..f5e034795be0 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -6028,6 +6028,20 @@ int ceph_mdsc_schedule_reset(struct ceph_mds_client *mdsc,
 }
 
 
+/*
+ * Whether a session that was looked up before mdsc->mutex was dropped is
+ * still registered and has not been torn down meanwhile.
+ *
+ * called under mdsc->mutex.
+ */
+static bool __session_is_live(struct ceph_mds_client *mdsc,
+			      struct ceph_mds_session *s)
+{
+	return s->s_mds < mdsc->max_sessions &&
+	       mdsc->sessions[s->s_mds] == s &&
+	       s->s_state != CEPH_MDS_SESSION_CLOSED;
+}
+
 /*
  * compare old and new mdsmaps, kicking requests
  * and closing out old connections as necessary
@@ -6094,10 +6108,16 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			mutex_unlock(&mdsc->mutex);
 			mutex_lock(&s->s_mutex);
 			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
+			if (!__session_is_live(mdsc, s)) {
+				/* torn down while mdsc->mutex was dropped */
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
@@ -6118,6 +6138,11 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 					       "mds%d reconnect failed: %d\n",
 					       i, rc);
 			mutex_lock(&mdsc->mutex);
+			if (!__session_is_live(mdsc, s)) {
+				/* torn down while mdsc->mutex was dropped */
+				ceph_put_mds_session(s);
+				continue;
+			}
 			ceph_put_mds_session(s);
 		}
 
@@ -6135,10 +6160,12 @@ static void check_new_map(struct ceph_mds_client *mdsc,
 			mutex_unlock(&mdsc->mutex);
 			mutex_lock(&s->s_mutex);
 			mutex_lock(&mdsc->mutex);
-			ceph_put_mds_session(s);
-			ceph_kick_flushing_caps(mdsc, s);
-			wake_up_session_caps(s, RECONNECT);
+			if (__session_is_live(mdsc, s)) {
+				ceph_kick_flushing_caps(mdsc, s);
+				wake_up_session_caps(s, RECONNECT);
+			}
 			mutex_unlock(&s->s_mutex);
+			ceph_put_mds_session(s);
 		}
 	}
 

-- 
2.53.0

