From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 09:16:21 +0100
Subject: [PATCH v4 3/5] ceph: tell the MDS when a closed file no longer
 wants Fr or Fw
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261221-ceph-drop-stale-wanted-v4-3-da53084d958a@clyso.com>
References: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
In-Reply-To: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, 
 =?utf-8?q?PATRICK_B=C3=89GOU?= <patrick.begou@univ-grenoble-alpes.fr>, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797841116; l=7916;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=v9cnmA1OO17mtUxwJayBXEbQc+rYD0WJKP6ODtftsW8=;
 b=4PYBiwjMMF4laKO0nkLz8+XF6yROlb6TlZwgIQChi/yBTocGoUEJochFb6wbvTmZWumiTjf1v
 GpIRaXraEb+BGotl4TDcj6or1CgZGthZP+SO1qDlEYhh0tKnQjhSrG8
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_check_caps() skips a cap whose issued caps are all ones we retain.
Since commit fdac94fab799 ("ceph: skip updating 'wanted' caps if caps
are already issued") this holds even when the MDS still has a 'wanted'
we dropped long ago: after a file opened for reading is closed, we may
keep only Fr and shared caps and never tell the MDS that we no longer
want Fr.

The MDS counts a client wanting Fr or a write cap as a user of the
file, so with a writer elsewhere no loner is chosen and the filelock
stays in MIX for as long as we cache the inode.  The writer has no Fb
and every write() goes to the OSDs synchronously: one "tail" of a log
file from another mount made its writer over 1000 times slower.

Send the cap message when the MDS still has Fr or a write cap in the
'wanted' of a regular file we no longer want, unless we hold Fc: the
MDS must revoke Fc before another client gets Fw, and our response to
that revoke tells it what we want.  Without that exception, reading
2000 files on a fresh mount sent 2000 more cap messages.  A file still
open but unused for caps_wanted_delay_max gets the same message.

The check a closed file is queued for at caps_wanted_delay_min now
stays owed (CEPH_I_IDLE_CHECK_BIT) when something queues the inode
elsewhere meanwhile, such as the write-back of its dirty caps or a
chmod or utime by path: 'wanted' was then dropped 62-66 s after the
close, and now 5-10 s after it.

A closed reader is still only checked at caps_wanted_delay_max, so the
writer gets Fb back about 60 s after the "tail".  Two noshare mounts on
one VM, 1 MDS, 3 OSDs, 64 byte writes on mount A, one "tail" of the
file on mount B:

  +--------+---------------+-----------------------------------+
  |        | before "tail" | after "tail"                      |
  | kernel | ops/s         | ops/s                             |
  +--------+---------------+-----------------------------------+
  | before | ~120,000      | ~85, as long as the test ran      |
  | after  | ~120,000      | ~110,000, from 60 s after "tail"  |
  +--------+---------------+-----------------------------------+

Fixes: fdac94fab799 ("ceph: skip updating 'wanted' caps if caps are already issued")
Cc: stable@vger.kernel.org # 7.4.x
Reported-by: PATRICK BÉGOU <patrick.begou@univ-grenoble-alpes.fr>
Link: https://tracker.ceph.com/issues/83627
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c  | 68 +++++++++++++++++++++++++++++++++++++++++++++++----------
 fs/ceph/super.h |  6 ++---
 2 files changed, 59 insertions(+), 15 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 8e213ca99ea8..36fe836a5639 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -606,9 +606,16 @@ static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 	if (!mdsc->stopping) {
 		spin_lock(&mdsc->cap_delay_lock);
 		if (!list_empty(&ci->i_cap_delay_list)) {
+			/*
+			 * Not moved back after caps_wanted_delay_max when
+			 * the idle check of a closed file is still owed
+			 * (see __cap_delay_requeue_idle()).
+			 */
 			if ((ci->i_ceph_flags & CEPH_I_FLUSH) ||
 			    __ceph_caps_resend(ci) ||
-			    __ceph_kick_owed(ci))
+			    __ceph_kick_owed(ci) ||
+			    (test_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags) &&
+			     !__ceph_is_file_opened(ci)))
 				goto no_change;
 			list_del_init(&ci->i_cap_delay_list);
 		}
@@ -639,14 +646,21 @@ static void __cap_delay_requeue_idle(struct ceph_mds_client *mdsc,
 
 	if (mdsc->stopping)
 		return;
+	/*
+	 * The check is owed until it is done, or the file is opened again:
+	 * wherever the inode is queued meanwhile, ceph_check_caps() queues
+	 * it here again when it takes it off a list and finds the file
+	 * still wanting its caps.
+	 */
+	set_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
 	spin_lock(&mdsc->cap_delay_lock);
 	if (!list_empty(&ci->i_cap_delay_list)) {
-		if (__ceph_caps_resend(ci)) {
-			/* ceph_check_caps() queues it once it has sent that */
-			set_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags);
-			goto no_change;
-		}
-		if (ci->i_ceph_flags & CEPH_I_FLUSH)
+		/*
+		 * Queued to send a cap message again, or to flush the
+		 * dirty caps at the next run: ceph_check_caps() queues it
+		 * once it has done that.
+		 */
+		if (__ceph_caps_resend(ci) || (ci->i_ceph_flags & CEPH_I_FLUSH))
 			goto no_change;
 		list_del_init(&ci->i_cap_delay_list);
 	}
@@ -2618,6 +2632,26 @@ bool __ceph_should_report_size(struct ceph_inode_info *ci)
 	return false;
 }
 
+/*
+ * Does the mds still think we want to read or write a file that is no
+ * longer open here, or open but not read or written for
+ * caps_wanted_delay_max (see __ceph_caps_file_wanted())?  It counts
+ * every client wanting Fr or a write cap as a user of the file, so it
+ * keeps the filelock in MIX and no other client gets Fb or Fc back.
+ * This only looks at bits the mds was told about, so reopening an
+ * inode whose caps are still issued sends no update.
+ *
+ * Not while we hold Fc, though: before another client can get Fw, the
+ * mds has to revoke Fc from us, and our response tells it what we want.
+ * So reading many files does not cost a cap message per file.
+ */
+static bool mds_wants_unused_file_caps(int issued, int mds_wanted, int want)
+{
+	if (issued & CEPH_CAP_FILE_CACHE)
+		return false;
+	return mds_wanted & ~want & (CEPH_CAP_ANY_WR | CEPH_CAP_FILE_RD);
+}
+
 /*
  * Swiss army knife function to examine currently used and wanted
  * versus held caps.  Release, flush, ack revoked caps to mds as
@@ -2887,6 +2921,15 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 				goto ack;
 		}
 
+		/*
+		 * The caps we hold may all be ones we retain, but the mds
+		 * may still think we read or write the file.  Tell it.
+		 */
+		if (S_ISREG(inode->i_mode) &&
+		    mds_wants_unused_file_caps(cap->issued, cap->mds_wanted,
+					       want))
+			goto ack;
+
 		/* things we might delay */
 		if ((cap->issued & ~retain) == 0)
 			continue;     /* nope, all good */
@@ -2975,13 +3018,14 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 	if (__ceph_is_any_real_caps(ci) &&
 	    list_empty(&ci->i_cap_delay_list)) {
 		/*
-		 * The file was closed while the inode waited for a cap
-		 * message to be sent again (see __send_cap()), and
-		 * ceph_put_fmode() left it queued for that.  If the file
+		 * The idle check of a closed file is owed (see
+		 * __cap_delay_requeue_idle()), and the inode was queued
+		 * elsewhere meanwhile: to send a cap message again (see
+		 * __send_cap()), or to flush its dirty caps.  If the file
 		 * still wants its caps, because its last read or write is
 		 * not caps_wanted_delay_min old yet, queue it for the
-		 * check when it is, as ceph_put_fmode() would have done,
-		 * not after caps_wanted_delay_max.
+		 * check when it is, as ceph_put_fmode() did, not after
+		 * caps_wanted_delay_max.
 		 */
 		unsigned long last = time_after(ci->i_last_rd, ci->i_last_wr) ?
 				     ci->i_last_rd : ci->i_last_wr;
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index c39cd600e0a3..280c40f78a61 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -786,9 +786,9 @@ static inline u64 ceph_get_truncate_pagecache_size(const struct ceph_inode_info
 					      * the deferred work completes
 					      */
 #define CEPH_I_EVICT_ON_FINAL_IPUT_BIT	(16) /* evict at the final iput() */
-#define CEPH_I_IDLE_CHECK_BIT		(17) /* closed while waiting to send a
-					      * cap message again; queue it for
-					      * the idle check after sending it
+#define CEPH_I_IDLE_CHECK_BIT		(17) /* the idle check of a closed
+					      * file is owed; queue it for that
+					      * again when queued elsewhere
 					      */
 
 #define CEPH_I_DIR_ORDERED		(1 << CEPH_I_DIR_ORDERED_BIT)

-- 
2.53.0

