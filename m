From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 16 Dec 2026 02:58:05 +0100
Subject: [PATCH v3 2/4] ceph: send a cap message again after failing to
 allocate one
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-ceph-drop-stale-wanted-v3-2-326f3996b5af@clyso.com>
References: <20261216-ceph-drop-stale-wanted-v3-0-326f3996b5af@clyso.com>
In-Reply-To: <20261216-ceph-drop-stale-wanted-v3-0-326f3996b5af@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797386296; l=27483;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=n1uRnj+4PSmfLl/8OaxfYiiE4yPLL4LRJbV2QsFiVVY=;
 b=UmzK/Ljm6RIGxeGsbQVnGSB6iF7HXxL4QX+aZVs5wBfTk84rMr4kwxYkmNbXYFocea367GsQ1
 Sl3oR0BNvySD6WRImjylo4O6s3RThtBhEj9SvmkywC5HjWkcSOR8/cZ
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

Mark the cap whose message was lost, and have ceph_check_caps() send a
cap message for a marked cap whatever else it finds.  Any message
prepared for the cap carries its current state and clears the mark.
That message reports the caps still in use as implemented, so it does
not acknowledge a revoke too early.  The mark is kept in the cap and
not in the inode: an inode can have caps from several MDSs, and a
message sent to one of them says nothing to the others.

Queue the inode on a list of its own, cap_delay_retry_list, which the
delayed work moves to the head of cap_delay_list when its next run
starts.  The run that failed to allocate the message then goes on with
the other inodes, and an inode whose message cannot be allocated is
checked once per run and not again and again in the same one.
__cap_delay_requeue() and __cap_delay_requeue_idle() leave the inode
where it is while one of its caps is marked.  CEPH_I_FLUSH alone would
not keep it there: a message for any other cap of the inode clears it,
and a later write would then push the check back by
caps_wanted_delay_max seconds.  An inode that was queued meanwhile on
cap_unlink_delay_list is left there: the unlink work checks it right
away and sends the message.  On any other list it would be checked no
sooner, and CEPH_I_FLUSH alone does not say where it is: a check that
finds nothing to send leaves the flag set.

So a file closed while its inode waits for the retry is not queued on
cap_idle_delay_list by ceph_put_fmode().  If the retry comes less than
caps_wanted_delay_min after the last read or write, the file still
wants its caps, and ceph_check_caps() would queue the inode again for
caps_wanted_delay_max seconds.  Set CEPH_I_IDLE_CHECK_BIT when
ceph_put_fmode() leaves the inode where it is, and have
ceph_check_caps() queue such an inode on cap_idle_delay_list instead,
for when its last read or write is caps_wanted_delay_min old, as
ceph_put_fmode() would have done, so that the MDS still learns early
that the file no longer wants its caps.  Set the flag as well when the
inode is moved to cap_delay_retry_list from cap_idle_delay_list, where
ceph_put_fmode() queued it because the file was closed before the
failure was handled.  As such an inode can expire earlier than the
inodes queued after its close, cap_idle_delay_list is now kept in
expiry order.  The flag is cleared when the file is opened again, when
a check of the inode, queued nowhere else, finds that the file no
longer wants its caps, or when the inode loses its last cap.  Other
checks queue the inode as before.

If the cap was removed while the message was being allocated, or
replaced by a new one from the same MDS, there is nothing left to send,
and the inode is not queued: with no cap, nothing would take it off the
list again.

The error is now printed rate limited, as it repeats with every retry.

If the lost message carried a flush, the message sent again must not go
without it: the MDS takes the caps that a cap message reports, in a
FLUSH as in an UPDATE, as the acknowledgment of a revoke.  It would hand
the caps to another client without the dirty metadata, and the flush
would never be acked, so fsync() would wait forever.  So when the cap is
the auth cap, set CEPH_I_KICK_FLUSH too, and the check kicks the flushes
first, as after a reconnect: they go out in order, the lost one
included, and carry the caps.  __kick_flushing_caps() now stops at a cap
flush it could not send, since an ack for a newer flush would make us
take the lost one as acked too, and it walks the list from its head
again after each send: an ack that comes while it has i_ceph_lock
dropped can free the next cap flush, now that a kick can follow flushes
that were sent and not acked yet.  The kicks from a cap check pass the
oldest flush tid, so that the MDS records the flushes they deliver and
acks a flush sent again by a later kick instead of applying it again.
ceph_check_caps() and try_flush_caps() kick at most once, so that they
do not loop while the allocation keeps failing, and look at the caps
again after the kick, as it drops i_ceph_lock.  If a flush is still
unsent after that, they send nothing newer for the auth cap, snap
flushes included: they mark the dirty caps flushing behind it, for the
next kick to send in order, which also takes the inode off s_cap_dirty,
so that a sync does not keep picking it.  ceph_flush_snaps() leaves the
snap flushes to the check that kicks, and queues the inode for one,
except while an async create is in flight, as the kick does nothing
then.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261207134752.1539059-1-amarkuze@redhat.com/
Fixes: a8599bd821d0 ("ceph: capability management")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 320 ++++++++++++++++++++++++++++++++++++++++++++++-----
 fs/ceph/mds_client.c |   2 +
 fs/ceph/mds_client.h |   3 +-
 fs/ceph/super.h      |   5 +
 4 files changed, 298 insertions(+), 32 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 841e23a18bca..369b5e84cef5 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -52,6 +52,23 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 				 struct ceph_inode_info *ci,
 				 u64 oldest_flush_tid);
 
+/*
+ * The oldest flush tid for a kick from a cap check: with it the MDS
+ * records the flushes it applies, and acks a flush that a later kick
+ * sends again instead of applying it again.
+ *
+ * Caller holds i_ceph_lock.
+ */
+static u64 get_oldest_tid(struct ceph_mds_client *mdsc)
+{
+	u64 tid;
+
+	spin_lock(&mdsc->cap_dirty_lock);
+	tid = __get_oldest_flush_tid(mdsc);
+	spin_unlock(&mdsc->cap_dirty_lock);
+	return tid;
+}
+
 /*
  * Generate readable cap strings for debugging output.
  */
@@ -507,10 +524,32 @@ static void __cap_set_timeouts(struct ceph_mds_client *mdsc,
 	      ceph_vinop(inode), ci->i_hold_caps_max - jiffies);
 }
 
+/*
+ * Does a cap of this inode wait for the cap message that could not be
+ * allocated (see __send_cap())?  The inode was then queued on
+ * cap_delay_retry_list for the next run of the delayed work, and is
+ * not to be moved to a later check.
+ *
+ * Caller holds i_ceph_lock
+ */
+static bool __ceph_caps_resend(struct ceph_inode_info *ci)
+{
+	struct rb_node *p;
+
+	for (p = rb_first(&ci->i_caps); p; p = rb_next(p)) {
+		struct ceph_cap *cap = rb_entry(p, struct ceph_cap, ci_node);
+
+		if (cap->resend)
+			return true;
+	}
+	return false;
+}
+
 /*
  * (Re)queue cap at the end of the delayed cap release list.
  *
- * If I_FLUSH is set, leave the inode at the front of the list.
+ * If I_FLUSH is set, leave the inode at the front of the list, and
+ * leave an inode waiting to send a cap message again where it is.
  *
  * Caller holds i_ceph_lock
  *    -> we take mdsc->cap_delay_lock
@@ -526,7 +565,8 @@ static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 	if (!mdsc->stopping) {
 		spin_lock(&mdsc->cap_delay_lock);
 		if (!list_empty(&ci->i_cap_delay_list)) {
-			if (ci->i_ceph_flags & CEPH_I_FLUSH)
+			if ((ci->i_ceph_flags & CEPH_I_FLUSH) ||
+			    __ceph_caps_resend(ci))
 				goto no_change;
 			list_del_init(&ci->i_cap_delay_list);
 		}
@@ -539,23 +579,31 @@ static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 
 /*
  * Queue the inode of a file that was just closed for a cap check
- * caps_wanted_delay_min seconds from now, when __ceph_caps_file_wanted()
- * stops wanting the caps it was opened for.  These inodes go on a list of
- * their own, as cap_delay_list is in caps_wanted_delay_max order.
+ * caps_wanted_delay_min seconds after @since (no earlier than its last
+ * read or write), when __ceph_caps_file_wanted() stops wanting the caps
+ * it was opened for.  These inodes go on a list of their own, as
+ * cap_delay_list is in caps_wanted_delay_max order.
  *
  * Caller holds i_ceph_lock
  *    -> we take mdsc->cap_delay_lock
  */
 static void __cap_delay_requeue_idle(struct ceph_mds_client *mdsc,
-				     struct ceph_inode_info *ci)
+				     struct ceph_inode_info *ci,
+				     unsigned long since)
 {
 	struct inode *inode = &ci->netfs.inode;
 	struct ceph_mount_options *opt = mdsc->fsc->mount_options;
+	struct ceph_inode_info *pos;
 
 	if (mdsc->stopping)
 		return;
 	spin_lock(&mdsc->cap_delay_lock);
 	if (!list_empty(&ci->i_cap_delay_list)) {
+		if (__ceph_caps_resend(ci)) {
+			/* ceph_check_caps() queues it once it has sent that */
+			set_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
+			goto no_change;
+		}
 		if (ci->i_ceph_flags & CEPH_I_FLUSH)
 			goto no_change;
 		list_del_init(&ci->i_cap_delay_list);
@@ -564,11 +612,19 @@ static void __cap_delay_requeue_idle(struct ceph_mds_client *mdsc,
 	 * Round up, so that the check does not come before the last
 	 * read or write is caps_wanted_delay_min seconds old.
 	 */
-	ci->i_hold_caps_max = round_jiffies_up(jiffies +
+	ci->i_hold_caps_max = round_jiffies_up(since +
 					       opt->caps_wanted_delay_min * HZ);
 	doutc(mdsc->fsc->client, "%p %llx.%llx at %lu\n", inode,
 	      ceph_vinop(inode), ci->i_hold_caps_max);
-	list_add_tail(&ci->i_cap_delay_list, &mdsc->cap_idle_delay_list);
+	/*
+	 * Keep the list in expiry order: ceph_check_caps() queues here a
+	 * file closed before the last ones queued (CEPH_I_IDLE_CHECK_BIT).
+	 */
+	list_for_each_entry_reverse(pos, &mdsc->cap_idle_delay_list,
+				    i_cap_delay_list)
+		if (!time_after(pos->i_hold_caps_max, ci->i_hold_caps_max))
+			break;
+	list_add(&ci->i_cap_delay_list, &pos->i_cap_delay_list);
 no_change:
 	spin_unlock(&mdsc->cap_delay_lock);
 }
@@ -592,6 +648,72 @@ static void __cap_delay_requeue_front(struct ceph_mds_client *mdsc,
 	spin_unlock(&mdsc->cap_delay_lock);
 }
 
+/* Caller holds mdsc->cap_delay_lock */
+static bool __cap_delay_on_list(struct list_head *list,
+				struct ceph_inode_info *ci)
+{
+	struct ceph_inode_info *e;
+
+	list_for_each_entry(e, list, i_cap_delay_list)
+		if (e == ci)
+			return true;
+	return false;
+}
+
+/*
+ * Queue an inode whose cap message could not be allocated, so that the
+ * next run of the delayed work checks its caps again, at the head of
+ * cap_delay_list.  It goes on a list of its own until then: on
+ * cap_delay_list the run that failed to send the message would pick the
+ * inode again right away, and again, for as long as the allocation
+ * fails, and keep the other expired inodes waiting.
+ *
+ * The inode stays queued until then: __cap_delay_requeue() and
+ * __cap_delay_requeue_idle() leave it alone while a cap is marked for
+ * resending.  It needs no I_FLUSH for that, and none to be checked at
+ * the next run, as it has already expired.
+ *
+ * Caller holds i_ceph_lock
+ *    -> we take mdsc->cap_delay_lock
+ */
+static void __cap_delay_requeue_retry(struct ceph_mds_client *mdsc,
+				      struct ceph_inode_info *ci)
+{
+	struct inode *inode = &ci->netfs.inode;
+
+	doutc(mdsc->fsc->client, "%p %llx.%llx\n", inode, ceph_vinop(inode));
+	spin_lock(&mdsc->cap_delay_lock);
+	if (!list_empty(&ci->i_cap_delay_list)) {
+		/*
+		 * Queued meanwhile on cap_unlink_delay_list: the unlink
+		 * work checks it right away and sends the message.  On
+		 * any other list, even at the head of cap_delay_list, it
+		 * would not be checked sooner than from the retry list.
+		 */
+		if ((ci->i_ceph_flags & CEPH_I_FLUSH) &&
+		    __cap_delay_on_list(&mdsc->cap_unlink_delay_list, ci))
+			goto out;
+		/*
+		 * Queued meanwhile on cap_idle_delay_list by
+		 * ceph_put_fmode(): have the check queue it there again
+		 * if the file still wants its caps, as for a close that
+		 * comes after the failure.
+		 */
+		if (!__ceph_is_file_opened(ci) &&
+		    __cap_delay_on_list(&mdsc->cap_idle_delay_list, ci))
+			set_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
+		list_del_init(&ci->i_cap_delay_list);
+	}
+	/*
+	 * Already expired, so that it is checked at the next run and does
+	 * not hold up the entries behind it.
+	 */
+	ci->i_hold_caps_max = jiffies;
+	list_add_tail(&ci->i_cap_delay_list, &mdsc->cap_delay_retry_list);
+out:
+	spin_unlock(&mdsc->cap_delay_lock);
+}
+
 /*
  * Cancel delayed work on cap.
  *
@@ -603,6 +725,7 @@ static void __cap_delay_cancel(struct ceph_mds_client *mdsc,
 	struct inode *inode = &ci->netfs.inode;
 
 	doutc(mdsc->fsc->client, "%p %llx.%llx\n", inode, ceph_vinop(inode));
+	clear_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
 	if (list_empty(&ci->i_cap_delay_list))
 		return;
 	spin_lock(&mdsc->cap_delay_lock);
@@ -723,6 +846,7 @@ void ceph_add_cap(struct inode *inode,
 		cap->implemented = 0;
 		cap->mds = mds;
 		cap->mds_wanted = 0;
+		cap->resend = false;
 		cap->mseq = 0;
 
 		cap->ci = ci;
@@ -1593,6 +1717,7 @@ static void __prep_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci,
 						cap->implemented);
 	cap->implemented &= cap->issued | used;
 	cap->mds_wanted = want;
+	cap->resend = false;	/* this message carries the current state */
 
 	if ((ci->i_ceph_flags & CEPH_I_FLUSH_FORCE) != 0 && !__ceph_is_any_revoking(ci))
 		clear_bit(CEPH_I_FLUSH_FORCE_BIT, &ci->i_ceph_flags);
@@ -1705,13 +1830,43 @@ static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 	msg = ceph_msg_new(CEPH_MSG_CLIENT_CAPS, cap_msg_size(arg), GFP_NOFS,
 			   false);
 	if (!msg) {
-		pr_err_client(cl,
-			      "error allocating cap msg: ino (%llx.%llx)"
-			      " flushing %s tid %llu, requeuing cap.\n",
-			      ceph_vinop(inode), ceph_cap_string(arg->dirty),
-			      arg->flush_tid);
+		/* the retry below repeats this for as long as it fails */
+		pr_err_ratelimited_client(cl,
+					  "error allocating cap msg: ino (%llx.%llx) flushing %s tid %llu, requeuing cap.\n",
+					  ceph_vinop(inode),
+					  ceph_cap_string(arg->dirty),
+					  arg->flush_tid);
+		/*
+		 * __prep_cap() has already recorded the new 'wanted' and
+		 * dropped the caps it was releasing, so a plain recheck
+		 * would find nothing to send for this cap.  Mark the cap,
+		 * so that the next check sends a cap message with its
+		 * current state, and have the next run of the delayed work
+		 * do that check, not the one we may be in.  That message
+		 * reports the caps still in use as implemented, so it does
+		 * not acknowledge a revoke too early.  If the cap is gone
+		 * by now, or was replaced by a new one from the same MDS,
+		 * there is nothing left to send, and the inode must not be
+		 * queued: with no cap, nothing would take it off the list
+		 * again.
+		 *
+		 * If the message carried a flush, that check must not send
+		 * a message without it: the MDS would take the caps it
+		 * reports as the acknowledgment of a revoke and hand the
+		 * caps to another client before it has the dirty metadata.
+		 * Have the flushes kicked first, as after a reconnect: they
+		 * go out in order, the lost one included, and carry the
+		 * same caps.
+		 */
 		spin_lock(&ci->i_ceph_lock);
-		__cap_delay_requeue(arg->session->s_mdsc, ci);
+		cap = __get_cap_for_mds(ci, arg->session->s_mds);
+		if (cap && cap->cap_id == arg->cid) {
+			cap->resend = true;
+			if (arg->flush_tid && cap == ci->i_auth_cap)
+				set_bit(CEPH_I_KICK_FLUSH_BIT,
+					&ci->i_ceph_flags);
+			__cap_delay_requeue_retry(arg->session->s_mdsc, ci);
+		}
 		spin_unlock(&ci->i_ceph_lock);
 		ceph_buffer_put(arg->old_xattr_buf);
 		ceph_buffer_put(arg->xattr_buf);
@@ -1964,9 +2119,21 @@ void ceph_flush_snaps(struct ceph_inode_info *ci,
 
 	// make sure flushsnap messages are sent in proper order.
 	if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH)
-		__kick_flushing_caps(mdsc, session, ci, 0);
+		__kick_flushing_caps(mdsc, session, ci,
+				     get_oldest_tid(mdsc));
 
-	__ceph_flush_snaps(ci, session);
+	/*
+	 * A flush could not be sent again (see __send_cap()), or one is
+	 * left for after a reconnect: the cap check that kicks it again
+	 * flushes the snaps after it, so queue the inode for one.  Not so
+	 * while the create is in flight: the kick did nothing, and no
+	 * check may follow the create reply.
+	 */
+	if (!(ci->i_ceph_flags & CEPH_I_KICK_FLUSH) ||
+	    (ci->i_ceph_flags & CEPH_I_ASYNC_CREATE))
+		__ceph_flush_snaps(ci, session);
+	else if (__ceph_is_any_real_caps(ci))
+		__cap_delay_requeue_retry(mdsc, ci);
 out:
 	spin_unlock(&ci->i_ceph_lock);
 
@@ -2234,6 +2401,7 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 	bool queue_invalidate = false;
 	bool tried_invalidate = false;
 	bool queue_writeback = false;
+	bool kicked = false;
 	struct ceph_mds_session *session = NULL;
 
 	spin_lock(&ci->i_ceph_lock);
@@ -2422,6 +2590,12 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 			goto ack;
 		}
 
+		/* its last cap message could not be allocated */
+		if (cap->resend) {
+			doutc(cl, "sending the lost cap message again\n");
+			goto ack;
+		}
+
 		if (cap == ci->i_auth_cap &&
 		    (cap->issued & CEPH_CAP_FILE_WR)) {
 			/* request larger max_size from MDS? */
@@ -2470,8 +2644,28 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 		if (cap == ci->i_auth_cap &&
 		    (ci->i_ceph_flags &
 		     (CEPH_I_KICK_FLUSH | CEPH_I_FLUSH_SNAPS))) {
-			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH)
-				__kick_flushing_caps(mdsc, session, ci, 0);
+			if ((ci->i_ceph_flags & CEPH_I_KICK_FLUSH) && !kicked) {
+				kicked = true;
+				__kick_flushing_caps(mdsc, session, ci,
+						     get_oldest_tid(mdsc));
+				/* it dropped i_ceph_lock: look at the caps again */
+				goto retry;
+			}
+			/*
+			 * Still set after the kick: a flush could not be
+			 * sent again (see __send_cap()), and the next run
+			 * of the delayed work kicks again.  Send nothing
+			 * newer for this cap before it, and queue the dirty
+			 * caps behind it for that kick, which also takes
+			 * the inode off s_cap_dirty.
+			 */
+			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH) {
+				if (ci->i_dirty_caps)
+					__mark_caps_flushing(inode, session, false,
+							     &oldest_flush_tid);
+				mds = cap->mds;
+				continue;
+			}
 			if (ci->i_ceph_flags & CEPH_I_FLUSH_SNAPS)
 				__ceph_flush_snaps(ci, session);
 
@@ -2507,10 +2701,33 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 
 	/* periodically re-calculate caps wanted by open files */
 	if (__ceph_is_any_real_caps(ci) &&
-	    list_empty(&ci->i_cap_delay_list) &&
-	    (file_wanted & ~CEPH_CAP_PIN) &&
-	    !(used & (CEPH_CAP_FILE_RD | CEPH_CAP_ANY_FILE_WR))) {
-		__cap_delay_requeue(mdsc, ci);
+	    list_empty(&ci->i_cap_delay_list)) {
+		/*
+		 * The file was closed while the inode waited for a cap
+		 * message to be sent again (see __send_cap()), and
+		 * ceph_put_fmode() left it queued for that.  If the file
+		 * still wants its caps, because its last read or write is
+		 * not caps_wanted_delay_min old yet, queue it for the
+		 * check when it is, as ceph_put_fmode() would have done,
+		 * not after caps_wanted_delay_max.
+		 */
+		unsigned long last = time_after(ci->i_last_rd, ci->i_last_wr) ?
+				     ci->i_last_rd : ci->i_last_wr;
+
+		if (!(file_wanted & ~CEPH_CAP_PIN)) {
+			clear_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
+		} else if (!(used & (CEPH_CAP_FILE_RD | CEPH_CAP_ANY_FILE_WR))) {
+			/*
+			 * While the caps are in use, keep the flag for the
+			 * check that comes when they no longer are.
+			 */
+			if (test_and_clear_bit(CEPH_I_IDLE_CHECK_BIT,
+					       &ci->i_ceph_flags) &&
+			    !__ceph_is_file_opened(ci))
+				__cap_delay_requeue_idle(mdsc, ci, last);
+			else
+				__cap_delay_requeue(mdsc, ci);
+		}
 	}
 
 	spin_unlock(&ci->i_ceph_lock);
@@ -2531,6 +2748,7 @@ static int try_flush_caps(struct inode *inode, u64 *ptid)
 	struct ceph_inode_info *ci = ceph_inode(inode);
 	int flushing = 0;
 	u64 flush_tid = 0, oldest_flush_tid = 0;
+	bool kicked = false;
 
 	spin_lock(&ci->i_ceph_lock);
 retry_locked:
@@ -2546,8 +2764,26 @@ static int try_flush_caps(struct inode *inode, u64 *ptid)
 
 		if (ci->i_ceph_flags &
 		    (CEPH_I_KICK_FLUSH | CEPH_I_FLUSH_SNAPS)) {
-			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH)
-				__kick_flushing_caps(mdsc, session, ci, 0);
+			if ((ci->i_ceph_flags & CEPH_I_KICK_FLUSH) && !kicked) {
+				kicked = true;
+				__kick_flushing_caps(mdsc, session, ci,
+						     get_oldest_tid(mdsc));
+				/* it dropped i_ceph_lock: look again */
+				goto retry_locked;
+			}
+			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH) {
+				/*
+				 * An older flush could not be sent again
+				 * (see __send_cap()).  Queue this one behind
+				 * it: the kick that sends it sends this one
+				 * too, in order.
+				 */
+				flush_tid = __mark_caps_flushing(inode, session, true,
+								 &oldest_flush_tid);
+				flushing = ci->i_flushing_caps;
+				spin_unlock(&ci->i_ceph_lock);
+				goto out;
+			}
 			if (ci->i_ceph_flags & CEPH_I_FLUSH_SNAPS)
 				__ceph_flush_snaps(ci, session);
 			goto retry_locked;
@@ -2834,8 +3070,6 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 
 	cf = list_first_entry(&ci->i_cap_flush_list, struct ceph_cap_flush, i_list);
 	while (&cf->i_list != &ci->i_cap_flush_list) {
-		struct ceph_cap_flush *next;
-
 		if (cf->tid < first_tid) {
 			cf = list_next_entry(cf, i_list);
 			continue;
@@ -2849,7 +3083,6 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 		}
 
 		first_tid = cf->tid + 1;
-		next = list_next_entry(cf, i_list);
 
 		if (!cf->is_capsnap) {
 			struct cap_msg_args arg;
@@ -2890,7 +3123,20 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 		}
 
 		spin_lock(&ci->i_ceph_lock);
-		cf = next;
+		/*
+		 * The flush could not be sent (see __send_cap()): send no
+		 * newer one before it, or the MDS acks the newer tid and we
+		 * take the lost one as acked too.  The next kick sends them.
+		 */
+		if (test_bit(CEPH_I_KICK_FLUSH_BIT, &ci->i_ceph_flags))
+			break;
+		/*
+		 * An ack that came meanwhile may have freed any of the
+		 * flushes after this one: start again from the oldest, and
+		 * skip what was sent.
+		 */
+		cf = list_first_entry(&ci->i_cap_flush_list,
+				      struct ceph_cap_flush, i_list);
 	}
 }
 
@@ -5150,7 +5396,8 @@ static unsigned long check_delayed_caps_list(struct ceph_mds_client *mdsc,
 /*
  * Delayed work handler to process end of delayed cap release LRU lists:
  * the closed files waiting for caps_wanted_delay_min, then the inodes
- * waiting for caps_wanted_delay_max.
+ * whose cap message could not be allocated and the inodes waiting for
+ * caps_wanted_delay_max.
  */
 unsigned long ceph_check_delayed_caps(struct ceph_mds_client *mdsc)
 {
@@ -5160,6 +5407,14 @@ unsigned long ceph_check_delayed_caps(struct ceph_mds_client *mdsc)
 	unsigned long delay, idle_delay;
 
 	doutc(cl, "begin\n");
+	/*
+	 * Check the inodes whose cap message could not be allocated ahead
+	 * of the others on cap_delay_list.  One that fails again is queued
+	 * for the next run.
+	 */
+	spin_lock(&mdsc->cap_delay_lock);
+	list_splice_init(&mdsc->cap_delay_retry_list, &mdsc->cap_delay_list);
+	spin_unlock(&mdsc->cap_delay_lock);
 	idle_delay = check_delayed_caps_list(mdsc, &mdsc->cap_idle_delay_list,
 					     opt->caps_wanted_delay_min * HZ,
 					     loop_start);
@@ -5267,8 +5522,11 @@ void ceph_get_fmode(struct ceph_inode_info *ci, int fmode, int count)
 			ci->i_nr_by_mode[i] += count;
 	}
 
-	if (!already_opened)
+	if (!already_opened) {
 		percpu_counter_inc(&mdsc->metric.opened_inodes);
+		/* the next close decides about the idle check again */
+		clear_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
+	}
 	spin_unlock(&ci->i_ceph_lock);
 }
 
@@ -5316,7 +5574,7 @@ void ceph_put_fmode(struct ceph_inode_info *ci, int fmode, int count)
 		 */
 		if (S_ISREG(ci->netfs.inode.i_mode) &&
 		    (__ceph_caps_issued(ci, NULL) & CEPH_CAP_ANY_WR))
-			__cap_delay_requeue_idle(mdsc, ci);
+			__cap_delay_requeue_idle(mdsc, ci, jiffies);
 	}
 	spin_unlock(&ci->i_ceph_lock);
 }
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 3a208accd422..b849ead7de15 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -6496,6 +6496,7 @@ int ceph_mdsc_init(struct ceph_fs_client *fsc)
 	mdsc->last_renew_caps = jiffies;
 	INIT_LIST_HEAD(&mdsc->cap_delay_list);
 	INIT_LIST_HEAD(&mdsc->cap_idle_delay_list);
+	INIT_LIST_HEAD(&mdsc->cap_delay_retry_list);
 #ifdef CONFIG_DEBUG_FS
 	INIT_LIST_HEAD(&mdsc->cap_wait_list);
 #endif
@@ -6974,6 +6975,7 @@ void ceph_mdsc_close_sessions(struct ceph_mds_client *mdsc)
 	}
 	WARN_ON(!list_empty(&mdsc->cap_delay_list));
 	WARN_ON(!list_empty(&mdsc->cap_idle_delay_list));
+	WARN_ON(!list_empty(&mdsc->cap_delay_retry_list));
 	mutex_unlock(&mdsc->mutex);
 
 	ceph_cleanup_snapid_map(mdsc);
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index ff9ba09f3b59..e098960c7a2f 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -542,8 +542,9 @@ struct ceph_mds_client {
 	unsigned long    last_renew_caps;  /* last time we renewed our caps */
 	struct list_head cap_delay_list;   /* caps with delayed release */
 	struct list_head cap_idle_delay_list;  /* caps of closed files */
+	struct list_head cap_delay_retry_list; /* cap message not allocated */
 	struct list_head cap_unlink_delay_list;  /* caps with delayed release for unlink */
-	spinlock_t       cap_delay_lock;   /* protects the three lists above */
+	spinlock_t       cap_delay_lock;   /* protects the four lists above */
 	struct list_head snap_flush_list;  /* cap_snaps ready to flush */
 	spinlock_t       snap_flush_lock;
 
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index f3a2f5324ed7..b321bf95074e 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -240,6 +240,7 @@ struct ceph_cap {
 	};
 	u32 seq, issue_seq, mseq;
 	u32 cap_gen;      /* active/stale cycle */
+	bool resend;      /* cap message not allocated, send it again */
 	unsigned long last_used;
 	struct list_head caps_item;
 };
@@ -776,6 +777,10 @@ static inline u64 ceph_get_truncate_pagecache_size(const struct ceph_inode_info
 					      */
 #define CEPH_I_EVICT_ON_FINAL_IPUT_BIT	(16) /* evict at the final iput() */
 #define CEPH_I_SENDING_CAPS_BIT		(17) /* queueing a cap message */
+#define CEPH_I_IDLE_CHECK_BIT		(18) /* closed while waiting to send a
+					      * cap message again; queue it for
+					      * the idle check after sending it
+					      */
 
 #define CEPH_I_DIR_ORDERED		(1 << CEPH_I_DIR_ORDERED_BIT)
 #define CEPH_I_FLUSH			(1 << CEPH_I_FLUSH_BIT)

-- 
2.53.0

