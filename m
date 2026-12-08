From: Xiubo Li <xiubo.li@clyso.com>
Date: Tue, 08 Dec 2026 09:29:03 +0100
Subject: [PATCH v2 3/4] ceph: tell the MDS when a closed file no longer
 wants Fr or Fw
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261208-ceph-drop-stale-wanted-v2-3-b18e1efea946@clyso.com>
References: <20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com>
In-Reply-To: <20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, 
 =?utf-8?q?PATRICK_B=C3=89GOU?= <patrick.begou@univ-grenoble-alpes.fr>, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796718549; l=4218;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=VOKPp4uLBaOXB2APA36X9OOfSyX1ICtmQcf2+PBy3jA=;
 b=384vjppERHITQeZ70AMPOp9gOnn4HLVyC/JUb6EOrLPofYhXG+5yuXFfU5TLUfqrefAHDNon7
 QGl7dnM1PVoBVa5VvyzBbWVqCEc14qUFs7UD0m+e/DPgKIjyQYxNzW4
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_check_caps() skips a cap whose issued caps are all ones we retain.
Since commit fdac94fab799 ("ceph: skip updating 'wanted' caps if caps
are already issued") this holds even when the MDS still has a 'wanted'
mask we dropped long ago.  After a file opened for reading is closed,
we may keep the inode with only Fr and shared caps issued, and then
never tell the MDS that we no longer want Fr.

The MDS counts every client wanting Fr or a write cap as a user of the
file.  If another client keeps the file open for writing, no loner is
chosen and the filelock stays in MIX for as long as we keep the inode
cached.  The writer has no Fb, so every write() goes to the OSDs
synchronously.  A single "tail" of a log file from a second mount made
the writer of that file over 1000 times slower until the reader
dropped its caches.

Send the cap message when the MDS still has Fr or a write cap in the
'wanted' mask of a regular file that we no longer want, unless we hold
Fc.  The MDS has to revoke Fc from us before another client can get
Fw, and our response to that revoke tells it what we want, so these
files need no message of their own.  Without this exception, reading
2000 files by path on a fresh mount sent 2000 more cap messages to the
MDS; with it, none.  Reopening an inode whose caps are still issued
tells the MDS nothing, as before, so this does not bring back the two
messages the commit above avoided.

The closed file is only checked again at caps_wanted_delay_max, so the
writer gets Fb back about 60 s after the "tail".  Two noshare mounts
on one VM, 1 MDS, 3 OSDs, 64 byte writes on mount A, one "tail" of the
file on mount B:

  +--------+---------------+-----------------------------------+
  |        | before "tail" | after "tail"                      |
  | kernel | ops/s         | ops/s                             |
  +--------+---------------+-----------------------------------+
  | before | ~120,000      | ~85, as long as the test ran      |
  | after  | ~120,000      | ~110,000, from 60 s after "tail"  |
  +--------+---------------+-----------------------------------+

Fixes: fdac94fab799 ("ceph: skip updating 'wanted' caps if caps are already issued")
Cc: stable@vger.kernel.org
Reported-by: PATRICK BÉGOU <patrick.begou@univ-grenoble-alpes.fr>
Link: https://tracker.ceph.com/issues/83627
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c | 28 ++++++++++++++++++++++++++++
 1 file changed, 28 insertions(+)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 2879f8d12c9f..8f863db9c4c9 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -2211,6 +2211,25 @@ bool __ceph_should_report_size(struct ceph_inode_info *ci)
 	return false;
 }
 
+/*
+ * Does the mds still think we want to read or write a file that is no
+ * longer open here?  It counts every client wanting Fr or a write cap as
+ * a user of the file, so it keeps the filelock in MIX and no other
+ * client gets Fb or Fc back.  This only looks at bits the mds was told
+ * about, so reopening an inode whose caps are still issued sends no
+ * update.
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
@@ -2460,6 +2479,15 @@ void ceph_check_caps(struct ceph_inode_info *ci, int flags)
 				goto ack;
 		}
 
+		/*
+		 * The caps we hold may all be ones we retain, but the mds
+		 * may still think we read or write the file.  Tell it.
+		 */
+		if (!S_ISDIR(inode->i_mode) &&
+		    mds_wants_unused_file_caps(cap->issued, cap->mds_wanted,
+					       want))
+			goto ack;
+
 		/* things we might delay */
 		if ((cap->issued & ~retain) == 0)
 			continue;     /* nope, all good */

-- 
2.53.0

