From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 08:26:46 +0900
Subject: [PATCH] xfs: fix extent size hint checks for freed realtime inodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-free-inode-hint-v1-1-c9c815d65256@samsung.com>
X-B4-Tracking: v=1; b=H4sIADWqLWsC/x2MywqAIBAAfyX23EJrD6lfiQ5Wa+5FQyOC8N+Tj
 jMw80LiKJxgql6IfEuS4AtQXcHmjD8YZS8MqlEDKdXjYxPayMX7sDM68Rf2oyYmMrpbWyjlGdn
 K81/nJecPPYbD2GUAAAA=
To: Carlos Maiolino <cem@kernel.org>
Cc: linux-xfs@vger.kernel.org, Dave Chinner <dgc@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798154805; l=2539;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=RaXMnxj7RueAp1wwTgjM4ifU48eOtive9TtjoAMJZ/g=;
 b=xTlQcA1umY7e2C7VocjtrVdi1YWS+7XmJtxTv5BieL+cCs0ww/el11tabCYNhAo5q6zdKPkKP
 mxsaaib5WvuD0V15Nizw/c0p0cGJXl/QFDfl29QLSDLLNodI3k/tRpv
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Freeing a realtime inode clears the realtime flag but keeps the data and
CoW extent size hints. If a hint is larger than half an AG, the inode
verifier then rejects the free inode. Log recovery fails with "Bad
dinode after recovery" and the filesystem can't be mounted. A V4
filesystem shuts down when the inode is reused after a remount.

Nothing uses the hints of a free inode, so stop checking them.

Fixes: 7d71a671a2d9 ("xfs: verify extent size hint is valid in inode verifier")
Fixes: 4de1a7ba4171 ("xfs: apply rt extent alignment constraints to CoW extsize hint")
Cc: stable@vger.kernel.org # v4.18
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Reproducer, on a 1 GiB data device with 4 AGs and a realtime device:

  xfs_io -R -f -c "extsize 256m" $mnt/f
  rm $mnt/f
  xfs_spaceman -c "prealloc -s" $mnt	# waits for inode inactivation
  xfs_io -x -c "shutdown -f" $mnt
  umount $mnt; mount -o rtdev=$rtdev $dev $mnt

xfs_repair has the same check through libxfs. After a clean unmount it
reports "free inode N contains errors" for such an inode. A new xfs test
follows separately.

Without the patch the mount fails for extsize on V4 and V5, and for
cowextsize on V5 with realtime reflink. With it all of them mount, and V4
reuses the freed inode. No new failures in fstests -g auto, with and
without a realtime device.
---
 fs/xfs/libxfs/xfs_inode_buf.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/libxfs/xfs_inode_buf.c b/fs/xfs/libxfs/xfs_inode_buf.c
index 8c9d296ebf..a981695fff 100644
--- a/fs/xfs/libxfs/xfs_inode_buf.c
+++ b/fs/xfs/libxfs/xfs_inode_buf.c
@@ -884,7 +884,10 @@ xfs_inode_validate_extsize(
 		return __this_address;
 
 	/* free inodes get flags set to zero but extsize remains */
-	if (mode && !(hint_flag || inherit_flag) && extsize != 0)
+	if (!mode)
+		return NULL;
+
+	if (!(hint_flag || inherit_flag) && extsize != 0)
 		return __this_address;
 
 	if (extsize_bytes % blocksize_bytes)
@@ -956,7 +959,10 @@ xfs_inode_validate_cowextsize(
 		return __this_address;
 
 	/* free inodes get flags set to zero but cowextsize remains */
-	if (mode && !hint_flag && cowextsize != 0)
+	if (!mode)
+		return NULL;
+
+	if (!hint_flag && cowextsize != 0)
 		return __this_address;
 
 	if (cowextsize_bytes % blocksize_bytes)

---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261225-xfs-free-inode-hint-5971e11a74b3

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

