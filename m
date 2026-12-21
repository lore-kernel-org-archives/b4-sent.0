From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 21 Dec 2026 09:16:22 +0100
Subject: [PATCH v4 4/5] ceph: check the caps of a closed file the MDS
 thinks we read sooner
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261221-ceph-drop-stale-wanted-v4-4-da53084d958a@clyso.com>
References: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
In-Reply-To: <20261221-ceph-drop-stale-wanted-v4-0-da53084d958a@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?PATRICK_B=C3=89GOU?= <patrick.begou@univ-grenoble-alpes.fr>, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797841116; l=4284;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=WBS2vBNbvgMkku0UdPP4eCUJ+KXQtuIaFROV+o5vAmw=;
 b=NJytqgMYwlFZUamgX9N2j/2keiJbTgGA6iLNNtyG0W6R4cxoY3DUq/uLWtJyMi1W3iO/2xnn8
 xSJUbbrmW81AvAsyohvRCAZcxOu3xaLrcmMamLZx30fngIq9WlOlZ6a
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A file closed after reading is checked again only at
caps_wanted_delay_max; the check at caps_wanted_delay_min is for files
holding write caps.  Until then the MDS keeps Fr in our 'wanted', and a
writer elsewhere stays in MIX without Fb for up to 60 s after one
"tail" of the file here.

Queue a closed regular file for the check at caps_wanted_delay_min
also when the MDS has Fr or a write cap in the 'wanted' of one of its
caps and we hold no Fc from that MDS: the files for which "ceph: tell
the MDS when a closed file no longer wants Fr or Fw" sends a message.
ceph_check_caps() does the same for such a file whose Fc was revoked
after ceph_put_fmode() left it alone.

Same test as in that patch:

  +--------------+---------------+----------------------------------+
  |              | before "tail" | after "tail"                     |
  | kernel       | ops/s         | ops/s                            |
  +--------------+---------------+----------------------------------+
  | before       | ~120,000      | ~85, as long as the test ran     |
  | that patch   | ~120,000      | ~110,000, from 60 s after "tail" |
  | this patch   | ~115,000      | ~120,000, from 10 s after "tail" |
  +--------------+---------------+----------------------------------+

Reported-by: PATRICK BÉGOU <patrick.begou@univ-grenoble-alpes.fr>
Link: https://tracker.ceph.com/issues/83627
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c | 41 ++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 40 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 36fe836a5639..6304991cc3d6 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -2652,6 +2652,26 @@ static bool mds_wants_unused_file_caps(int issued, int mds_wanted, int want)
 	return mds_wanted & ~want & (CEPH_CAP_ANY_WR | CEPH_CAP_FILE_RD);
 }
 
+/*
+ * The same for a closed file, per cap, as ceph_check_caps() looks at
+ * it: Fc from one mds does not tell another one what we want.
+ *
+ * Caller holds i_ceph_lock
+ */
+static bool __ceph_mds_wants_unused_file_caps(struct ceph_inode_info *ci)
+{
+	struct rb_node *p;
+
+	for (p = rb_first(&ci->i_caps); p; p = rb_next(p)) {
+		struct ceph_cap *cap = rb_entry(p, struct ceph_cap, ci_node);
+
+		if (mds_wants_unused_file_caps(cap->issued, cap->mds_wanted,
+					       0))
+			return true;
+	}
+	return false;
+}
+
 /*
  * Swiss army knife function to examine currently used and wanted
  * versus held caps.  Release, flush, ack revoked caps to mds as
@@ -3014,6 +3034,19 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 		goto retry; /* retake i_ceph_lock and restart our cap scan. */
 	}
 
+	/*
+	 * A closed file that ceph_put_fmode() left alone as we held Fc, and
+	 * that no longer has it, maybe revoked before the file stopped
+	 * wanting its caps: the MDS may still have Fr in our 'wanted'.
+	 * Queue it for the idle check, as ceph_put_fmode() would have.
+	 */
+	if (S_ISREG(inode->i_mode) && !__ceph_is_file_opened(ci) &&
+	    !test_bit(CEPH_I_IDLE_CHECK_BIT, &ci->i_ceph_flags) &&
+	    __ceph_mds_wants_unused_file_caps(ci))
+		__cap_delay_requeue_idle(mdsc, ci,
+					 time_after(ci->i_last_rd, ci->i_last_wr) ?
+					 ci->i_last_rd : ci->i_last_wr);
+
 	/* periodically re-calculate caps wanted by open files */
 	if (__ceph_is_any_real_caps(ci) &&
 	    list_empty(&ci->i_cap_delay_list)) {
@@ -5920,9 +5953,15 @@ void ceph_put_fmode(struct ceph_inode_info *ci, int fmode, int count)
 		 * the exclusive caps from us first when another client
 		 * looks at the file, e.g. stats a file we just created.
 		 * Check again after caps_wanted_delay_min instead.
+		 *
+		 * The same goes for a file the MDS still thinks we read:
+		 * it keeps the filelock in MIX, and a writer on another
+		 * client has no Fb, until ceph_check_caps() tells it we
+		 * don't (see mds_wants_unused_file_caps()).
 		 */
 		if (S_ISREG(ci->netfs.inode.i_mode) &&
-		    (__ceph_caps_issued(ci, NULL) & CEPH_CAP_ANY_WR))
+		    ((__ceph_caps_issued(ci, NULL) & CEPH_CAP_ANY_WR) ||
+		     __ceph_mds_wants_unused_file_caps(ci)))
 			__cap_delay_requeue_idle(mdsc, ci, jiffies);
 	}
 	spin_unlock(&ci->i_ceph_lock);

-- 
2.53.0

