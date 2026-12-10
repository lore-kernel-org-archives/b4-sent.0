From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 10 Dec 2026 01:44:10 +0100
Subject: [PATCH] ceph: remove a closed session's caps before unregistering
 it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-b4-ceph-capfix-session-close-v1-1-d7b52853cf3e@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMUQrCMBCE4auUfXYhSdWiVxEfku1oV6QNWZVC6
 d1N9fGHmW8hQ1EYnZuFCj5qOo01/K4hGeJ4B2tfm4ILRx+847RnQR5YYr7pzAbbLizPycDtKXT
 O9/EgqaNK5II6+vGX67/tnR6Q12bSun4BojxNYIAAAAA=
X-Change-ID: 20261210-b4-ceph-capfix-session-close-392701da5cb7
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796863453; l=6422;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=UQ7lhEYkkNIiztWvmLdLhP29/taTVI2K3JG01VHGPuc=;
 b=uD9VkHxjaNYyWcagJwGVXdLyhqpXdLuDwzNmSoZYwTjQLGq8RhrotgJddkppURBgd3/fp+ajQ
 UiWVphROrvIC+sDFeb1ic9Vu+Hc+vdwgWWCCf3r6+B3+LTF5I94Dj2z
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

handle_session() unregisters a session on CEPH_SESSION_CLOSE before it
calls remove_session_caps(), and the manual reset teardown does the
same.  Once the session is unregistered, a request to the same MDS
opens a new session.  Caps are looked up by MDS rank, so a reply on the
new session that finds a cap of the old one makes ceph_add_cap() move
that cap onto the new session's list without fixing either s_nr_caps:
the WARN_ON(cap != ci->i_auth_cap) in ceph_add_cap() fires, and
remove_session_caps() of the old session then hits
BUG_ON(session->s_nr_caps > 0) with s_cap_lock held.

Seen on a two-active-MDS stress run with manual session resets, MDS
failovers and fsstress, with and without the mdsc->mutex series.

Remove the session's requests and caps first, under s_mutex, and
unregister it afterwards.  Until then the session stays registered in
the CLOSED state and requests to that MDS wait on s_waiting; they are
woken once it is unregistered.  The reset teardown closes the
connection before removing the caps, as unregistering did before, so
that no reply adds a cap to the session behind remove_session_caps(),
and a cap export does not add its placeholder cap to a target session
that is being torn down.  send_mds_reconnect() already skips a session
that is no longer registered.

Fixes: b52861897be8 ("ceph: add client reset state machine and session teardown")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
A session that the MDS closes, or that a manual session reset tears
down, is unregistered before its caps are removed.  A new session to the
same MDS can then take over a cap of the old one, and
remove_session_caps() hits BUG_ON(session->s_nr_caps > 0) with
s_cap_lock held; the other CPUs then spin on that lock and the machine
locks up.

Tested on a KASAN + lockdep + DEBUG_LIST kernel with two active MDSs,
MDS failovers, dir pin flips, manual session resets and fsstress
(15 minute runs, 10 resets each): without this patch the BUG_ON hits
within minutes; with it the runs show no BUG, KASAN or lockdep report
and no requests left at the end.  One run printed
"ceph_add_cap: couldn't find snap realm 0x1" once after both sessions
had been closed; that is not addressed here.
---
 fs/ceph/caps.c       | 13 ++++++++++++-
 fs/ceph/mds_client.c | 36 ++++++++++++++++++++++++++++++------
 2 files changed, 42 insertions(+), 7 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index cc8748f7e0bd..c1eaf7463278 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -4570,7 +4570,18 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 			mutex_lock_nested(&session->s_mutex,
 					  SINGLE_DEPTH_NESTING);
 		}
-		new_cap = ceph_get_cap(mdsc, NULL);
+		if (tsession->s_state == CEPH_MDS_SESSION_CLOSED) {
+			/*
+			 * Being torn down: its caps are being removed, so
+			 * don't add the placeholder to it.
+			 */
+			mutex_unlock(&tsession->s_mutex);
+			ceph_put_mds_session(tsession);
+			tsession = NULL;
+			target = -1;
+		} else {
+			new_cap = ceph_get_cap(mdsc, NULL);
+		}
 	} else {
 		WARN_ON(1);
 		tsession = NULL;
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 1f63ef0736de..a590549ca5eb 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4671,10 +4671,8 @@ static void handle_session(struct ceph_mds_session *session,
 			     &session->s_features))
 			ceph_metric_bind_session(mdsc, session);
 	}
-	if (op == CEPH_SESSION_CLOSE) {
+	if (op == CEPH_SESSION_CLOSE)
 		ceph_get_mds_session(session);
-		__unregister_session(mdsc, session);
-	}
 	/* FIXME: this ttl calculation is generous */
 	session->s_ttl = jiffies + HZ*mdsc->mdsmap->m_session_autoclose;
 	mutex_unlock(&mdsc->mutex);
@@ -4737,6 +4735,18 @@ static void handle_session(struct ceph_mds_session *session,
 		session->s_state = CEPH_MDS_SESSION_CLOSED;
 		cleanup_session_requests(mdsc, session);
 		remove_session_caps(session);
+		/*
+		 * Unregister the session only now that its caps are gone.
+		 * Caps are looked up by MDS rank, so a new session to the
+		 * same MDS must not be opened while this one still has
+		 * caps: a reply on it would take over a cap of this
+		 * session and leave s_nr_caps out of sync.  Until then,
+		 * requests to this MDS wait on s_waiting.
+		 */
+		mutex_lock(&mdsc->mutex);
+		if (mdsc->sessions[mds] == session)
+			__unregister_session(mdsc, session);
+		mutex_unlock(&mdsc->mutex);
 		wake = 2; /* for good measure */
 		wake_up_all(&mdsc->session_close_wq);
 		break;
@@ -5853,6 +5863,7 @@ static void ceph_mdsc_reset_workfn(struct work_struct *work)
 
 		pr_info_client(cl, "mds%d resetting session\n", mds);
 
+		mutex_lock(&sessions[i]->s_mutex);
 		mutex_lock(&mdsc->mutex);
 		if (mds >= mdsc->max_sessions ||
 		    mdsc->sessions[mds] != sessions[i]) {
@@ -5860,19 +5871,32 @@ static void ceph_mdsc_reset_workfn(struct work_struct *work)
 				       "mds%d session already torn down, skipping\n",
 				       mds);
 			mutex_unlock(&mdsc->mutex);
+			mutex_unlock(&sessions[i]->s_mutex);
 			ceph_put_mds_session(sessions[i]);
 			sessions[i] = NULL;
 			continue;
 		}
 		sessions[i]->s_state = CEPH_MDS_SESSION_CLOSED;
-		__unregister_session(mdsc, sessions[i]);
-		__wake_requests(mdsc, &sessions[i]->s_waiting);
 		mutex_unlock(&mdsc->mutex);
 
-		mutex_lock(&sessions[i]->s_mutex);
+		/*
+		 * Close the connection first, so that no more replies or
+		 * cap messages add caps to this session, and remove the
+		 * caps before unregistering it, so that no new session to
+		 * this MDS is opened while this one still has caps (see
+		 * handle_session()).
+		 */
+		ceph_con_close(&sessions[i]->s_con);
 		cleanup_session_requests(mdsc, sessions[i]);
 		remove_session_caps(sessions[i]);
+		mutex_lock(&mdsc->mutex);
+		if (mdsc->sessions[mds] == sessions[i])
+			__unregister_session(mdsc, sessions[i]);
+		mutex_unlock(&mdsc->mutex);
 		mutex_unlock(&sessions[i]->s_mutex);
+		mutex_lock(&mdsc->mutex);
+		__wake_requests(mdsc, &sessions[i]->s_waiting);
+		mutex_unlock(&mdsc->mutex);
 
 		wake_up_all(&mdsc->session_close_wq);
 

---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261210-b4-ceph-capfix-session-close-392701da5cb7

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

