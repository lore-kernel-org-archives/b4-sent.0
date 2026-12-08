From: Xiubo Li <xiubo.li@clyso.com>
Date: Tue, 08 Dec 2026 09:29:01 +0100
Subject: [PATCH v2 1/4] ceph: don't let an older cap message lower 'wanted'
 after a newer one
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ceph-drop-stale-wanted-v2-1-b18e1efea946@clyso.com>
References: <20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com>
In-Reply-To: <20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796718549; l=5478;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=TRUaLlWDw7uQXitD9igvRHGNN+NHb1MBjBq+QkVG/Y4=;
 b=6oUWi+1BGjDJqBFxefUN9gi1UlzS7IGWfS17bOA5uGc+jgFCE9UoVbI+XGm3CGwO/Tqu2NDdX
 YTv91yqFs20BiveekA2/rqVay2uZD4ay08v6OL/SYYcpEEKt8222GIB
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__prep_cap() records the 'wanted' mask of a cap message in
cap->mds_wanted under i_ceph_lock, but __send_cap() queues the message
after the lock is dropped.  Since commit 6a92b08fdad2 ("ceph: don't take
s_mutex or snap_rwsem in ceph_check_caps"), nothing keeps the messages
of one cap in the order they were prepared.  The MDS takes the 'wanted'
of the last message whose issue_seq matches, and neither cap grants nor
revokes change the issue_seq, so an older message that lowers 'wanted'
can override a newer one that raised it.

This happens when the delayed check of a closed file prepares the
message that drops Fw from 'wanted' and a reopen for write, or the
response to a revoke, queues its message first.  The MDS then has no
Fw in our 'wanted' and stops issuing it, while we think it knows we
want it, so the write waits until a later revoke makes us resend
'wanted'.  With a delay injected before the older message is queued,
the MDS log shows

  wanted pFscr -> pAsxXsxFxwb     (reopen for write)
  wanted pAsxXsxFxwb -> -         (older close update)

and "dump inode" shows no 'wanted' for a client that has the file open
for write.

Queue the cap messages of an inode one at a time, and send the
'wanted' recorded by the latest __prep_cap() for that cap, so the last
message queued always carries it.  A message that nothing races with
sends the same mask as before.  Only 'wanted' needs this: the MDS
checks the other fields against its own seq and revoke history.

__send_cap() can now wait for another sender, so take a reference to
the session in __prep_cap() and drop it in __send_cap(): the flush
paths do not hold one of their own.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261207134752.1539059-1-amarkuze@redhat.com/
Fixes: 6a92b08fdad2 ("ceph: don't take s_mutex or snap_rwsem in ceph_check_caps")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c  | 33 ++++++++++++++++++++++++++++++++-
 fs/ceph/super.h |  1 +
 2 files changed, 33 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index cc8748f7e0bd..3211d2785b1e 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -1589,7 +1589,8 @@ static void __prep_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci,
 	if ((ci->i_ceph_flags & CEPH_I_FLUSH_FORCE) != 0 && !__ceph_is_any_revoking(ci))
 		clear_bit(CEPH_I_FLUSH_FORCE_BIT, &ci->i_ceph_flags);
 
-	arg->session = cap->session;
+	/* __send_cap() may wait for another sender; put in __send_cap() */
+	arg->session = ceph_get_mds_session(cap->session);
 	arg->ino = ceph_vino(inode).ino;
 	arg->cid = cap->cap_id;
 	arg->follows = flushing ? ci->i_head_snapc->seq : 0;
@@ -1688,6 +1689,7 @@ static inline int cap_msg_size(struct cap_msg_args *arg)
  */
 static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 {
+	struct ceph_cap *cap;
 	struct ceph_msg *msg;
 	struct inode *inode = &ci->netfs.inode;
 	struct ceph_client *cl = ceph_inode_to_client(inode);
@@ -1705,11 +1707,40 @@ static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 		spin_unlock(&ci->i_ceph_lock);
 		ceph_buffer_put(arg->old_xattr_buf);
 		ceph_buffer_put(arg->xattr_buf);
+		ceph_put_mds_session(arg->session);
 		return;
 	}
 
+	/*
+	 * __prep_cap() records the 'wanted' mask it sends in mds_wanted
+	 * under i_ceph_lock, but the message is queued after the lock is
+	 * dropped.  Another task can prepare and queue a newer message for
+	 * this cap in between, e.g. a reopen asking for Fw or the response
+	 * to a revoke, and the MDS takes the 'wanted' of the last message
+	 * whose issue_seq matches.  An older message lowering 'wanted' would
+	 * then override the newer one, the MDS stops issuing the caps we
+	 * wait for, and we think it knows we want them.
+	 *
+	 * Queue the cap messages of an inode one at a time and send the
+	 * 'wanted' of the latest __prep_cap(), so the last message queued
+	 * always carries it.  If the cap is gone, send what was prepared,
+	 * as before.  Only 'wanted' needs this: the MDS checks the other
+	 * fields against its own seq and revoke history.  Nothing that can
+	 * wait for a cap message may be called with the bit held.
+	 */
+	wait_on_bit_lock(&ci->i_ceph_flags, CEPH_I_SENDING_CAPS_BIT,
+			 TASK_UNINTERRUPTIBLE);
+	spin_lock(&ci->i_ceph_lock);
+	cap = __get_cap_for_mds(ci, arg->session->s_mds);
+	if (cap && cap->cap_id == arg->cid)
+		arg->wanted = cap->mds_wanted;
+	spin_unlock(&ci->i_ceph_lock);
+
 	encode_cap_msg(msg, arg);
 	ceph_con_send(&arg->session->s_con, msg);
+	clear_and_wake_up_bit(CEPH_I_SENDING_CAPS_BIT, &ci->i_ceph_flags);
+
+	ceph_put_mds_session(arg->session);
 	ceph_buffer_put(arg->old_xattr_buf);
 	ceph_buffer_put(arg->xattr_buf);
 	if (arg->wake)
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index 978dd7be1778..746ade69bfb1 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -771,6 +771,7 @@ static inline u64 ceph_get_truncate_pagecache_size(const struct ceph_inode_info
 					      * the deferred work completes
 					      */
 #define CEPH_I_EVICT_ON_FINAL_IPUT_BIT	(16) /* evict at the final iput() */
+#define CEPH_I_SENDING_CAPS_BIT		(17) /* queueing a cap message */
 
 #define CEPH_I_DIR_ORDERED		(1 << CEPH_I_DIR_ORDERED_BIT)
 #define CEPH_I_FLUSH			(1 << CEPH_I_FLUSH_BIT)

-- 
2.53.0

