From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Sun, 06 Dec 2026 21:31:32 -0600
Subject: [PATCH] ceph: do not copy unset bytes into snapshot file handles
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-kbug-l033-v1-1-017eb6b6fdd5@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJMoFmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwMz3eyk0nTdHANjY10DkyRzC6Mk0zRjoyQloPqCotS0zAqwWdGxEH5
 xaVJWanIJyACl2loABKffZW0AAAA=
X-Change-ID: 20261206-kbug-l033-04b782b5f32b
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>
Cc: Viacheslav Dubeyko <slava@dubeyko.com>, "Yan, Zheng" <zyan@redhat.com>, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796614291; l=2976;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=43OxBnyMVfvUVRS9lcB8GXXvBHKcqrLw6fpnEBFFURw=;
 b=kaPtImyrx+Cz2S+WXWKzAK/hrUfSO3QQEf4FVY/Ve3fZASGKPI37Jh/zDHutg1CBwyRXX4xOB
 JofH1rURRVWCzFyK63jICCQLSdo7oxZ9RDBNC+LbpfSFtdvxZp6OkMY
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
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

Store 0 in parent_ino. name_to_handle_at() and overlayfs pass a
zeroed buffer, so they have always got 0 here. overlayfs keeps such
handles on disk and compares them byte for byte, so storing 0 keeps
all those handles unchanged.

The decoder is not changed. For the .snap directory it does not use
parent_ino. For a snapshot's top directory it sends parent_ino and
hash to the MDS with the lookup, and handles from name_to_handle_at()
have always carried 0 there. exportfs finds a directory's parent with
get_parent(), not from the handle.

Found by an automated code-checking tool.

Fixes: 570df4e9c23f ("ceph: snapshot nfs re-export")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Tested on v7.4-rc4-571-g9437ee8b6cf6 (x86_64, QEMU), CephFS from a
one-node Ceph 19 cluster. Before: FAN_REPORT_FID events for d/.snap
and d/.snap/s1 carry leftover heap bytes in parent_ino, also for
uid 1000 with an inode mark on d/.snap. After: parent_ino is 0 and
the handle equals the one from name_to_handle_at().
The other option is to store the directory's own inode number, as the
old line seems to have meant. That would change the handles that
name_to_handle_at() and overlayfs have produced so far.
NFSv4 LOOKUP builds the handle over the old one, so parent_ino usually
held the directory's own inode number there. It is 0 after this patch.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/ceph/export.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/ceph/export.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/ceph/export.c b/fs/ceph/export.c
index 1466c46f0691..8edad0c42475 100644
--- a/fs/ceph/export.c
+++ b/fs/ceph/export.c
@@ -78,7 +78,7 @@ static int ceph_encode_snapfh(struct inode *inode, u32 *rawfh, int *max_len,
 	if (no_parent) {
 		if (!S_ISDIR(inode->i_mode))
 			goto out;
-		sfh->parent_ino = sfh->ino;
+		sfh->parent_ino = 0;
 		sfh->hash = 0;
 	}
 	sfh->ino = ceph_ino(inode);

---
base-commit: a407f99619029b76548774af1006319f810bb345
change-id: 20261206-kbug-l033-04b782b5f32b

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

