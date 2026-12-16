From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 16 Dec 2026 02:57:11 +0100
Subject: [PATCH v3] ceph: only check the caps of a clean file early after
 its last close
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-ceph-cap-idle-release-clean-only-v3-1-32ede4efa051@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OQQ6CMBBFr2K6dkynNIiuvIdxMS2D1CAlLRIJ4
 e62unGnq8n/+XlvFhE5OI7iuFlE4MlF5/sUiu1G2Jb6K4OrUxZKqhIlSrA8tGBpSH3HELhjigw
 2nR58381QSCKsSCIVJBJmCNy451txvnxyfJgb2zFz86J1cfRhfv8wYd59dErib92EgNBoY8qK9
 lrX5mS7Ofqd9XeRdZP6BhZ/AFUC4sGaUmNjdKW/geu6vgB0glhjMwEAAA==
X-Change-ID: 20261010-ceph-cap-idle-release-clean-only-30aa18a01a3a
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797386234; l=13581;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=62zUHIQFolF/wzhTg0PgOBmkbPQda6tRcCm69U2P8Zg=;
 b=Lx0/MCU0Hmns8dfcE5VePcPesGSPSPNrfFrkO/cdsBqeC3frQsBda427eILvzWdv1Tix9VxTA
 cfGVexOX/6UAd4PaGXEPVGyyX21CZVJoTfOOpd4jpbP7HfZ/X2QC6sx
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 2377544a8ffe ("ceph: check the caps of a closed file after
caps_wanted_delay_min") checks the caps of every closed file
caps_wanted_delay_min after its last close.  For a file whose dirty
data is not yet written back, that check has to flush the caps first:
a second cap message and journal event per file, which made writing
many small files 13% slower.  The check at writeback completion
(ceph_put_wrbuffer_cap_refs()) flushes and gives them back in one.

So when the check comes due, leave such a file to its writeback if
the client holds BUFFER for it.  Without BUFFER the MDS file lock may
be in LOCK_MIX, which waiting for the writeback would keep up to 20s
longer (Alex Markuze); with BUFFER, a client that wants to write makes
the MDS revoke it, which starts the writeback.  Still queue the file
at close, as its writeback may complete before the check is due.

Don't skip with dirty caps to flush for ceph_write_inode()
(CEPH_I_FLUSH), a cap or snap flush to resend, or while unmounting.
Put a skipped inode back on cap_delay_list, so its caps are checked
by caps_wanted_delay_max even if the writeback has not completed, and
keep that time (CEPH_I_DELAY_FIXED): a cap in an MDS reply, a race
with that, or another close would push it back for good.
Make __cap_delay_requeue_front() reset i_hold_caps_max, or such an
inode, once flushed, holds up cap_delay_list.

mdtest on bare metal, 1 MDS, 2 BlueStore OSDs on NVMe, 4 kernel
mounts, 16 processes, medians of 2 runs.  "small files": 3901 bytes
each, one shared directory; "empty files": a directory per process.
Messages and journal events per file at the MDS.  "after" is v2 of
this patch, which skipped every file with dirty data:

  +-------------+-----------------+--------+-------+
  | workload    |                 | before | after |
  +-------------+-----------------+--------+-------+
  | small files | kops/s          |   6.64 |  7.87 |
  |             | caps msgs/file  |   1.98 |  1.09 |
  |             | journal ev/file |   2.98 |  2.09 |
  | empty files | kops/s          |  10.15 | 10.31 |
  |             | caps msgs/file  |   1.00 |  0.99 |
  |             | journal ev/file |   1.99 |  1.98 |
  +-------------+-----------------+--------+-------+

Small files were at 7.66 kops/s before 2377544a8ffe.  A fixed delay
instead does not help: 10s and 20s give 6.65 and 6.66 kops/s, 30s
7.36, and only 40s and more 7.81 and 7.88, as writeback has given the
caps back by then.

Fixes: 2377544a8ffe ("ceph: check the caps of a closed file after caps_wanted_delay_min")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
A follow-up to "ceph: check the caps of a closed file after
caps_wanted_delay_min", which is already in the testing branch: it
checks the caps of files with dirty data early as well, which costs
the MDS a second cap message and journal event per file and made
writing many small files 13% slower in mdtest.  This brings it back,
see the numbers in the commit message.

v3 leaves a file to its writeback only while the client holds BUFFER
for it.  Alex pointed out in his review of v2 that a file dirtied
through a shared mapping while the MDS file lock is in LOCK_MIX (WR
without BUFFER) then kept the lock in LOCK_MIX until its writeback,
and that a write another client fsyncs in that window can be
overwritten.  Both are back to what the testing branch does (T1, T2
in the commit message).  The overwrite itself can happen without
this patch as well, while the lock is in LOCK_MIX, and is left for a
separate discussion.

Link to v1 of that patch: https://patch.msgid.link/20261008-ceph-cap-idle-release-v1-1-86e7a8bf36d0@clyso.com
---
Changes in v3:
- Leave a file with dirty data to its writeback only while BUFFER is
  issued; without it the MDS file lock may be in LOCK_MIX, which v2
  kept up to about 20s longer (Alex Markuze).
- Don't skip the check with CEPH_I_FLUSH set, a cap or snap flush to
  send again, or while unmounting.
- Put a skipped inode back on cap_delay_list, so that its caps are
  checked by caps_wanted_delay_max even if its writeback has not
  completed (v2 did not check them at all with periodic writeback
  off), and keep that time against later requeues
  (CEPH_I_DELAY_FIXED).
- Make __cap_delay_requeue_front() reset i_hold_caps_max, so an inode
  put back above no longer holds up cap_delay_list once its flush is
  done.
- Link to v2: https://patch.msgid.link/20261203-ceph-cap-idle-release-clean-only-v2-1-19cb641fb484@clyso.com

Changes in v2:
- Queue a file with dirty data at its last close again, and skip it in
  check_delayed_caps_list() only if it is still under writeback by
  then.  v1 left it out at close, so when its writeback completed
  within caps_wanted_delay_min of the close (e.g. fsync() or sync()
  around the close), the check at writeback completion still found the
  caps wanted, and they were given back only after
  caps_wanted_delay_max: about 65s instead of 5-10s (Alex Markuze).
- Link to v1: https://patch.msgid.link/20261201-ceph-cap-idle-release-clean-only-v1-1-f4bb68a744db@clyso.com
---
 fs/ceph/caps.c  | 109 +++++++++++++++++++++++++++++++++++++++++++++++++++++---
 fs/ceph/super.h |   4 +++
 2 files changed, 108 insertions(+), 5 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index cc8748f7e0bd..56a489320e15 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -510,7 +510,9 @@ static void __cap_set_timeouts(struct ceph_mds_client *mdsc,
 /*
  * (Re)queue cap at the end of the delayed cap release list.
  *
- * If I_FLUSH is set, leave the inode at the front of the list.
+ * If I_FLUSH is set, leave the inode at the front of the list.  If
+ * I_DELAY_FIXED is set, leave it where it is: its check must not be put
+ * off by later requeues (see leave_idle_check_to_writeback()).
  *
  * Caller holds i_ceph_lock
  *    -> we take mdsc->cap_delay_lock
@@ -526,10 +528,12 @@ static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 	if (!mdsc->stopping) {
 		spin_lock(&mdsc->cap_delay_lock);
 		if (!list_empty(&ci->i_cap_delay_list)) {
-			if (ci->i_ceph_flags & CEPH_I_FLUSH)
+			if (ci->i_ceph_flags &
+			    (CEPH_I_FLUSH | CEPH_I_DELAY_FIXED))
 				goto no_change;
 			list_del_init(&ci->i_cap_delay_list);
 		}
+		clear_bit(CEPH_I_DELAY_FIXED_BIT, &ci->i_ceph_flags);
 		__cap_set_timeouts(mdsc, ci);
 		list_add_tail(&ci->i_cap_delay_list, &mdsc->cap_delay_list);
 no_change:
@@ -537,6 +541,38 @@ static void __cap_delay_requeue(struct ceph_mds_client *mdsc,
 	}
 }
 
+/*
+ * Leave the early cap check of a closed file to its writeback?
+ *
+ * While dirty data is buffered under BUFFER, the check at
+ * caps_wanted_delay_min gives back the caps the file was opened for
+ * except BUFFER and CACHE, and flushes the dirty caps.  BUFFER then takes
+ * a second cap message and a second inode update in the MDS journal when
+ * the writeback completes.  The check at writeback completion
+ * (ceph_put_wrbuffer_cap_refs()) usually does all of it in one message.
+ *
+ * Only do so while BUFFER is issued.  Dirty pages without it (stored
+ * through a shared mapping while other clients write the file too, the
+ * MDS file lock in LOCK_MIX; BUFFER being revoked; LAZYIO standing in
+ * for it) must not hold up the check: the MDS can leave LOCK_MIX only
+ * once this client gives WR back.  With BUFFER issued the file lock is
+ * not in LOCK_MIX, and a client that wants to write makes the MDS revoke
+ * BUFFER, which starts the writeback.
+ *
+ * Not while a cap or snap flush is waiting to be sent again, which the
+ * check does on its way.
+ *
+ * Caller holds i_ceph_lock.
+ */
+static bool __idle_check_left_to_writeback(struct ceph_mds_client *mdsc,
+					   struct ceph_inode_info *ci)
+{
+	return !mdsc->stopping && ci->i_wrbuffer_ref &&
+	       !(ci->i_ceph_flags & (CEPH_I_KICK_FLUSH | CEPH_I_FLUSH_SNAPS |
+				     CEPH_I_FLUSH_FORCE)) &&
+	       (__ceph_caps_issued(ci, NULL) & CEPH_CAP_FILE_BUFFER);
+}
+
 /*
  * Queue the inode of a file that was just closed for a cap check
  * caps_wanted_delay_min seconds from now, when __ceph_caps_file_wanted()
@@ -558,8 +594,18 @@ static void __cap_delay_requeue_idle(struct ceph_mds_client *mdsc,
 	if (!list_empty(&ci->i_cap_delay_list)) {
 		if (ci->i_ceph_flags & CEPH_I_FLUSH)
 			goto no_change;
+		/*
+		 * The check of an earlier close was left to the writeback,
+		 * and this one would be too: keep the time it got, or
+		 * closing the file again and again would put it off for
+		 * good.
+		 */
+		if ((ci->i_ceph_flags & CEPH_I_DELAY_FIXED) &&
+		    __idle_check_left_to_writeback(mdsc, ci))
+			goto no_change;
 		list_del_init(&ci->i_cap_delay_list);
 	}
+	clear_bit(CEPH_I_DELAY_FIXED_BIT, &ci->i_ceph_flags);
 	/*
 	 * Round up, so that the check does not come before the last
 	 * read or write is caps_wanted_delay_min seconds old.
@@ -586,8 +632,15 @@ static void __cap_delay_requeue_front(struct ceph_mds_client *mdsc,
 	doutc(mdsc->fsc->client, "%p %llx.%llx\n", inode, ceph_vinop(inode));
 	spin_lock(&mdsc->cap_delay_lock);
 	set_bit(CEPH_I_FLUSH_BIT, &ci->i_ceph_flags);
+	clear_bit(CEPH_I_DELAY_FIXED_BIT, &ci->i_ceph_flags);
 	if (!list_empty(&ci->i_cap_delay_list))
 		list_del_init(&ci->i_cap_delay_list);
+	/*
+	 * It is due now.  Left at a later time, it would hold up
+	 * everything behind it on the list until then, once another
+	 * cap check has flushed the dirty caps and cleared I_FLUSH.
+	 */
+	ci->i_hold_caps_max = jiffies;
 	list_add(&ci->i_cap_delay_list, &mdsc->cap_delay_list);
 	spin_unlock(&mdsc->cap_delay_lock);
 }
@@ -5015,6 +5068,45 @@ void ceph_handle_caps(struct ceph_mds_session *session,
 	goto out;
 }
 
+/*
+ * Leave the early cap check of a closed file to its writeback, if
+ * __idle_check_left_to_writeback() says so.
+ *
+ * Put the inode back on cap_delay_list, so that its caps still get
+ * checked about caps_wanted_delay_max later if the writeback does not
+ * come (e.g. periodic writeback turned off).  Keep that time
+ * (I_DELAY_FIXED): the MDS still has the old wanted caps, so every cap
+ * it sends for the inode in a reply would requeue the inode and could
+ * put the check off for good.  Another close keeps it as well, see
+ * __cap_delay_requeue_idle().
+ */
+static bool leave_idle_check_to_writeback(struct ceph_mds_client *mdsc,
+					  struct ceph_inode_info *ci)
+{
+	bool ret;
+
+	spin_lock(&ci->i_ceph_lock);
+	ret = __idle_check_left_to_writeback(mdsc, ci);
+	if (ret) {
+		spin_lock(&mdsc->cap_delay_lock);
+		if (list_empty(&ci->i_cap_delay_list)) {
+			__cap_set_timeouts(mdsc, ci);
+			set_bit(CEPH_I_DELAY_FIXED_BIT, &ci->i_ceph_flags);
+			list_add_tail(&ci->i_cap_delay_list,
+				      &mdsc->cap_delay_list);
+		} else if (!(ci->i_ceph_flags & CEPH_I_FLUSH)) {
+			/*
+			 * A new close or a requeue queued it meanwhile:
+			 * keep that time.  A flush comes first anyway.
+			 */
+			set_bit(CEPH_I_DELAY_FIXED_BIT, &ci->i_ceph_flags);
+		}
+		spin_unlock(&mdsc->cap_delay_lock);
+	}
+	spin_unlock(&ci->i_ceph_lock);
+	return ret;
+}
+
 /*
  * Process the expired end of one delayed cap list, whose entries were
  * queued @hold jiffies before they expire.
@@ -5060,9 +5152,15 @@ static unsigned long check_delayed_caps_list(struct ceph_mds_client *mdsc,
 				    CHECK_CAPS_FLUSH : 0;
 
 			spin_unlock(&mdsc->cap_delay_lock);
-			doutc(cl, "on %p %llx.%llx\n", inode,
-			      ceph_vinop(inode));
-			ceph_check_caps(ci, flags);
+			if (!flags && list == &mdsc->cap_idle_delay_list &&
+			    leave_idle_check_to_writeback(mdsc, ci)) {
+				doutc(cl, "skip %p %llx.%llx with dirty data\n",
+				      inode, ceph_vinop(inode));
+			} else {
+				doutc(cl, "on %p %llx.%llx\n", inode,
+				      ceph_vinop(inode));
+				ceph_check_caps(ci, flags);
+			}
 			iput(inode);
 			spin_lock(&mdsc->cap_delay_lock);
 		}
@@ -5277,6 +5375,7 @@ int ceph_drop_caps_for_unlink(struct inode *inode)
 			      ceph_vinop(inode));
 			spin_lock(&mdsc->cap_delay_lock);
 			set_bit(CEPH_I_FLUSH_BIT, &ci->i_ceph_flags);
+			clear_bit(CEPH_I_DELAY_FIXED_BIT, &ci->i_ceph_flags);
 			if (!list_empty(&ci->i_cap_delay_list))
 				list_del_init(&ci->i_cap_delay_list);
 			list_add_tail(&ci->i_cap_delay_list,
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index 978dd7be1778..2fb38feb1a09 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -771,6 +771,9 @@ static inline u64 ceph_get_truncate_pagecache_size(const struct ceph_inode_info
 					      * the deferred work completes
 					      */
 #define CEPH_I_EVICT_ON_FINAL_IPUT_BIT	(16) /* evict at the final iput() */
+#define CEPH_I_DELAY_FIXED_BIT		(17) /* keep the time of the queued
+					      * cap check
+					      */
 
 #define CEPH_I_DIR_ORDERED		(1 << CEPH_I_DIR_ORDERED_BIT)
 #define CEPH_I_FLUSH			(1 << CEPH_I_FLUSH_BIT)
@@ -784,6 +787,7 @@ static inline u64 ceph_get_truncate_pagecache_size(const struct ceph_inode_info
 #define CEPH_I_ASYNC_CREATE		(1 << CEPH_I_ASYNC_CREATE_BIT)
 #define CEPH_I_SHUTDOWN			(1 << CEPH_I_SHUTDOWN_BIT)
 #define CEPH_I_FLUSH_FORCE		(1 << CEPH_I_FLUSH_FORCE_BIT)
+#define CEPH_I_DELAY_FIXED		(1 << CEPH_I_DELAY_FIXED_BIT)
 
 /*
  * Masks of ceph inode work.

---
base-commit: 3f90412e989cb381d4bf96260468f5c7b2d08655
change-id: 20261010-ceph-cap-idle-release-clean-only-30aa18a01a3a

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

