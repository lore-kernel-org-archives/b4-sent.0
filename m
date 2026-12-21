From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 09:16:19 +0100
Subject: [PATCH v4 1/5] ceph: don't let an older cap message lower 'wanted'
 after a newer one
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-drop-stale-wanted-v4-1-da53084d958a@clyso.com>
References: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
In-Reply-To: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797841116; l=6679;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=/SyezEIctwN/sYEvq/CzH2bEzz59K1WE9jAteyL3HAE=;
 b=H1VYxxnTpjtG+p1HTgod1Gre7TWRbQCEFXIg7wvO9LWiMZyi23z+cHXly1MMRYoAw1vm93O67
 wtk6zdR6lHfBodPvlefHdhTEs+gvdALcacoW8/voOx2pmyC+sEWlH3Q
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__prep_cap() records the 'wanted' of a cap message in cap->mds_wanted
under i_ceph_lock, but __send_cap() queues the message after dropping
the lock, and since commit 6a92b08fdad2 ("ceph: don't take s_mutex or
snap_rwsem in ceph_check_caps") nothing keeps the messages of a cap in
order.  Grants and revokes do not change the issue_seq the MDS matches,
so an older message can override the 'wanted' of a newer one.

For example, the delayed check of a closed file prepares the message
that drops Fw from 'wanted', and a reopen for write queues its message
first.  The MDS then stops issuing Fw while we think it knows we want
it, and the write waits for a later revoke.  With a delay injected
before the older message is queued, the MDS log shows

  wanted pFscr -> pAsxXsxFxwb     (reopen for write)
  wanted pAsxXsxFxwb -> -         (older close update)

Queue the cap messages of an inode in the order they were prepared:
__prep_cap() hands out a ticket under i_ceph_lock, and __send_cap()
waits, after allocating the message, until the one prepared before it
has been queued or has failed.  Callers call __send_cap() right after
dropping i_ceph_lock and must not wait for a cap message in between.

As __send_cap() can now wait, __prep_cap() takes a reference to the
session (refcount_inc(): a session with caps is registered) and
__send_cap() drops it.  Waiters on i_cap_wq are also woken when the
message could not be allocated.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261207134752.1539059-1-amarkuze@redhat.com/
Fixes: 6a92b08fdad2 ("ceph: don't take s_mutex or snap_rwsem in ceph_check_caps")
Cc: stable@vger.kernel.org # 6.13.x
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c  | 46 +++++++++++++++++++++++++++++++++++++++-------
 fs/ceph/inode.c |  2 ++
 fs/ceph/super.h |  9 +++++++++
 3 files changed, 50 insertions(+), 7 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 83d98c6d27d5..4849af5682d5 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -1395,6 +1395,7 @@ struct cap_msg_args {
 	bool			inline_data;
 	bool			wake;
 	bool			encrypted;
+	u32			send_seq;	/* see __send_cap() */
 	u32			fscrypt_auth_len;
 	u8			fscrypt_auth[sizeof(struct ceph_fscrypt_auth)]; // for context
 };
@@ -1597,6 +1598,16 @@ static void __prep_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci,
 	if ((ci->i_ceph_flags & CEPH_I_FLUSH_FORCE) != 0 && !__ceph_is_any_revoking(ci))
 		clear_bit(CEPH_I_FLUSH_FORCE_BIT, &ci->i_ceph_flags);
 
+	/*
+	 * __send_cap() queues the messages of the inode in this order, so
+	 * the caller must call it next, before it prepares another one.
+	 */
+	arg->send_seq = ++ci->i_cap_send_next;
+	/*
+	 * __send_cap() may wait for another sender; put in __send_cap().
+	 * A session that has caps is registered, so it holds a reference.
+	 */
+	refcount_inc(&cap->session->s_ref);
 	arg->session = cap->session;
 	arg->ino = ceph_vino(inode).ino;
 	arg->cid = cap->cap_id;
@@ -1690,9 +1701,10 @@ static inline int cap_msg_size(struct cap_msg_args *arg)
 #endif /* CONFIG_FS_ENCRYPTION */
 
 /*
- * Send a cap msg on the given inode.
+ * Send a cap msg on the given inode, prepared by __prep_cap().
  *
- * Caller should hold snap_rwsem (read), s_mutex.
+ * Called right after dropping i_ceph_lock; waits until the cap
+ * messages of the inode prepared before this one are queued.
  */
 static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 {
@@ -1702,6 +1714,24 @@ static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 
 	msg = ceph_msg_new(CEPH_MSG_CLIENT_CAPS, cap_msg_size(arg), GFP_NOFS,
 			   false);
+
+	/*
+	 * Queue the cap messages of an inode in the order __prep_cap()
+	 * prepared them, and only after the older ones are queued or have
+	 * failed.  __prep_cap() records the 'wanted' it sends in
+	 * mds_wanted, and the MDS takes the 'wanted' of the last message
+	 * whose issue_seq matches: an older message lowering 'wanted' must
+	 * not be queued after a newer one that raised it, e.g. a reopen
+	 * asking for Fw or the response to a revoke, as the MDS would stop
+	 * issuing the caps we wait for while we think it knows we want
+	 * them.  Hence the order holds from the preparing, under
+	 * i_ceph_lock, and not only from the allocation of the message,
+	 * which can take long.  Nothing that waits for a cap message may
+	 * be done between __prep_cap() and here.
+	 */
+	wait_var_event(&ci->i_cap_send_done,
+		       READ_ONCE(ci->i_cap_send_done) == arg->send_seq - 1);
+
 	if (!msg) {
 		pr_err_client(cl,
 			      "error allocating cap msg: ino (%llx.%llx)"
@@ -1711,15 +1741,17 @@ static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 		spin_lock(&ci->i_ceph_lock);
 		__cap_delay_requeue(arg->session->s_mdsc, ci);
 		spin_unlock(&ci->i_ceph_lock);
-		ceph_buffer_put(arg->old_xattr_buf);
-		ceph_buffer_put(arg->xattr_buf);
-		return;
+	} else {
+		encode_cap_msg(msg, arg);
+		ceph_con_send(&arg->session->s_con, msg);
 	}
+	/* the next message of the inode may go now */
+	store_release_wake_up(&ci->i_cap_send_done, arg->send_seq);
 
-	encode_cap_msg(msg, arg);
-	ceph_con_send(&arg->session->s_con, msg);
+	ceph_put_mds_session(arg->session);
 	ceph_buffer_put(arg->old_xattr_buf);
 	ceph_buffer_put(arg->xattr_buf);
+	/* __prep_cap() has changed the caps, sent or not */
 	if (arg->wake)
 		wake_up_all(&ci->i_cap_wq);
 }
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index ab5d556dc3f8..d5e495be223c 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -687,6 +687,8 @@ struct inode *ceph_alloc_inode(struct super_block *sb)
 	ci->i_head_snapc = NULL;
 	ci->i_snap_caps = 0;
 	ci->i_last_cap_flush_ack = 0;
+	ci->i_cap_send_next = 0;
+	ci->i_cap_send_done = 0;
 
 	ci->i_last_rd = ci->i_last_wr = jiffies - 3600 * HZ;
 	for (i = 0; i < CEPH_FILE_MODE_BITS; i++)
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index ea6f0af6c86b..411939ae6ad2 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -488,6 +488,15 @@ struct ceph_inode_info {
 	 */
 	u64 i_last_cap_flush_ack;
 
+	/*
+	 * Cap messages of the inode are queued in the order __prep_cap()
+	 * prepared them (see __send_cap()): the ticket of the last one
+	 * prepared, under i_ceph_lock, and of the last one queued or
+	 * given up.
+	 */
+	u32 i_cap_send_next;
+	u32 i_cap_send_done;
+
 	unsigned long i_last_rd;
 	unsigned long i_last_wr;
 	int i_nr_by_mode[CEPH_FILE_MODE_BITS];  /* open file counts */

-- 
2.53.0

