From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 16 Dec 2026 02:58:07 +0100
Subject: [PATCH v3 4/4] ceph: check the caps of a closed file the MDS
 thinks we read sooner
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-ceph-drop-stale-wanted-v3-4-326f3996b5af@clyso.com>
References: <20261216-ceph-drop-stale-wanted-v3-0-326f3996b5af@clyso.com>
In-Reply-To: <20261216-ceph-drop-stale-wanted-v3-0-326f3996b5af@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?PATRICK_B=C3=89GOU?= <patrick.begou@univ-grenoble-alpes.fr>, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797386296; l=2893;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=+fxzN0ivwwlR/gZ2chtBntXRP/ae7mW0Gwwmiz1fwR0=;
 b=Z0UEFT1hTqy1M1+WDraDjOqQgxwofe5BNUcZHW8+h89OdC5ZPrC9ykrif5i+5KrqsHQAJdMXv
 EJsbmNlftHbCJmTUycePy8S+cxmbUc/0Wh4STtqCdQDSIJh6m1lwl4q
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A file closed after reading is checked again at caps_wanted_delay_max
only: the earlier check at caps_wanted_delay_min is for files that
hold write caps.  Until then the MDS still has Fr in our 'wanted'
mask, so if another client is writing the file, the filelock stays
in MIX and that writer has no Fb for up to 60 s after a single "tail"
of the file here.

Queue a closed regular file for the check at caps_wanted_delay_min
also when we hold no Fc and the MDS has Fr or a write cap in the
'wanted' mask of one of its caps: the files for which "ceph: tell the
MDS when a closed file no longer wants Fr or Fw" sends a message.
The check then sends the one cap message that tells the MDS we no
longer want them; it would send the same message at
caps_wanted_delay_max anyway.  A file opened without asking the MDS
(caps already issued) is not affected.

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
 fs/ceph/caps.c | 16 +++++++++++++---
 1 file changed, 13 insertions(+), 3 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 8ccfa5ac446c..db02e081ffd9 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -5599,10 +5599,20 @@ void ceph_put_fmode(struct ceph_inode_info *ci, int fmode, int count)
 		 * the exclusive caps from us first when another client
 		 * looks at the file, e.g. stats a file we just created.
 		 * Check again after caps_wanted_delay_min instead.
+		 *
+		 * The same goes for a file the MDS still thinks we read:
+		 * it keeps the filelock in MIX, and a writer on another
+		 * client has no Fb, until ceph_check_caps() tells it we
+		 * don't (see mds_wants_unused_file_caps()).
 		 */
-		if (S_ISREG(ci->netfs.inode.i_mode) &&
-		    (__ceph_caps_issued(ci, NULL) & CEPH_CAP_ANY_WR))
-			__cap_delay_requeue_idle(mdsc, ci, jiffies);
+		if (S_ISREG(ci->netfs.inode.i_mode)) {
+			int issued = __ceph_caps_issued(ci, NULL);
+			int mds_wanted = __ceph_caps_mds_wanted(ci, false);
+
+			if ((issued & CEPH_CAP_ANY_WR) ||
+			    mds_wants_unused_file_caps(issued, mds_wanted, 0))
+				__cap_delay_requeue_idle(mdsc, ci, jiffies);
+		}
 	}
 	spin_unlock(&ci->i_ceph_lock);
 }

-- 
2.53.0

