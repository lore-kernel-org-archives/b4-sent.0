From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Fri, 18 Dec 2026 14:36:26 +0700
Subject: [PATCH] fuse: propagate SB_RDONLY and SB_SYNCHRONOUS to submounts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-kbug-l1979-v1-1-71a7b25d0499@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHniJGsC/yXMTQ5AMBBA4avIrDXRkZS6ilj4mTII0iIS6d0Vy
 2/x3g2OLJODIrrB0smO1yVAxhG0Q730JLgLBkxQSZS5mJqjF7PUmRYGEU2WKt2ZGkKwWTJ8fbO
 y+u2OZqR2fw/g/QN6fG3xbgAAAA==
X-Change-ID: 20261218-kbug-l1979-f222f7369dfa
To: Miklos Szeredi <miklos@szeredi.hu>
Cc: Max Reitz <mreitz@redhat.com>, fuse-devel@lists.linux.dev, 
 German Maglione <gmaglione@redhat.com>, Vivek Goyal <vgoyal@redhat.com>, 
 Stefan Hajnoczi <stefanha@redhat.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 virtualization@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797579385; l=3374;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=2jNIELDuVxf9j7sPr+TuthU2LC4yKfkEmyBjGLvZViA=;
 b=8qJmag7fqY7PWNmxiJ7wJZjk3fA/sY0s97y69EUeT37WkOHVpZAHM1YPXkcb1qmszxgwuQtwo
 x8M8uNxrI/tDCPzecUJ4RCDDzxPOOzEtn5od0qaNHYwNOGoKp/wpqxq
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Submount superblocks are created from an fs_context with no sb_flags,
and fuse_fill_super_submount() copies only SB_POSIXACL from the parent
superblock. So the "ro" and "sync" options of a virtiofs mount are lost
on the superblock of an automounted FUSE_ATTR_SUBMOUNT directory
(e.g. a virtiofs export containing another host mount):

 - with -o sync, writes below the submount are not followed by
   FUSE_FSYNC as they are on the root mount;
 - a submount of a read-only superblock is writable unless the parent
   mount is read-only as well: automounts inherit the mount flags of
   the parent mount, but not the flags of its superblock.

Copy SB_RDONLY and SB_SYNCHRONOUS from the parent superblock too. NFS
does the same for its automounts since commit 8675c69816e4 ("NFS:
Automounted filesystems should inherit ro,noexec,nodev,sync flags").

Reproducer, with virtiofsd 1.10.0 started with --announce-submounts and
an export containing a nested mount:

  host# mount -t tmpfs none /export
  host# mkdir /export/child
  host# mount -t tmpfs none /export/child
  guest# mount -t virtiofs -o sync <tag> /mnt
  guest# ls /mnt/child
  guest# grep virtiofs /proc/mounts
  <tag> /mnt virtiofs rw,sync,relatime 0 0
  none /mnt/child virtiofs rw,relatime 0 0

  guest# mount -t virtiofs -o ro <tag> /mnt
  guest# mount -o remount,bind,rw /mnt
  guest# touch /mnt/file
  touch: /mnt/file: Read-only file system
  guest# touch /mnt/child/file		# succeeds

With the fix, the submount is mounted sync, and 20 4k writes to a file
below it are followed by 20 fsyncs on the host instead of none, as on
the root mount. The second touch fails with EROFS. Tested on v7.4-rc7
in a QEMU guest.

Found by a static analysis tool.

Fixes: bf109c64040f ("fuse: implement crossmounts")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
A submount created under a read-only superblock now needs a superblock
remount ("mount -o remount,rw") to become writable. A per-mount
"remount,bind,rw" was enough before. I can drop SB_RDONLY and keep
SB_SYNCHRONOUS if that is not wanted.
Existing submounts still do not follow a later remount of the parent,
as with NFS.
The fsync counts are from strace of virtiofsd. With --cache=never there
are no fsyncs even on the root mount, with or without the patch.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/fuse/inode.o
  fs/fuse/virtio_fs.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/fuse/inode.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/fs/fuse/inode.c b/fs/fuse/inode.c
index b93a43a09636..350f0af313cc 100644
--- a/fs/fuse/inode.c
+++ b/fs/fuse/inode.c
@@ -1760,7 +1760,8 @@ static int fuse_fill_super_submount(struct super_block *sb,
 	WARN_ON(sb->s_bdi != &noop_backing_dev_info);
 	sb->s_bdi = bdi_get(parent_sb->s_bdi);
 
-	sb->s_flags |= parent_sb->s_flags & SB_POSIXACL;
+	sb->s_flags |= parent_sb->s_flags &
+		       (SB_RDONLY | SB_SYNCHRONOUS | SB_POSIXACL);
 
 	sb->s_xattr = parent_sb->s_xattr;
 	sb->s_export_op = parent_sb->s_export_op;

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261218-kbug-l1979-f222f7369dfa

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

