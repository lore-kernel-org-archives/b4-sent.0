From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 09:16:20 +0100
Subject: [PATCH v4 2/5] ceph: send a cap message again after failing to
 allocate one
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-ceph-drop-stale-wanted-v4-2-da53084d958a@clyso.com>
References: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
In-Reply-To: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797841116; l=43865;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=kNDuIWJHA74xeLajcKpgCGqE2TDOYGS91rdVN7BcFhc=;
 b=vUJaDgUnKaYZAjN8nBeH6C4pCellAlf/iOmXZZFrH21SYn0SglZhDxPB6Nq71bq8aXM0ld+3G
 D1eGjDQs4vMCv4b+tK0zoi5tPWA7TusHWC2hD6EiomEojCj9BTV/57p
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When __send_cap() fails to allocate the message, __prep_cap() has
already recorded the new 'wanted' and dropped the released caps, so the
requeued check finds nothing to send: the MDS keeps the old 'wanted'
and the released caps, a revoke may never be acknowledged, and the
check only runs caps_wanted_delay_max later.

Mark the cap whose message was lost, and have ceph_check_caps() send a
message for a marked cap whatever else it finds; any message prepared
for the cap clears the mark.  The mark is per cap, as a message to one
MDS tells another nothing.  The inode goes on cap_delay_retry_list,
which the next run of the delayed work moves to the head of
cap_delay_list, so that one run does not retry it again and again.
__cap_delay_requeue() and __cap_delay_requeue_idle() leave it there
while a cap is marked (CEPH_I_FLUSH alone would not: a message for
another cap clears it), and __cap_delay_requeue() also while a kick is
owed; an inode on cap_unlink_delay_list stays there.  If the cap was
removed or replaced meanwhile, the inode is not queued.  A file closed
while it waits gets CEPH_I_IDLE_CHECK_BIT and is queued on
cap_idle_delay_list, now kept in expiry order, after the message is
sent, so the MDS still learns early that it no longer wants its caps.
The error is printed rate limited.

A lost flush must not be replaced by a message without it: the MDS
takes the caps a cap message reports as the acknowledgment of a revoke,
and would hand them to another client without the dirty metadata while
fsync() waits forever.  For the auth cap, set CEPH_I_KICK_FLUSH as well,
so that the check kicks the flushes first, in order.  Nothing newer for
the auth cap may pass an unsent flush either, the first send included:
the MDS would ack the newer tid, we would drop the older flush with it,
and fsync() would return before the MDS has its metadata.  So:

- a cap flush is marked unsent until its message is queued, and
  __send_cap() holds back a newer auth cap message that would pass one,
  as if its allocation had failed;
- __kick_flushing_caps() stops at a flush still unsent, walks the list
  from its head after each send (an ack can free the next entry while
  i_ceph_lock is dropped), passes the oldest flush tid so that the MDS
  acks a flush sent twice instead of applying it twice, and sets
  CEPH_CLIENT_CAPS_SYNC on a kicked flush someone waits for;
- ceph_check_caps() and try_flush_caps() kick at most once and look at
  the caps again afterwards; while a flush is still unsent, they send
  nothing newer for the auth cap, mark the dirty caps flushing behind
  it and leave the inode to the retry;
- snap flushes behind an unsent flush get their tid and are listed at
  once, so that a sync waits for them, and are sent by the kick, as is
  a FLUSHSNAP that could not be allocated (a sync waited for it
  forever).  While such a FLUSHSNAP is not queued, cap messages set
  CEPH_CLIENT_CAPS_PENDING_CAPSNAP: otherwise the MDS takes a message
  releasing Fw as saying that no snap flush is to come, and drops the
  FLUSHSNAP ("not expecting flushsnap").

The flushes are also marked unsent when the session reconnects and
when the auth cap is imported, as the MDS may not have them.  While the
session is restarting or reconnecting, cap checks, flushes and snap
flushes do not kick, and a cap check marks dirty caps flushing only
when asked to flush: every write() in the reconnect window queued a
flush of its own.  With the reconnect reply held for 20 s, 8 s of
1-byte writes queued about 126,000 flushes, and fsync() had not
returned after 15 minutes; now it returns once the reply is handled,
and the MDS has the new mtime.

Reported-by: Alex Markuze <amarkuze@redhat.com>
Closes: https://lore.kernel.org/ceph-devel/20261207134752.1539059-1-amarkuze@redhat.com/
Fixes: a8599bd821d0 ("ceph: capability management")
Cc: stable@vger.kernel.org # 7.4.x
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c       | 698 ++++++++++++++++++++++++++++++++++++++++++++++-----
 fs/ceph/mds_client.c |   2 +
 fs/ceph/mds_client.h |   3 +-
 fs/ceph/super.h      |   6 +
 4 files changed, 640 insertions(+), 69 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 4849af5682d5..8e213ca99ea8 100644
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
@@ -507,10 +524,73 @@ static void __cap_set_timeouts(struct ceph_mds_client *mdsc,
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
+/*
+ * Does the inode wait for a cap check to kick a flush that could not be
+ * sent, or could not be kicked yet (see __ceph_kick_flush_later())?  It
+ * was then queued on cap_delay_retry_list as well, with no cap marked
+ * for resending.
+ *
+ * Caller holds i_ceph_lock
+ */
+static bool __ceph_kick_owed(struct ceph_inode_info *ci)
+{
+	struct ceph_cap_flush *cf;
+
+	if (!(ci->i_ceph_flags & CEPH_I_KICK_FLUSH))
+		return false;
+	list_for_each_entry(cf, &ci->i_cap_flush_list, i_list)
+		if (cf->unsent)
+			return true;
+	return false;
+}
+
+/*
+ * Is a snap flush listed whose FLUSHSNAP is not queued yet?  A cap
+ * message queued before it then tells the MDS with
+ * CEPH_CLIENT_CAPS_PENDING_CAPSNAP that the FLUSHSNAP still comes: the
+ * MDS takes a cap message that releases the write caps without the
+ * flag as saying that we have no snap flush to send, and drops the one
+ * that comes later.
+ *
+ * Caller holds i_ceph_lock
+ */
+static bool __ceph_flush_snap_unsent(struct ceph_inode_info *ci)
+{
+	struct ceph_cap_flush *cf;
+
+	list_for_each_entry(cf, &ci->i_cap_flush_list, i_list)
+		if (cf->is_capsnap && cf->unsent)
+			return true;
+	return false;
+}
+
 /*
  * (Re)queue cap at the end of the delayed cap release list.
  *
- * If I_FLUSH is set, leave the inode at the front of the list.
+ * If I_FLUSH is set, leave the inode at the front of the list, and
+ * leave an inode waiting to send a cap message again, or to kick its
+ * flushes, where it is.
  *
  * Caller holds i_ceph_lock
  *    -> we take mdsc->cap_delay_lock
@@ -526,7 +606,9 @@ static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 	if (!mdsc->stopping) {
 		spin_lock(&mdsc->cap_delay_lock);
 		if (!list_empty(&ci->i_cap_delay_list)) {
-			if (ci->i_ceph_flags & CEPH_I_FLUSH)
+			if ((ci->i_ceph_flags & CEPH_I_FLUSH) ||
+			    __ceph_caps_resend(ci) ||
+			    __ceph_kick_owed(ci))
 				goto no_change;
 			list_del_init(&ci->i_cap_delay_list);
 		}
@@ -539,23 +621,31 @@ static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 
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
@@ -564,11 +654,19 @@ static void __cap_delay_requeue_idle(struct ceph_mds_client *mdsc,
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
@@ -592,6 +690,94 @@ static void __cap_delay_requeue_front(struct ceph_mds_client *mdsc,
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
+	/*
+	 * The delayed work no longer runs: nothing would take the inode off
+	 * the list again.  Until then it sends the flushes that a sync
+	 * waits for.
+	 */
+	if (mdsc->stopping >= CEPH_MDSC_STOPPING_FLUSHED)
+		return;
+	spin_lock(&mdsc->cap_delay_lock);
+	if (!list_empty(&ci->i_cap_delay_list)) {
+		/*
+		 * Queued meanwhile on cap_unlink_delay_list: the unlink
+		 * work checks it right away and sends the message, with
+		 * or without CEPH_I_FLUSH, which __prep_cap() clears.  On
+		 * any other list, even at the head of cap_delay_list, it
+		 * would not be checked sooner than from the retry list.
+		 */
+		if (__cap_delay_on_list(&mdsc->cap_unlink_delay_list, ci))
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
+/*
+ * A flush could not be sent, or may not be kicked yet: have a later cap
+ * check kick the flushes, which sends them in order.  With no cap left,
+ * nothing would take the inode off the list again.
+ *
+ * Caller holds i_ceph_lock
+ */
+static void __ceph_kick_flush_later(struct ceph_mds_client *mdsc,
+				    struct ceph_inode_info *ci)
+{
+	set_bit(CEPH_I_KICK_FLUSH_BIT, &ci->i_ceph_flags);
+	if (__ceph_is_any_real_caps(ci))
+		__cap_delay_requeue_retry(mdsc, ci);
+}
+
 /*
  * Cancel delayed work on cap.
  *
@@ -603,6 +789,7 @@ static void __cap_delay_cancel(struct ceph_mds_client *mdsc,
 	struct inode *inode = &ci->netfs.inode;
 
 	doutc(mdsc->fsc->client, "%p %llx.%llx\n", inode, ceph_vinop(inode));
+	clear_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
 	if (list_empty(&ci->i_cap_delay_list))
 		return;
 	spin_lock(&mdsc->cap_delay_lock);
@@ -723,6 +910,7 @@ void ceph_add_cap(struct inode *inode,
 		cap->implemented = 0;
 		cap->mds = mds;
 		cap->mds_wanted = 0;
+		cap->resend = false;
 		cap->mseq = 0;
 
 		cap->ci = ci;
@@ -1396,6 +1584,7 @@ struct cap_msg_args {
 	bool			wake;
 	bool			encrypted;
 	u32			send_seq;	/* see __send_cap() */
+	u64			hold_tid;	/* see __send_cap() */
 	u32			fscrypt_auth_len;
 	u8			fscrypt_auth[sizeof(struct ceph_fscrypt_auth)]; // for context
 };
@@ -1594,6 +1783,7 @@ static void __prep_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci,
 						cap->implemented);
 	cap->implemented &= cap->issued | used;
 	cap->mds_wanted = want;
+	cap->resend = false;	/* this message carries the current state */
 
 	if ((ci->i_ceph_flags & CEPH_I_FLUSH_FORCE) != 0 && !__ceph_is_any_revoking(ci))
 		clear_bit(CEPH_I_FLUSH_FORCE_BIT, &ci->i_ceph_flags);
@@ -1603,6 +1793,19 @@ static void __prep_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci,
 	 * the caller must call it next, before it prepares another one.
 	 */
 	arg->send_seq = ++ci->i_cap_send_next;
+	/*
+	 * The flushes this message must not pass: the older ones, or for
+	 * a message without a flush, the ones listed now.  A flush listed
+	 * later is newer, and its message comes after this one.
+	 */
+	if (flush_tid)
+		arg->hold_tid = flush_tid;
+	else if (!list_empty(&ci->i_cap_flush_list))
+		arg->hold_tid = list_last_entry(&ci->i_cap_flush_list,
+						struct ceph_cap_flush,
+						i_list)->tid + 1;
+	else
+		arg->hold_tid = 0;
 	/*
 	 * __send_cap() may wait for another sender; put in __send_cap().
 	 * A session that has caps is registered, so it holds a reference.
@@ -1654,6 +1857,9 @@ static void __prep_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci,
 	arg->mode = inode->i_mode;
 
 	arg->inline_data = ceph_inline_version(ci) != CEPH_INLINE_NONE;
+	if (!(flags & CEPH_CLIENT_CAPS_PENDING_CAPSNAP) &&
+	    __ceph_flush_snap_unsent(ci))
+		flags |= CEPH_CLIENT_CAPS_PENDING_CAPSNAP;
 	if (!(flags & CEPH_CLIENT_CAPS_PENDING_CAPSNAP) &&
 	    !list_empty(&ci->i_cap_snaps)) {
 		struct ceph_cap_snap *capsnap;
@@ -1700,6 +1906,90 @@ static inline int cap_msg_size(struct cap_msg_args *arg)
 }
 #endif /* CONFIG_FS_ENCRYPTION */
 
+/*
+ * Is a flush older than @flush_tid not queued to the MDS yet: its cap
+ * message is still on its way, could not be allocated, or was queued
+ * behind such a flush, for the kick to send?  The flushes are listed in
+ * tid order.  Cap snap flushes are not sent by __send_cap().
+ *
+ * Caller holds i_ceph_lock
+ */
+static bool __ceph_flush_unsent_before(struct ceph_inode_info *ci,
+				       u64 flush_tid)
+{
+	struct ceph_cap_flush *cf;
+
+	list_for_each_entry(cf, &ci->i_cap_flush_list, i_list) {
+		if (cf->tid >= flush_tid)
+			break;
+		if (!cf->is_capsnap && cf->unsent)
+			return true;
+	}
+	return false;
+}
+
+/*
+ * Is any flush, cap snap flushes included, still to be sent by a kick?
+ *
+ * Caller holds i_ceph_lock
+ */
+static bool __ceph_flush_any_unsent(struct ceph_inode_info *ci)
+{
+	struct ceph_cap_flush *cf;
+
+	list_for_each_entry(cf, &ci->i_cap_flush_list, i_list)
+		if (cf->unsent)
+			return true;
+	return false;
+}
+
+/* Caller holds i_ceph_lock */
+static void __ceph_set_flush_unsent(struct ceph_inode_info *ci, u64 flush_tid,
+				    bool unsent)
+{
+	struct ceph_cap_flush *cf;
+
+	list_for_each_entry(cf, &ci->i_cap_flush_list, i_list) {
+		if (cf->tid > flush_tid)
+			break;
+		if (cf->tid == flush_tid) {
+			cf->unsent = unsent;
+			break;
+		}
+	}
+}
+
+/*
+ * The MDS may not have the flushes of the inode, after it restarted or
+ * when the auth cap moved to another MDS: they are sent again, and
+ * nothing newer for the auth cap may pass them before (see
+ * __send_cap()).
+ *
+ * Caller holds i_ceph_lock
+ */
+static void __ceph_set_all_flushes_unsent(struct ceph_inode_info *ci)
+{
+	struct ceph_cap_flush *cf;
+
+	list_for_each_entry(cf, &ci->i_cap_flush_list, i_list)
+		cf->unsent = true;
+}
+
+/*
+ * May the flushes of the inode be kicked from a cap check, a flush or a
+ * snap flush?  Not while the session is being reconnected: the flushes
+ * the MDS may not have are sent after the reconnect, which the MDS takes
+ * the cap seqs from, once it accepted the reconnect (or, for the caps
+ * that were revoked, before it, see ceph_early_kick_flushing_caps()).
+ */
+static bool ceph_session_may_kick(struct ceph_mds_session *session)
+{
+	int state = READ_ONCE(session->s_state);
+
+	return state != CEPH_MDS_SESSION_RESTARTING &&
+	       state != CEPH_MDS_SESSION_RECONNECTING;
+}
+
 /*
  * Send a cap msg on the given inode, prepared by __prep_cap().
  *
@@ -1708,7 +1998,8 @@ static inline int cap_msg_size(struct cap_msg_args *arg)
  */
 static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 {
-	struct ceph_msg *msg;
+	struct ceph_cap *cap;
+	struct ceph_msg *msg, *held_back = NULL;
 	struct inode *inode = &ci->netfs.inode;
 	struct ceph_client *cl = ceph_inode_to_client(inode);
 
@@ -1724,24 +2015,83 @@ static void __send_cap(struct cap_msg_args *arg, struct ceph_inode_info *ci)
 	 * not be queued after a newer one that raised it, e.g. a reopen
 	 * asking for Fw or the response to a revoke, as the MDS would stop
 	 * issuing the caps we wait for while we think it knows we want
-	 * them.  Hence the order holds from the preparing, under
-	 * i_ceph_lock, and not only from the allocation of the message,
-	 * which can take long.  Nothing that waits for a cap message may
-	 * be done between __prep_cap() and here.
+	 * them.  And a newer message for the auth cap must not pass an
+	 * older flush: the MDS acks the newer flush tid, we take the older
+	 * flush as acked too, and an fsync() waiting for it returns before
+	 * the MDS has its dirty metadata.  Hence the order holds from the
+	 * preparing, under i_ceph_lock, and not only from the allocation of
+	 * the message, which can take long.  Nothing that waits for a cap
+	 * message may be done between __prep_cap() and here.
 	 */
 	wait_var_event(&ci->i_cap_send_done,
 		       READ_ONCE(ci->i_cap_send_done) == arg->send_seq - 1);
 
+	spin_lock(&ci->i_ceph_lock);
+	cap = __get_cap_for_mds(ci, arg->session->s_mds);
+	if (cap && cap->cap_id != arg->cid)
+		cap = NULL;
+	/*
+	 * An older flush could not be queued (see below): nothing newer
+	 * for the auth cap may go before it, or the MDS acks a newer
+	 * flush, or takes the caps an update reports as the ack of a
+	 * revoke, without the dirty metadata of the older flush.  Hold
+	 * this message back as if it had failed too: the kick sends the
+	 * flushes in order, the older one first, and a cap check after
+	 * the kick sends an update.
+	 */
+	if (msg && cap && cap == ci->i_auth_cap &&
+	    __ceph_flush_unsent_before(ci, arg->hold_tid)) {
+		held_back = msg;
+		msg = NULL;
+	}
+	/* the flush is queued now, or must be kicked again */
+	if (arg->flush_tid)
+		__ceph_set_flush_unsent(ci, arg->flush_tid, !msg);
 	if (!msg) {
-		pr_err_client(cl,
-			      "error allocating cap msg: ino (%llx.%llx)"
-			      " flushing %s tid %llu, requeuing cap.\n",
-			      ceph_vinop(inode), ceph_cap_string(arg->dirty),
-			      arg->flush_tid);
-		spin_lock(&ci->i_ceph_lock);
-		__cap_delay_requeue(arg->session->s_mdsc, ci);
-		spin_unlock(&ci->i_ceph_lock);
-	} else {
+		/* the retry below repeats this for as long as it fails */
+		if (!held_back)
+			pr_err_ratelimited_client(cl,
+						  "error allocating cap msg: ino (%llx.%llx) flushing %s tid %llu, requeuing cap.\n",
+						  ceph_vinop(inode),
+						  ceph_cap_string(arg->dirty),
+						  arg->flush_tid);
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
+		 * same caps.  Until then the auth cap sends nothing newer
+		 * (see above).
+		 */
+		if (cap) {
+			cap->resend = true;
+			if ((arg->flush_tid || held_back) &&
+			    cap == ci->i_auth_cap)
+				set_bit(CEPH_I_KICK_FLUSH_BIT,
+					&ci->i_ceph_flags);
+			__cap_delay_requeue_retry(arg->session->s_mdsc, ci);
+		}
+	}
+	spin_unlock(&ci->i_ceph_lock);
+
+	if (held_back)
+		ceph_msg_put(held_back);
+	if (msg) {
 		encode_cap_msg(msg, arg);
 		ceph_con_send(&arg->session->s_con, msg);
 	}
@@ -1816,29 +2166,25 @@ static inline int __send_flush_snap(struct inode *inode,
 }
 
 /*
- * When a snapshot is taken, clients accumulate dirty metadata on
- * inodes with capabilities in ceph_cap_snaps to describe the file
- * state at the time the snapshot was taken.  This must be flushed
- * asynchronously back to the MDS once sync writes complete and dirty
- * data is written out.
+ * Give the cap snaps that are ready to be flushed a flush tid, and list
+ * them as flushing, so that a sync waits for them.  They are marked
+ * unsent until their message is queued.  Returns the oldest flush tid,
+ * and in @first_tid and @last_tid the range of the new flush tids
+ * (empty if *@first_tid > *@last_tid).
  *
- * Called under i_ceph_lock.
+ * Caller holds i_ceph_lock
  */
-static void __ceph_flush_snaps(struct ceph_inode_info *ci,
-			       struct ceph_mds_session *session)
-		__releases(ci->i_ceph_lock)
-		__acquires(ci->i_ceph_lock)
+static u64 __ceph_list_flush_snaps(struct ceph_inode_info *ci,
+				   struct ceph_mds_session *session,
+				   u64 *first_tid, u64 *last_tid)
 {
-	struct inode *inode = &ci->netfs.inode;
 	struct ceph_mds_client *mdsc = session->s_mdsc;
 	struct ceph_client *cl = mdsc->fsc->client;
 	struct ceph_cap_snap *capsnap;
 	u64 oldest_flush_tid = 0;
-	u64 first_tid = 1, last_tid = 0;
-
-	doutc(cl, "%p %llx.%llx session %p\n", inode, ceph_vinop(inode),
-	      session);
 
+	*first_tid = 1;
+	*last_tid = 0;
 	list_for_each_entry(capsnap, &ci->i_cap_snaps, ci_item) {
 		/*
 		 * we need to wait for sync writes to complete and for dirty
@@ -1871,13 +2217,43 @@ static void __ceph_flush_snaps(struct ceph_inode_info *ci,
 
 		list_add_tail(&capsnap->cap_flush.i_list,
 			      &ci->i_cap_flush_list);
+		capsnap->cap_flush.unsent = true;
 
-		if (first_tid == 1)
-			first_tid = capsnap->cap_flush.tid;
-		last_tid = capsnap->cap_flush.tid;
+		if (*first_tid == 1)
+			*first_tid = capsnap->cap_flush.tid;
+		*last_tid = capsnap->cap_flush.tid;
 	}
 
 	clear_bit(CEPH_I_FLUSH_SNAPS_BIT, &ci->i_ceph_flags);
+	return oldest_flush_tid;
+}
+
+/*
+ * When a snapshot is taken, clients accumulate dirty metadata on
+ * inodes with capabilities in ceph_cap_snaps to describe the file
+ * state at the time the snapshot was taken.  This must be flushed
+ * asynchronously back to the MDS once sync writes complete and dirty
+ * data is written out.
+ *
+ * Called under i_ceph_lock.
+ */
+static void __ceph_flush_snaps(struct ceph_inode_info *ci,
+			       struct ceph_mds_session *session)
+		__releases(ci->i_ceph_lock)
+		__acquires(ci->i_ceph_lock)
+{
+	struct inode *inode = &ci->netfs.inode;
+	struct ceph_mds_client *mdsc = session->s_mdsc;
+	struct ceph_client *cl = mdsc->fsc->client;
+	struct ceph_cap_snap *capsnap;
+	u64 oldest_flush_tid;
+	u64 first_tid, last_tid;
+
+	doutc(cl, "%p %llx.%llx session %p\n", inode, ceph_vinop(inode),
+	      session);
+
+	oldest_flush_tid = __ceph_list_flush_snaps(ci, session, &first_tid,
+						   &last_tid);
 
 	while (first_tid <= last_tid) {
 		struct ceph_cap *cap = ci->i_auth_cap;
@@ -1914,14 +2290,23 @@ static void __ceph_flush_snaps(struct ceph_inode_info *ci,
 		ret = __send_flush_snap(inode, session, capsnap, cap->mseq,
 					oldest_flush_tid);
 		if (ret < 0) {
-			pr_err_client(cl, "error sending cap flushsnap, "
-				      "ino (%llx.%llx) tid %llu follows %llu\n",
-				      ceph_vinop(inode), cf->tid,
-				      capsnap->follows);
+			pr_err_ratelimited_client(cl,
+						  "error sending cap flushsnap, ino (%llx.%llx) tid %llu follows %llu\n",
+						  ceph_vinop(inode), first_tid - 1,
+						  capsnap->follows);
 		}
 
 		ceph_put_cap_snap(capsnap);
 		spin_lock(&ci->i_ceph_lock);
+		if (ret < 0) {
+			/*
+			 * Have the kick send it and the ones after it, in
+			 * order, as for a cap flush that could not be sent.
+			 */
+			__ceph_kick_flush_later(mdsc, ci);
+			break;
+		}
+		__ceph_set_flush_unsent(ci, first_tid - 1, false);
 	}
 }
 
@@ -1964,10 +2349,27 @@ void ceph_flush_snaps(struct ceph_inode_info *ci,
 	}
 
 	// make sure flushsnap messages are sent in proper order.
-	if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH)
-		__kick_flushing_caps(mdsc, session, ci, 0);
+	if ((ci->i_ceph_flags & CEPH_I_KICK_FLUSH) &&
+	    ceph_session_may_kick(session))
+		__kick_flushing_caps(mdsc, session, ci,
+				     get_oldest_tid(mdsc));
 
-	__ceph_flush_snaps(ci, session);
+	/*
+	 * A flush could not be sent again (see __send_cap()), or one is
+	 * left for after a reconnect: list the snap flushes behind it, so
+	 * that a sync waits for them, and have a cap check kick them all
+	 * in order.  Not so while the create is in flight: the kick did
+	 * nothing, and no check may follow the create reply.
+	 */
+	if (!(ci->i_ceph_flags & CEPH_I_KICK_FLUSH) ||
+	    (ci->i_ceph_flags & CEPH_I_ASYNC_CREATE)) {
+		__ceph_flush_snaps(ci, session);
+	} else {
+		u64 first_tid, last_tid;
+
+		__ceph_list_flush_snaps(ci, session, &first_tid, &last_tid);
+		__ceph_kick_flush_later(mdsc, ci);
+	}
 out:
 	spin_unlock(&ci->i_ceph_lock);
 
@@ -2057,6 +2459,7 @@ struct ceph_cap_flush *ceph_alloc_cap_flush(void)
 		return NULL;
 
 	cf->is_capsnap = false;
+	cf->unsent = false;
 	cf->ci = NULL;
 	return cf;
 }
@@ -2146,6 +2549,12 @@ static u64 __mark_caps_flushing(struct inode *inode,
 	cf->ci = ci;
 	cf->caps = flushing;
 	cf->wake = wake;
+	/*
+	 * Not queued yet: a flush queued behind one that could not be sent
+	 * (see ceph_check_caps() and try_flush_caps()) is sent by the kick
+	 * only, and nothing newer may pass it either.
+	 */
+	cf->unsent = true;
 
 	spin_lock(&mdsc->cap_dirty_lock);
 	list_del_init(&ci->i_dirty_item);
@@ -2235,6 +2644,7 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 	bool queue_invalidate = false;
 	bool tried_invalidate = false;
 	bool queue_writeback = false;
+	bool kicked = false;
 	struct ceph_mds_session *session = NULL;
 
 	spin_lock(&ci->i_ceph_lock);
@@ -2423,6 +2833,25 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 			goto ack;
 		}
 
+		/* its last cap message could not be allocated */
+		if (cap->resend) {
+			doutc(cl, "sending the lost cap message again\n");
+			goto ack;
+		}
+
+		/*
+		 * A flush waits for the kick (see __send_cap()), maybe one
+		 * queued behind a lost one after the kick that sent that,
+		 * or a snap flush listed behind it.
+		 */
+		if (cap == ci->i_auth_cap &&
+		    (ci->i_ceph_flags & CEPH_I_KICK_FLUSH) &&
+		    __ceph_flush_any_unsent(ci) &&
+		    ceph_session_may_kick(cap->session)) {
+			doutc(cl, "kicking the unsent cap flushes\n");
+			goto ack;
+		}
+
 		if (cap == ci->i_auth_cap &&
 		    (cap->issued & CEPH_CAP_FILE_WR)) {
 			/* request larger max_size from MDS? */
@@ -2471,8 +2900,44 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 		if (cap == ci->i_auth_cap &&
 		    (ci->i_ceph_flags &
 		     (CEPH_I_KICK_FLUSH | CEPH_I_FLUSH_SNAPS))) {
-			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH)
-				__kick_flushing_caps(mdsc, session, ci, 0);
+			if ((ci->i_ceph_flags & CEPH_I_KICK_FLUSH) && !kicked &&
+			    ceph_session_may_kick(session)) {
+				kicked = true;
+				__kick_flushing_caps(mdsc, session, ci,
+						     get_oldest_tid(mdsc));
+				/* it dropped i_ceph_lock: look at the caps again */
+				goto retry;
+			}
+			/*
+			 * Still set after the kick: a flush could not be
+			 * sent again (see __send_cap()), or was set again
+			 * while the kick had i_ceph_lock dropped, or the
+			 * session is being reconnected.  Send nothing newer
+			 * for this cap before the flushes, and queue the
+			 * snap flushes and the dirty caps behind them for
+			 * the next kick, which also takes the inode off
+			 * s_cap_dirty.  Whoever set the flag may not check
+			 * the caps after that kick: mark the cap, so that
+			 * a later check kicks and then sends what this one
+			 * would have sent.
+			 */
+			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH) {
+				if (ci->i_ceph_flags & CEPH_I_FLUSH_SNAPS) {
+					u64 first_tid, last_tid;
+
+					__ceph_list_flush_snaps(ci, session,
+								&first_tid,
+								&last_tid);
+				}
+				if (ci->i_dirty_caps &&
+				    (flags & CHECK_CAPS_FLUSH))
+					__mark_caps_flushing(inode, session, false,
+							     &oldest_flush_tid);
+				cap->resend = true;
+				__cap_delay_requeue_retry(mdsc, ci);
+				mds = cap->mds;
+				continue;
+			}
 			if (ci->i_ceph_flags & CEPH_I_FLUSH_SNAPS)
 				__ceph_flush_snaps(ci, session);
 
@@ -2508,10 +2973,33 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 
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
@@ -2532,6 +3020,7 @@ static int try_flush_caps(struct inode *inode, u64 *ptid)
 	struct ceph_inode_info *ci = ceph_inode(inode);
 	int flushing = 0;
 	u64 flush_tid = 0, oldest_flush_tid = 0;
+	bool kicked = false;
 
 	spin_lock(&ci->i_ceph_lock);
 retry_locked:
@@ -2547,8 +3036,36 @@ static int try_flush_caps(struct inode *inode, u64 *ptid)
 
 		if (ci->i_ceph_flags &
 		    (CEPH_I_KICK_FLUSH | CEPH_I_FLUSH_SNAPS)) {
-			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH)
-				__kick_flushing_caps(mdsc, session, ci, 0);
+			if ((ci->i_ceph_flags & CEPH_I_KICK_FLUSH) && !kicked &&
+			    ceph_session_may_kick(session)) {
+				kicked = true;
+				__kick_flushing_caps(mdsc, session, ci,
+						     get_oldest_tid(mdsc));
+				/* it dropped i_ceph_lock: look again */
+				goto retry_locked;
+			}
+			if (ci->i_ceph_flags & CEPH_I_KICK_FLUSH) {
+				/*
+				 * An older flush could not be sent again
+				 * (see __send_cap()), or the session is being
+				 * reconnected.  Queue this one, and the snap
+				 * flushes before it, behind it: the kick that
+				 * sends it sends these too, in order.
+				 */
+				if (ci->i_ceph_flags & CEPH_I_FLUSH_SNAPS) {
+					u64 first_tid, last_tid;
+
+					__ceph_list_flush_snaps(ci, session,
+								&first_tid,
+								&last_tid);
+				}
+				__ceph_kick_flush_later(mdsc, ci);
+				flush_tid = __mark_caps_flushing(inode, session, true,
+								 &oldest_flush_tid);
+				flushing = ci->i_flushing_caps;
+				spin_unlock(&ci->i_ceph_lock);
+				goto out;
+			}
 			if (ci->i_ceph_flags & CEPH_I_FLUSH_SNAPS)
 				__ceph_flush_snaps(ci, session);
 			goto retry_locked;
@@ -2817,7 +3334,7 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 	struct ceph_cap *cap;
 	struct ceph_cap_flush *cf;
 	int ret;
-	u64 first_tid = 0;
+	u64 first_tid = 0, snap_tid;
 	u64 last_snap_flush = 0;
 
 	/* Don't do anything until create reply comes in */
@@ -2835,8 +3352,6 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 
 	cf = list_first_entry(&ci->i_cap_flush_list, struct ceph_cap_flush, i_list);
 	while (&cf->i_list != &ci->i_cap_flush_list) {
-		struct ceph_cap_flush *next;
-
 		if (cf->tid < first_tid) {
 			cf = list_next_entry(cf, i_list);
 			continue;
@@ -2850,7 +3365,7 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 		}
 
 		first_tid = cf->tid + 1;
-		next = list_next_entry(cf, i_list);
+		snap_tid = 0;
 
 		if (!cf->is_capsnap) {
 			struct cap_msg_args arg;
@@ -2858,9 +3373,14 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 			doutc(cl, "%p %llx.%llx cap %p tid %llu %s\n",
 			      inode, ceph_vinop(inode), cap, cf->tid,
 			      ceph_cap_string(cf->caps));
+			/*
+			 * Someone waits for the flush (try_flush_caps()):
+			 * have the MDS journal it now, as the first send did.
+			 */
 			__prep_cap(&arg, ci, cap, CEPH_CAP_OP_FLUSH,
 					 (cf->tid < last_snap_flush ?
-					  CEPH_CLIENT_CAPS_PENDING_CAPSNAP : 0),
+					  CEPH_CLIENT_CAPS_PENDING_CAPSNAP : 0) |
+					 (cf->wake ? CEPH_CLIENT_CAPS_SYNC : 0),
 					  __ceph_caps_used(ci),
 					  __ceph_caps_wanted(ci),
 					  (cap->issued | cap->implemented),
@@ -2881,17 +3401,42 @@ static void __kick_flushing_caps(struct ceph_mds_client *mdsc,
 			ret = __send_flush_snap(inode, session, capsnap, cap->mseq,
 						oldest_flush_tid);
 			if (ret < 0) {
-				pr_err_client(cl, "error sending cap flushsnap,"
-					      " %p %llx.%llx tid %llu follows %llu\n",
-					      inode, ceph_vinop(inode), cf->tid,
-					      capsnap->follows);
+				pr_err_ratelimited_client(cl,
+							  "error sending cap flushsnap, %p %llx.%llx tid %llu follows %llu\n",
+							  inode, ceph_vinop(inode),
+							  first_tid - 1,
+							  capsnap->follows);
 			}
 
 			ceph_put_cap_snap(capsnap);
+			snap_tid = first_tid - 1;
 		}
 
 		spin_lock(&ci->i_ceph_lock);
-		cf = next;
+		if (snap_tid) {
+			if (ret < 0) {
+				/* as for a cap flush, see __send_cap() */
+				__ceph_kick_flush_later(mdsc, ci);
+				break;
+			}
+			__ceph_set_flush_unsent(ci, snap_tid, false);
+		}
+		/*
+		 * The flush could not be sent (see __send_cap()): send no
+		 * newer one before it, or the MDS acks the newer tid and we
+		 * take the lost one as acked too.  The next kick sends them.
+		 * A message of another task held back meanwhile sets
+		 * CEPH_I_KICK_FLUSH too, but does not stop this kick.
+		 */
+		if (__ceph_flush_unsent_before(ci, first_tid))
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
 
@@ -2923,6 +3468,9 @@ void ceph_early_kick_flushing_caps(struct ceph_mds_client *mdsc,
 		}
 
 
+		/* the MDS may not have them (see __send_cap()) */
+		__ceph_set_all_flushes_unsent(ci);
+
 		/*
 		 * if flushing caps were revoked, we re-send the cap flush
 		 * in client reconnect stage. This guarantees MDS * processes
@@ -3004,6 +3552,8 @@ void ceph_kick_flushing_inode_caps(struct ceph_mds_session *session,
 		oldest_flush_tid = __get_oldest_flush_tid(mdsc);
 		spin_unlock(&mdsc->cap_dirty_lock);
 
+		/* the new auth MDS has none of them (see __send_cap()) */
+		__ceph_set_all_flushes_unsent(ci);
 		__kick_flushing_caps(mdsc, session, ci, oldest_flush_tid);
 	}
 }
@@ -5151,7 +5701,8 @@ static unsigned long check_delayed_caps_list(struct ceph_mds_client *mdsc,
 /*
  * Delayed work handler to process end of delayed cap release LRU lists:
  * the closed files waiting for caps_wanted_delay_min, then the inodes
- * waiting for caps_wanted_delay_max.
+ * whose cap message could not be allocated and the inodes waiting for
+ * caps_wanted_delay_max.
  */
 unsigned long ceph_check_delayed_caps(struct ceph_mds_client *mdsc)
 {
@@ -5161,6 +5712,14 @@ unsigned long ceph_check_delayed_caps(struct ceph_mds_client *mdsc)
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
@@ -5268,8 +5827,11 @@ void ceph_get_fmode(struct ceph_inode_info *ci, int fmode, int count)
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
 
@@ -5317,7 +5879,7 @@ void ceph_put_fmode(struct ceph_inode_info *ci, int fmode, int count)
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
index 411939ae6ad2..c39cd600e0a3 100644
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
@@ -254,6 +255,7 @@ struct ceph_cap_flush {
 	int caps;
 	bool wake; /* wake up flush waiters when finish ? */
 	bool is_capsnap; /* true means capsnap */
+	bool unsent; /* its cap message is not queued yet, see __send_cap() */
 	struct list_head g_list; // global
 	struct list_head i_list; // per inode
 	struct ceph_inode_info *ci;
@@ -784,6 +786,10 @@ static inline u64 ceph_get_truncate_pagecache_size(const struct ceph_inode_info
 					      * the deferred work completes
 					      */
 #define CEPH_I_EVICT_ON_FINAL_IPUT_BIT	(16) /* evict at the final iput() */
+#define CEPH_I_IDLE_CHECK_BIT		(17) /* closed while waiting to send a
+					      * cap message again; queue it for
+					      * the idle check after sending it
+					      */
 
 #define CEPH_I_DIR_ORDERED		(1 << CEPH_I_DIR_ORDERED_BIT)
 #define CEPH_I_FLUSH			(1 << CEPH_I_FLUSH_BIT)

-- 
2.53.0

