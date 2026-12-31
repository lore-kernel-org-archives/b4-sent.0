From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:40 +0100
Subject: [PATCH 11/11] ceph: keep i_ceph_lock from putting the last cap ref
 to ceph_check_caps()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-11-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=3287;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=J+OM6SPsQ2CwK2+NUlTT9FdiENn2SRo2BfAkDhfHyug=;
 b=ud46u/TKYOo61ssf9Tq8OkLwwF7jMzZ+FxLugAEZmvC1mw7uQHxe/cMz8TY8B9CRtxxV60TJT
 GNbmLPACA1gCWeAjGj7TtyIM7+AbSNnh6gIMgkEL+EF42vZrR3Fb/eK
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the last reference to a cap is put, __ceph_put_cap_refs() drops
i_ceph_lock and calls ceph_check_caps(), which takes it again at once.
That is what every read and write of a file with no other I/O in flight
does.

Let ceph_check_caps() take the lock and call __ceph_check_caps(), which
wants it held and drops it, and call that one directly from
__ceph_put_cap_refs().  The checks are the same, only that nothing can
change any more between the put and the check.  The asynchronous variant
still queues the work after dropping the lock.

A cached read of 4 KiB takes 2618 instead of 2640 instructions in the
kernel.  How fast it is depends as much on where the linker puts the code:
one and the same source gives 643 to 685 kops/s if only the link order of
fs/ceph is shuffled.  The mean over eight such orders, one thread, release
kernel, in kops/s, with the 95% range of the change:

                 before  after
read, own file    682.5  689.9  +1.1%  [-0.4%, +2.6%]
read, shared      684.9  702.0  +2.5%  [+1.2%, +3.7%]

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c | 25 +++++++++++++++++++------
 1 file changed, 19 insertions(+), 6 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 8676f7f69ff6..ee4a17532db4 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -2363,8 +2363,11 @@ bool __ceph_should_report_size(struct ceph_inode_info *ci)
  *    further delay.
  *  CHECK_CAPS_FLUSH_FORCE - we should flush any caps immediately, without
  *    further delay.
+ *
+ * Called with i_ceph_lock held, drops it.
  */
-void ceph_check_caps(struct ceph_inode_info *ci, int flags)
+static void __ceph_check_caps(struct ceph_inode_info *ci, int flags)
+	__releases(&ci->i_ceph_lock)
 {
 	struct inode *inode = &ci->netfs.inode;
 	struct ceph_mds_client *mdsc = ceph_sb_to_mdsc(inode->i_sb);
@@ -2381,7 +2384,8 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 	bool queue_writeback = false;
 	struct ceph_mds_session *session = NULL;
 
-	spin_lock(&ci->i_ceph_lock);
+	lockdep_assert_held(&ci->i_ceph_lock);
+
 	if (ci->i_ceph_flags & CEPH_I_ASYNC_CREATE) {
 		set_bit(CEPH_I_ASYNC_CHECK_CAPS_BIT, &ci->i_ceph_flags);
 
@@ -2667,6 +2671,12 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 		ceph_queue_invalidate(inode);
 }
 
+void ceph_check_caps(struct ceph_inode_info *ci, int flags)
+{
+	spin_lock(&ci->i_ceph_lock);
+	__ceph_check_caps(ci, flags);
+}
+
 /*
  * Try to flush dirty caps back to the auth mds.
  */
@@ -3765,16 +3775,19 @@ static void __ceph_put_cap_refs(struct ceph_inode_info *ci, int had,
 			flushsnaps = 1;
 		wake = 1;
 	}
-	spin_unlock(&ci->i_ceph_lock);
 
 	doutc(cl, "%p %llx.%llx had %s%s%s\n", inode, ceph_vinop(inode),
 	      ceph_cap_string(had), last ? " last" : "", put ? " put" : "");
 
+	/* every read ends here: do not drop the lock just to take it again */
+	if (last && mode == PUT_CAP_REFS_SYNC)
+		__ceph_check_caps(ci, 0);
+	else
+		spin_unlock(&ci->i_ceph_lock);
+
 	switch (mode) {
 	case PUT_CAP_REFS_SYNC:
-		if (last)
-			ceph_check_caps(ci, 0);
-		else if (flushsnaps)
+		if (!last && flushsnaps)
 			ceph_flush_snaps(ci, NULL);
 		break;
 	case PUT_CAP_REFS_ASYNC:

-- 
2.53.0

