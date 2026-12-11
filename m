From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Fri, 11 Dec 2026 01:49:30 +0100
Subject: [PATCH] ntfs: reject invalid compression units in attribute inodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-ntfs-sparse-cu-fix-v1-1-67ffcc84a73b@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMSw7CMAwFr1J5jQWOWn5XQSzi1KVmEao4RZWq3
 p2kLOfpzaxgklQM7s0KSb5q+okF6NBAGH18CWpfGNzJnYkcIbcY82Bok08mGGYcdMGOr7eOLq2
 TnqG4U5Iy793H888281tCrrH6YF9sTj6GsU61edzDUZYM2/YDPam7cJoAAAA=
X-Change-ID: 20261121-b4-ntfs-sparse-cu-fix-5b8951742edb
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=7122;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=rWi1hAWlYVYlpMIKs1thpNN3zFnz82W5c0ZNz+bJOHs=;
 b=kA0DAAoWcwdpo3piFP8ByyZiAGsbSJmgPjM7KBqSSj9ZGiTVGQZE8Dwg1GABmSVw/v2VGs+Vw
 oh1BAAWCgAdFiEEiP/YVExU9vKmXiqOcwdpo3piFP8FAmsbSJkACgkQcwdpo3piFP8q3gEA38Tn
 LPWk64CPmgjUBul1KdFrJvtG3dmw9p2ay73dI4MBAMQy97VVNggbrN/7a2d0zYxVl/7ES+0bkVu
 5U896wQMI
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_read_locked_inode() accepts only 0, the volume's sparse unit
or the standard compression unit (4) as the compression unit
of a sparse, uncompressed unnamed $DATA attribute.
ntfs_read_locked_attr_inode(), which sets up named streams and the other
attribute inodes, does not check the value of a sparse attribute at all
before using it as a shift count:

	ni->itype.compressed.block_size = 1U <<
			(a->data.non_resident.compression_unit +
			 vol->cluster_size_bits);
	...
	ni->itype.compressed.block_clusters = 1U <<
			a->data.non_resident.compression_unit;

A corrupted or crafted image with a sparse named stream whose
compression unit is, for example, 20 on a volume with 4 KiB clusters,
or 200 on any volume, makes these shifts exceed the width of the type.
On ntfs-next, with 20 and then 200:

  UBSAN: shift-out-of-bounds in fs/ntfs/inode.c:1561:42
  shift exponent 32 is too large for 32-bit type 'unsigned int'

  UBSAN: shift-out-of-bounds in fs/ntfs/inode.c:1566:46
  shift exponent 200 is too large for 32-bit type 'unsigned int'

Without UBSAN the shifts are undefined behaviour and leave meaningless
compression block sizes in the inode. The same value in the unnamed
stream of the same file is refused with "Found non-standard compression
unit", so the outcome depends only on which stream carries it.
Reproduced with crafted images that store compression units from 0 to 4,
20, 31 and 200 in a named and in an unnamed sparse stream.

Move the sparse check into a helper and use it for attribute inodes too.
The values found on valid volumes (4 from Windows and ntfs-3g, 0 from
ntfs3 and this driver, the volume's sparse unit) are still accepted.

Unlike ntfs_read_locked_inode() and ntfs_read_locked_index_inode(),
ntfs_read_locked_attr_inode() logs -EOPNOTSUPP as a corrupt inode and
calls NVolSetErrors() for it. That keeps the volume marked dirty and
blocks a read-write remount, but only when the refusal hits an attribute
inode such as a named stream. Treat -EOPNOTSUPP there like the other two
do. Besides the new check, only the compressed-attribute check right
above it returns -EOPNOTSUPP.

The hunk in ntfs_read_locked_inode() changes the check that
commit 87a548005f7a ("ntfs: accept standard sparse compression unit")
extended, so a backport needs that commit first.

Fixes: 1e9ea7e04472 ("Revert "fs: Remove NTFS classic"")
Cc: stable@vger.kernel.org # 7.3.x: 87a548005f7a: ntfs: accept standard sparse compression unit
Cc: stable@vger.kernel.org # 7.3.x
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
Tested on ntfs-next 4c99144c5e44, debug build with UBSAN. The sparse_cu_crafted reproducer [1] mounts crafted images with compression units 0 to 4, 20, 31 and 200 in a named and in an unnamed sparse stream, on 4 KiB and 64 KiB clusters. On ntfs-next it triggers the two UBSAN shift-out-of-bounds warnings above (UBSAN reports each shift once). With this patch there is no UBSAN report. In both streams 0, 4 and the volume's sparse unit are accepted and the other values are refused, and a read-write mount and unmount does not leave the volume dirty. The other fs/ntfs reproducers in the same repository show no regressions.

[1] https://github.com/xerrni/linux-ntfs/blob/03b1e1d92c03/tests/sparse_cu_crafted.sh
---
 fs/ntfs/inode.c | 48 +++++++++++++++++++++++++++++++-----------------
 1 file changed, 31 insertions(+), 17 deletions(-)

diff --git a/fs/ntfs/inode.c b/fs/ntfs/inode.c
index 3aac1d7d310..3ab6e99f7fd 100644
--- a/fs/ntfs/inode.c
+++ b/fs/ntfs/inode.c
@@ -729,6 +729,28 @@ static bool ntfs_non_resident_sizes_inconsistent(struct inode *vi,
 	return true;
 }
 
+/*
+ * A sparse attribute that is not compressed may have a compression unit of 0,
+ * the per-volume sparse unit, or the standard compression unit, which Windows
+ * stores in sparse attributes even when the data is not compressed.  Reject
+ * anything else before a compression block size is derived from it.
+ */
+static bool ntfs_sparse_compression_unit_invalid(struct inode *vi,
+						 const struct attr_record *a)
+{
+	struct ntfs_volume *vol = NTFS_I(vi)->vol;
+	u8 cu = a->data.non_resident.compression_unit;
+
+	if (!cu || cu == vol->sparse_compression_unit ||
+	    cu == STANDARD_COMPRESSION_UNIT)
+		return false;
+
+	ntfs_error(vi->i_sb,
+		   "Found non-standard compression unit (%u instead of 0, %d, or %d).  Cannot handle this.",
+		   cu, vol->sparse_compression_unit, STANDARD_COMPRESSION_UNIT);
+	return true;
+}
+
 /*
  * ntfs_read_locked_inode - read an inode from its device
  * @vi:		inode to read
@@ -1245,26 +1267,12 @@ static int ntfs_read_locked_inode(struct inode *vi)
 					goto unm_err_out;
 				}
 
-				/*
-				 * Windows stores the standard compression unit in
-				 * sparse attributes even when the data is not compressed.
-				 */
 				if (NInoSparse(ni) &&
-				    a->data.non_resident.compression_unit &&
-				    a->data.non_resident.compression_unit !=
-				     vol->sparse_compression_unit &&
-				    a->data.non_resident.compression_unit !=
-				     STANDARD_COMPRESSION_UNIT) {
-					ntfs_error(vi->i_sb,
-						   "Found non-standard compression unit (%u instead of 0, %d, or %d).  Cannot handle this.",
-						   a->data.non_resident.compression_unit,
-						   vol->sparse_compression_unit,
-						   STANDARD_COMPRESSION_UNIT);
+				    ntfs_sparse_compression_unit_invalid(vi, a)) {
 					err = -EOPNOTSUPP;
 					goto unm_err_out;
 				}
 
-
 				if (a->data.non_resident.compression_unit) {
 					ni->itype.compressed.block_size = 1U <<
 							(a->data.non_resident.compression_unit +
@@ -1557,6 +1565,11 @@ static int ntfs_read_locked_attr_inode(struct inode *base_vi, struct inode *vi)
 				err = -EOPNOTSUPP;
 				goto unm_err_out;
 			}
+			if (NInoSparse(ni) &&
+			    ntfs_sparse_compression_unit_invalid(vi, a)) {
+				err = -EOPNOTSUPP;
+				goto unm_err_out;
+			}
 			if (a->data.non_resident.compression_unit) {
 				ni->itype.compressed.block_size = 1U <<
 						(a->data.non_resident.compression_unit +
@@ -1612,12 +1625,13 @@ static int ntfs_read_locked_attr_inode(struct inode *base_vi, struct inode *vi)
 		ntfs_attr_put_search_ctx(ctx);
 	unmap_mft_record(base_ni);
 err_out:
-	if (err != -ENOENT && err != -EINTR && err != -ERESTARTSYS)
+	if (err != -ENOENT && err != -EOPNOTSUPP && err != -EINTR &&
+	    err != -ERESTARTSYS)
 		ntfs_error(vol->sb,
 			"Failed with error code %i while reading attribute inode (mft_no 0x%llx, type 0x%x, name_len %i).  Marking corrupt inode and base inode 0x%llx as bad.  Run chkdsk.",
 			err, ni->mft_no, ni->type, ni->name_len,
 			base_ni->mft_no);
-	if (err != -ENOENT && err != -ENOMEM &&
+	if (err != -ENOENT && err != -EOPNOTSUPP && err != -ENOMEM &&
 	    err != -EINTR && err != -ERESTARTSYS)
 		NVolSetErrors(vol);
 	return err;

---
base-commit: 4c99144c5e44ef57c3f620b0e0451f6e61780800
change-id: 20261121-b4-ntfs-sparse-cu-fix-5b8951742edb

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

