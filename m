From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:36 +0100
Subject: [PATCH 07/11] ceph: check the issued caps without i_ceph_lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-7-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=14133;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=GMCd3pWdiBcJv/ptXBqZ9hx6eDiM08JSPVx1pMulIzM=;
 b=sxxgw4Kzb5Yjt+jAcuNnbEfuBhZYcxAXstQJ9+O+mQFA/4/bH8BVfCB7y38kSZKbUQ0vRDqJa
 MsJSq63nza+BrhIF89a5o+LYdtdCDjjVACfHPZl50blZaGxPbNFWM/z
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A stat, and the permission check of each directory of a path, take
i_ceph_lock only to see that we hold the caps for it.  For the
directories at the top of a tree that is one lock for all threads.

Publish the issued caps, the generation and the session of the auth cap
in the inode, under a seqcount, and check these first.  If they do not
cover what is asked for, or are stale, take the lock and look at all the
caps as before.

__ceph_publish_auth_cap() is called wherever i_auth_cap, or the issued
bits, the generation or the session of a cap change, before i_ceph_lock
is dropped, so before we tell the MDS that a cap is gone.  A check that
still sees the old state is like one that took the lock just before the
change: the callers look at the attributes without the lock anyway.

New caps are published after the attributes that came with them.
ceph_add_cap() leaves it to its callers for that: on an IMPORT,
handle_cap_grant() sets the attributes only after the cap was added, and
nothing is published until then.

The session is not referenced but freed after a grace period, and the
check compares s_cap_gen and s_cap_ttl like __cap_is_valid().  Move
s_cap_lock off their cache line.  One check in 256 still takes the lock,
for __touch_cap().

ceph_is_any_caps() only returns if there is any cap at the moment, for
which the lock does not help.  Drop it.

struct ceph_inode_info grows from 1440 to 1464 bytes.

28 threads, latency in us, median of 5 runs, release kernel, cluster of
three OSDs and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
stat         before    842   33.8  49.2  51.2  55.8  67.6   99.3    324
             after    1224   25.9  31.5  32.8  35.8  38.9   78.8    299
stat, deep   before    812   34.8  49.2  52.2  58.4  70.7   95.2    472
             after    1128   25.6  33.8  36.9  44.0  54.3   77.8   1018
fstat        before   2531   14.3  16.6  17.7  20.0  22.8   43.5    468
             after   19311   1.18  2.27  2.72  3.74  6.91   8.70    439

"stat" is of one file per thread, each in its own directory below a
common one, "deep" of files in one directory five levels down, "fstat" of
one file for all threads.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 112 ++++++++++++++++++++++++++++++++++++++++++++-------
 fs/ceph/inode.c      |   5 +++
 fs/ceph/mds_client.c |   8 +++-
 fs/ceph/mds_client.h |   8 +++-
 fs/ceph/super.h      |  12 ++++++
 5 files changed, 127 insertions(+), 18 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 634c2a3e2ebc..c63f6689f38a 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -731,7 +731,9 @@ void change_auth_cap_ses(struct ceph_inode_info *ci,
 /*
  * Add a capability under the given MDS session.
  *
- * Caller should hold session snap_rwsem (read) and ci->i_ceph_lock
+ * Caller should hold session snap_rwsem (read) and ci->i_ceph_lock, and has
+ * to call __ceph_publish_auth_cap() once the inode has the attributes that
+ * came with the cap.
  *
  * @fmode is the open file mode, if we are opening a file, otherwise
  * it is < 0.  (This is so we can atomically add the cap and add an
@@ -1066,11 +1068,85 @@ int __ceph_caps_issued_mask_metric(struct ceph_inode_info *ci, int mask,
 	return r;
 }
 
+static void __set_published_auth_cap(struct ceph_inode_info *ci,
+				     struct ceph_mds_session *session,
+				     int issued, u32 gen)
+{
+	lockdep_assert_held(&ci->i_ceph_lock);
+
+	if (ci->i_auth_session == session && ci->i_auth_issued == issued &&
+	    ci->i_auth_gen == gen)
+		return;
+
+	write_seqcount_begin(&ci->i_auth_seq);
+	WRITE_ONCE(ci->i_auth_session, session);
+	WRITE_ONCE(ci->i_auth_issued, issued);
+	WRITE_ONCE(ci->i_auth_gen, gen);
+	write_seqcount_end(&ci->i_auth_seq);
+}
+
+/*
+ * Publish the state of the auth cap for ceph_caps_issued_mask_fast().
+ *
+ * To be called before i_ceph_lock is dropped by everybody who changed
+ * i_auth_cap, or issued, cap_gen or session of a cap.  If caps are given
+ * back, that is also before the message that tells the MDS so.
+ */
+void __ceph_publish_auth_cap(struct ceph_inode_info *ci)
+{
+	struct ceph_cap *cap = ci->i_auth_cap;
+	struct ceph_mds_session *session = cap ? cap->session : NULL;
+	int issued = cap ? cap->issued : 0;
+	u32 gen = cap ? cap->cap_gen : 0;
+
+	__set_published_auth_cap(ci, session, issued, gen);
+}
+
+/*
+ * Check without i_ceph_lock if the auth cap alone covers mask.
+ *
+ * True means that __ceph_caps_issued_mask() would have said so as well.
+ * False means nothing: the caller has to ask that one.
+ */
+bool ceph_caps_issued_mask_fast(struct ceph_inode_info *ci, int mask)
+{
+	struct ceph_mds_session *session;
+	unsigned int seq;
+	bool ret = false;
+
+	/* have __touch_cap() move the cap in the LRU now and then */
+	if (this_cpu_read(ceph_touch_skip) == U8_MAX)
+		return false;
+
+	rcu_read_lock();
+	seq = read_seqcount_begin(&ci->i_auth_seq);
+	session = READ_ONCE(ci->i_auth_session);
+	if (session && (READ_ONCE(ci->i_auth_issued) & mask) == mask) {
+		u32 gen = READ_ONCE(ci->i_auth_gen);
+
+		/* the session is not freed before rcu_read_unlock() */
+		if (!read_seqcount_retry(&ci->i_auth_seq, seq))
+			ret = gen >= atomic_read(&session->s_cap_gen) &&
+			      time_before(jiffies,
+					  READ_ONCE(session->s_cap_ttl));
+	}
+	rcu_read_unlock();
+
+	if (ret)
+		this_cpu_inc(ceph_touch_skip);
+	return ret;
+}
+
 int ceph_caps_issued_mask_metric(struct ceph_inode_info *ci, int mask,
 				 int touch)
 {
 	int r;
 
+	if (ceph_caps_issued_mask_fast(ci, mask)) {
+		ceph_update_cap_hit(&ceph_inode_to_fs_client(&ci->netfs.inode)->mdsc->metric);
+		return 1;
+	}
+
 	spin_lock(&ci->i_ceph_lock);
 	r = __ceph_caps_issued_mask_metric(ci, mask, touch);
 	spin_unlock(&ci->i_ceph_lock);
@@ -1081,11 +1157,13 @@ int ceph_caps_issued_mask_metric(struct ceph_inode_info *ci, int mask,
 bool ceph_caps_issued_mask_hit(struct ceph_inode_info *ci, int mask)
 {
 	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(&ci->netfs.inode);
-	bool hit;
+	bool hit = ceph_caps_issued_mask_fast(ci, mask);
 
-	spin_lock(&ci->i_ceph_lock);
-	hit = __ceph_caps_issued_mask(ci, mask, 1);
-	spin_unlock(&ci->i_ceph_lock);
+	if (!hit) {
+		spin_lock(&ci->i_ceph_lock);
+		hit = __ceph_caps_issued_mask(ci, mask, 1);
+		spin_unlock(&ci->i_ceph_lock);
+	}
 	if (hit)
 		ceph_update_cap_hit(&fsc->mdsc->metric);
 	return hit;
@@ -1338,14 +1416,8 @@ int __ceph_caps_mds_wanted(struct ceph_inode_info *ci, bool check)
 
 int ceph_is_any_caps(struct inode *inode)
 {
-	struct ceph_inode_info *ci = ceph_inode(inode);
-	int ret;
-
-	spin_lock(&ci->i_ceph_lock);
-	ret = __ceph_is_any_real_caps(ci);
-	spin_unlock(&ci->i_ceph_lock);
-
-	return ret;
+	/* only a snapshot, with or without i_ceph_lock */
+	return !!READ_ONCE(ceph_inode(inode)->i_caps.rb_node);
 }
 
 /*
@@ -1377,8 +1449,10 @@ static void __ceph_remove_cap(struct ceph_inode_info *ci, struct ceph_cap *cap,
 
 	/* remove from inode's cap rbtree, and clear auth cap */
 	rb_erase(&cap->ci_node, &ci->i_caps);
-	if (ci->i_auth_cap == cap)
+	if (ci->i_auth_cap == cap) {
 		ci->i_auth_cap = NULL;
+		__ceph_publish_auth_cap(ci);
+	}
 
 	/* remove from session list */
 	spin_lock(&session->s_cap_lock);
@@ -1649,6 +1723,7 @@ static void __prep_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci,
 	clear_bit(CEPH_I_FLUSH_BIT, &ci->i_ceph_flags);
 
 	cap->issued &= retain;  /* drop bits we don't want */
+	__ceph_publish_auth_cap(ci);
 	/*
 	 * Wake up any waiters on wanted -> needed transition. This is due to
 	 * the weird transition from buffered to sync IO... we need to flush
@@ -4224,6 +4299,7 @@ static void handle_cap_grant(struct inode *inode,
 		wake = true;
 	}
 	BUG_ON(cap->issued & ~cap->implemented);
+	__ceph_publish_auth_cap(ci);
 
 	/* don't let check_caps skip sending a response to MDS for revoke msgs */
 	if (le32_to_cpu(grant->op) == CEPH_CAP_OP_REVOKE) {
@@ -4643,6 +4719,7 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 				ci->i_auth_cap = tcap;
 				change_auth_cap_ses(ci, tcap->session);
 			}
+			__ceph_publish_auth_cap(ci);
 		}
 		ceph_remove_cap(mdsc, cap, ci, false);
 		goto out_unlock;
@@ -4652,6 +4729,7 @@ static void handle_cap_export(struct inode *inode, struct ceph_mds_caps *ex,
 		tcap = new_cap;
 		ceph_add_cap(inode, tsession, t_cap_id, issued, 0,
 			     t_issue_seq - 1, t_mseq, (u64)-1, flag, &new_cap);
+		__ceph_publish_auth_cap(ci);
 
 		if (!list_empty(&ci->i_cap_flush_list) &&
 		    ci->i_auth_cap == tcap) {
@@ -4808,6 +4886,11 @@ static void handle_cap_import(struct ceph_mds_client *mdsc,
 
 	ceph_add_cap(inode, session, cap_id, caps, wanted, seq, mseq,
 		     realmino, CEPH_CAP_FLAG_AUTH, &new_cap);
+	/*
+	 * The inode does not have the attributes that came with these caps
+	 * yet.  handle_cap_grant() sets them, and then publishes the caps.
+	 */
+	__set_published_auth_cap(ci, NULL, 0, 0);
 
 	ocap = peer >= 0 ? __get_cap_for_mds(ci, peer) : NULL;
 	if (ocap && ocap->cap_id == p_cap_id) {
@@ -5561,6 +5644,7 @@ int ceph_encode_inode_release(void **p, struct inode *inode,
 
 				cap->issued &= ~drop;
 				cap->implemented &= ~drop;
+				__ceph_publish_auth_cap(ci);
 				cap->mds_wanted = wanted;
 				if (cap == ci->i_auth_cap &&
 				    !(wanted & CEPH_CAP_ANY_FILE_WR))
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index 4f6592659dfe..c15612eef2c4 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -673,6 +673,10 @@ struct inode *ceph_alloc_inode(struct super_block *sb)
 
 	ci->i_caps = RB_ROOT;
 	ci->i_auth_cap = NULL;
+	seqcount_spinlock_init(&ci->i_auth_seq, &ci->i_ceph_lock);
+	ci->i_auth_issued = 0;
+	ci->i_auth_gen = 0;
+	ci->i_auth_session = NULL;
 	ci->i_dirty_caps = 0;
 	ci->i_flushing_caps = 0;
 	INIT_LIST_HEAD(&ci->i_dirty_item);
@@ -1433,6 +1437,7 @@ int ceph_fill_inode(struct inode *inode, struct folio *locked_folio,
 					atomic64_read(&ci->i_ordered_count));
 			}
 
+			__ceph_publish_auth_cap(ci);
 			wake = true;
 		} else {
 			doutc(cl, " %p got snap_caps %s\n", inode,
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 48a73ec97446..6b9af9f29e7a 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -1067,7 +1067,7 @@ void ceph_put_mds_session(struct ceph_mds_session *s)
 			ceph_auth_destroy_authorizer(s->s_auth.authorizer);
 		WARN_ON(mutex_is_locked(&s->s_mutex));
 		xa_destroy(&s->s_delegated_inos);
-		kfree(s);
+		kfree_rcu(s, s_rcu);	/* i_auth_session */
 	}
 }
 
@@ -2138,8 +2138,10 @@ static int wake_up_session_cb(struct inode *inode, int mds, void *arg)
 		spin_lock(&ci->i_ceph_lock);
 		cap = __get_cap_for_mds(ci, mds);
 		/* mds did not re-issue stale cap */
-		if (cap && cap->cap_gen < atomic_read(&cap->session->s_cap_gen))
+		if (cap && cap->cap_gen < atomic_read(&cap->session->s_cap_gen)) {
 			cap->issued = cap->implemented = CEPH_CAP_PIN;
+			__ceph_publish_auth_cap(ci);
+		}
 		/*
 		 * A revocation that ceph_check_caps() put off while the cap
 		 * was stale (its cache was not invalidated then) is not
@@ -3921,6 +3923,7 @@ static void __do_request(struct ceph_mds_client *mdsc,
 			spin_unlock(&session->s_cap_lock);
 
 			change_auth_cap_ses(ci, session);
+			__ceph_publish_auth_cap(ci);
 		}
 		spin_unlock(&ci->i_ceph_lock);
 	}
@@ -5139,6 +5142,7 @@ static int reconnect_caps_cb(struct inode *inode, int mds, void *arg)
 		}
 		cap->issued &= ~CEPH_CAP_ANY_DIR_OPS;
 	}
+	__ceph_publish_auth_cap(ci);
 
 	if (recon_state->msg_version >= 2) {
 		rec.v2.cap_id = cpu_to_le64(cap->cap_id);
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ee9ed23246b6..feea9376a034 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -276,8 +276,11 @@ struct ceph_mds_session {
 	atomic_t          s_cap_gen;  /* inc each time we get mds stale msg */
 	unsigned long     s_cap_ttl;  /* when session caps expire. protected by s_mutex */
 
-	/* protected by s_cap_lock */
-	spinlock_t        s_cap_lock;
+	/*
+	 * Protected by s_cap_lock.  On another line than s_cap_gen and
+	 * s_cap_ttl, which every check of a cap reads.
+	 */
+	spinlock_t        s_cap_lock ____cacheline_aligned_in_smp;
 	refcount_t        s_ref;
 	struct list_head  s_caps;     /* all caps issued by this session */
 	struct ceph_cap  *s_cap_iterator;
@@ -301,6 +304,7 @@ struct ceph_mds_session {
 	struct list_head  s_unsafe;   /* unsafe requests */
 	struct xarray	  s_delegated_inos;
 	atomic_t	  s_num_deleg_inos;
+	struct rcu_head	  s_rcu;
 };
 
 /*
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index 266dadaa200e..abffa1caf799 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -455,6 +455,16 @@ struct ceph_inode_info {
 	 * s_mutex. */
 	struct rb_root i_caps;           /* cap list */
 	struct ceph_cap *i_auth_cap;     /* authoritative cap, if any */
+
+	/*
+	 * What ceph_caps_issued_mask_fast() needs to know of i_auth_cap.
+	 * Changed by __ceph_publish_auth_cap() under i_ceph_lock.
+	 */
+	seqcount_spinlock_t i_auth_seq;
+	int i_auth_issued;
+	u32 i_auth_gen;
+	struct ceph_mds_session *i_auth_session;	/* RCU, no reference */
+
 	unsigned i_dirty_caps, i_flushing_caps;     /* mask of dirtied fields */
 
 	/*
@@ -907,6 +917,8 @@ struct ceph_file_info;
 extern void ceph_stride_readahead(struct file *filp, struct ceph_file_info *fi,
 				  loff_t pos, size_t len);
 extern int __ceph_caps_issued_mask(struct ceph_inode_info *ci, int mask, int t);
+bool ceph_caps_issued_mask_fast(struct ceph_inode_info *ci, int mask);
+void __ceph_publish_auth_cap(struct ceph_inode_info *ci);
 extern int __ceph_caps_issued_mask_metric(struct ceph_inode_info *ci, int mask,
 					  int t);
 extern int __ceph_caps_issued_other(struct ceph_inode_info *ci,

-- 
2.53.0

