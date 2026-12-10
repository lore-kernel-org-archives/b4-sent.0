From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Thu, 10 Dec 2026 11:22:50 +0700
Subject: [PATCH v2] ceph: do not copy unset bytes into snapshot file
 handles
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-kbug-l033-v2-1-e3d4fa4c8310@gmail.com>
X-B4-Tracking: v=1; b=H4sIABkpGmsC/22Nyw6CMBAAf4Xs2Zq2SDGe+A/DgaULrPIwLRAN6
 b9b8OpxksnMBp4ck4dbsoGjlT1PYwR9SqDuqrElwTYyaKmN0tKIJy6t6GWaCnnB/Koxa1KNEP2
 Xo4bfR+te/tgv+KB63gO70bGfJ/c5ZqvavX/dVQklpMoJDZrG2qxoh4r7cz0NUIYQvlvO0rK0A
 AAA
X-Change-ID: 20261206-kbug-l033-04b782b5f32b
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>
Cc: Viacheslav Dubeyko <slava@dubeyko.com>, "Yan, Zheng" <zyan@redhat.com>, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796876570; l=4175;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=MBzo2wcXreZrZzMclAih3KDwaRg5Ofw9EEcNwbP3UcI=;
 b=DJ/KIDxRcjbWt5P62i9hlSSjq2r+xQqjQffP+6FJ8VhL0/Wsm1xdhBr1jozIeR6eN+hDJbNZF
 0IDq1+CZ8h/BneMMI/fsU4Pi5l/LGtjMJhDOXOt11sZpLpJFujf3Dlr
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_encode_snapfh() has no parent to store for the .snap directory
and for a snapshot's top directory. In that case it does

	sfh->parent_ino = sfh->ino;

but sfh->ino is only set a few lines later. So parent_ino gets
whatever was in the caller's buffer.

fanotify allocates its buffer for this 28-byte handle with kmalloc()
and does not clear it. A FAN_REPORT_FID event for such a directory
then carries 8 bytes of old kernel memory in parent_ino and copies
them to user space. An unprivileged user can read them with an inode
mark on a directory they can open. The handle in the event also does
not match the one name_to_handle_at() returns for the same directory.

Clear the whole handle after the length check and set only the
fields that apply, so parent_ino and hash are 0 when there is no
parent. name_to_handle_at(), overlayfs, NFSv3 LOOKUP and NFSv4
READDIR encode into a zeroed buffer, so they have always got 0
here. overlayfs keeps such handles on disk and compares them byte
for byte.

This changes the handle that NFSv4 LOOKUP returns for these two
directories. nfsd builds that handle over the parent's, which
starts with the same inode number, so parent_ino held the
directory's own inode number there. After a server update, a Linux
client gets a different handle from its next LOOKUP, drops the
dentry and detaches any mount on it, once. No value avoids this
for every caller. Clients also see both values already: READDIR on
.snap returns 0 for a snapshot's top directory, so "ls -l" there
detaches a mount on that directory today. With 0 from both calls
that stops.

The decoder is not changed. It does not use parent_ino for the
.snap directory. For a snapshot's top directory it sends the same
lookup to the MDS for 0 and for the directory's own inode number.

Found by an automated code-checking tool.

Fixes: 570df4e9c23f ("ceph: snapshot nfs re-export")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Changes in v2:
- Zero the whole handle after the length check and describe the NFSv4 handle change (Alex Markuze); test over NFS
- v1: https://lore.kernel.org/all/20261206-kbug-l033-v1-1-017eb6b6fdd5@gmail.com/

Tested on ceph-client master (a407f9961902) with and without this
patch (x86_64, QEMU), CephFS from a one-node Ceph 19.2.3 cluster,
exported by nfsd in the same VM.
Without the patch: FAN_REPORT_FID events for d/.snap and d/.snap/s1
carry leftover heap bytes in parent_ino, also for uid 1000 with an
inode mark on d/.snap. An NFSv4.2 client gets parent_ino == ino
from LOOKUP for both, and 0 for d/.snap/s1 after READDIR on d/.snap.
"ls -l d/.snap" then detaches a bind mount on d/.snap/s1. NFSv3
LOOKUP returns 0.
With the patch: parent_ino is 0 in all of these, the fanotify
handle equals the one from name_to_handle_at(), and the bind mount
stays.
A client that stays mounted across a server update was not tested.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/ceph/export.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/ceph/export.c | 10 ++++------
 1 file changed, 4 insertions(+), 6 deletions(-)

diff --git a/fs/ceph/export.c b/fs/ceph/export.c
index 1466c46f0691..7f0099280b43 100644
--- a/fs/ceph/export.c
+++ b/fs/ceph/export.c
@@ -57,6 +57,8 @@ static int ceph_encode_snapfh(struct inode *inode, u32 *rawfh, int *max_len,
 		goto out;
 	}
 
+	memset(sfh, 0, sizeof(*sfh));
+
 	ret =  -EINVAL;
 	if (snapid != CEPH_SNAPDIR) {
 		struct inode *dir;
@@ -75,12 +77,8 @@ static int ceph_encode_snapfh(struct inode *inode, u32 *rawfh, int *max_len,
 		dput(dentry);
 	}
 
-	if (no_parent) {
-		if (!S_ISDIR(inode->i_mode))
-			goto out;
-		sfh->parent_ino = sfh->ino;
-		sfh->hash = 0;
-	}
+	if (no_parent && !S_ISDIR(inode->i_mode))
+		goto out;
 	sfh->ino = ceph_ino(inode);
 	sfh->snapid = snapid;
 

---
base-commit: a407f99619029b76548774af1006319f810bb345
change-id: 20261206-kbug-l033-04b782b5f32b

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

