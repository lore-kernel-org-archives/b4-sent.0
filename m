From: Xiubo Li <xiubo.li@clyso.com>
Date: Tue, 08 Dec 2026 09:29:02 +0100
Subject: [PATCH v2 2/4] ceph: send a cap message again after failing to
 allocate one
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ceph-drop-stale-wanted-v2-2-b18e1efea946@clyso.com>
References: <20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com>
In-Reply-To: <20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796718549; l=3520;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=o3W5vh2dQh8CBClEBcD1HdcfZl5iAzxnHHSgYXzT4lQ=;
 b=7Bafs09ZxnAuLWamy8lVkz0qAngFsJsQWQUkkW1QQa1j4ye/RUosl/fB/T/foZJP7WWwotAlK
 e9yowC2LeyVA77fYHrZHKl8tqM8rzjm1K8QprXX6EFy6/GK2v8wggfh
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When __send_cap() fails to allocate the message, it only requeues the
inode for a later check.  But __prep_cap() has already recorded the new
'wanted' in mds_wanted and dropped the released caps from issued and
implemented, so that check sees nothing left to tell the MDS and sends
nothing.  The MDS keeps the old 'wanted' and the released caps, and a
revoke may never be acknowledged.  The requeued check also runs only
caps_wanted_delay_max seconds later.

Set CEPH_I_FLUSH_FORCE and requeue the inode at the front of the
delayed list, so the next run of the delayed work sends a cap message
with the current state, as it does after a deferred revoke response.
It reports the caps still in use as implemented, so it does not
acknowledge a revoke too early.

A flush whose message could not be allocated is still not resent: the
ack of a later flush covers it, or a reconnect resends it, as before.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261207134752.1539059-1-amarkuze@redhat.com/
Fixes: a8599bd821d0 ("ceph: capability management")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c  | 13 ++++++++++++-
 fs/ceph/super.h |  7 ++++---
 2 files changed, 16 insertions(+), 4 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 3211d2785b1e..2879f8d12c9f 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -1702,8 +1702,19 @@ static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 			      " flushing %s tid %llu, requeuing cap.\n",
 			      ceph_vinop(inode), ceph_cap_string(arg->dirty),
 			      arg->flush_tid);
+		/*
+		 * __prep_cap() has already recorded the new 'wanted' and
+		 * dropped the caps it was releasing, so a plain recheck
+		 * would find nothing to send.  Force the next check to
+		 * send a cap message, and run it soon.  Like the response
+		 * to a deferred revoke, it reports the caps still in use
+		 * as implemented, so it does not acknowledge a revoke
+		 * too early.  A lost flush is not resent: a later flush
+		 * acknowledges it, or a reconnect resends it.
+		 */
 		spin_lock(&ci->i_ceph_lock);
-		__cap_delay_requeue(arg->session->s_mdsc, ci);
+		set_bit(CEPH_I_FLUSH_FORCE_BIT, &ci->i_ceph_flags);
+		__cap_delay_requeue_front(arg->session->s_mdsc, ci);
 		spin_unlock(&ci->i_ceph_lock);
 		ceph_buffer_put(arg->old_xattr_buf);
 		ceph_buffer_put(arg->xattr_buf);
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index 746ade69bfb1..3dc464f8f6c0 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -766,9 +766,10 @@ static inline u64 ceph_get_truncate_pagecache_size(const struct ceph_inode_info
 #define CEPH_I_ASYNC_CREATE_BIT		(12) /* async create in flight for this */
 #define CEPH_I_SHUTDOWN_BIT		(13) /* inode is no longer usable */
 #define CEPH_I_ASYNC_CHECK_CAPS_BIT	(14) /* check caps after async creating finishes */
-#define CEPH_I_FLUSH_FORCE_BIT		(15) /* a revoke's response was deferred;
-					      * force a cap message to the MDS once
-					      * the deferred work completes
+#define CEPH_I_FLUSH_FORCE_BIT		(15) /* a revoke's response was deferred,
+					      * or a cap message could not be
+					      * allocated; force a cap message to
+					      * the MDS at the next check
 					      */
 #define CEPH_I_EVICT_ON_FINAL_IPUT_BIT	(16) /* evict at the final iput() */
 #define CEPH_I_SENDING_CAPS_BIT		(17) /* queueing a cap message */

-- 
2.53.0

