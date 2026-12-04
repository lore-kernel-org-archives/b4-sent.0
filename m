From: Song Yan <imeoer@gmail.com>
Date: Sat, 05 Dec 2026 07:14:28 +0800
Subject: [PATCH v2] ovl: do not revalidate disconnected real dentries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-b4-ovl-disconnected-revalidate-v2-1-29c6dbd484c6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFNJE2sC/42OTQ6CMBSEr0K69hlaKqgr72FY9OcBz0BrWmw0h
 Ltb8AIuv2Tmm1lYxEAY2bVYWMBEkbzLIA4FM4NyPQLZzEyUouailKAl+DSCpWi8c2hmtJCLaiS
 rZoTTuZIVal1zgyxLngE7eu8D9/bH8aUfubdZt8RAcfbhsz9IfMv9PZY4cOguuhNNY7mS1a2fF
 I1H4yfWruv6BeJQ8dDeAAAA
X-Change-ID: 20261204-b4-ovl-disconnected-revalidate-58343ebb61ce
To: Miklos Szeredi <miklos@szeredi.hu>, Amir Goldstein <amir73il@gmail.com>
Cc: linux-unionfs@vger.kernel.org, fuse-devel@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Song Yan <imeoer@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796426067; l=3204;
 i=imeoer@gmail.com; s=20261204; h=from:subject:message-id;
 bh=OS4g8VE5HDtb7I5DyI/KG6LXlcQ3drFbZ2361SJ5ZhA=;
 b=Fa4OMiMZ68S8d3gIood+a1p5lxvbHiBv1Yz1mQEqaRsRuAK3hcwrX9x/nyVB+7ZdNwWsbmJm1
 6h0fR3b8zwkAMxzHow4ngml1VLT9/5XTCqJmAtIqd/3tQD9frG42hXr
X-Developer-Key: i=imeoer@gmail.com; a=ed25519;
 pk=5RgsvI1vnl2kzcLzb8lP5SsJnzoa+D6+3MfSpqRukEY=
X-Endpoint-Received: by B4 Relay for imeoer@gmail.com/20261204 with auth_id=1736
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When looking up a copied-up non-directory file with a lower origin
after dcache eviction (e.g. drop_caches=2), ovl_lookup() decodes
trusted.overlay.origin via exportfs_decode_fh() -> d_obtain_alias() and
stores the resulting disconnected dentry (d_parent == d, d_name == "/")
in oe->lowerstack[0].dentry.

On the next cached lookup, ovl_revalidate_real() invokes
d->d_op->d_revalidate(dir, &n.name, d, flags) on that disconnected
dentry, passing d's own non-directory inode as dir and "/" as name.
VFS never calls ->d_revalidate() on IS_ROOT() dentries, and on a FUSE
lowerdir this fails persistently with -ESTALE: since v7.1 (commits
2396356a945b and 5a6baf204610) the d_obtain_alias() dentry has epoch 0
while fc->epoch starts at 1, so fuse_dentry_revalidate() returns 0
immediately; on older kernels fuse_get_dentry() invalidates the entry
timeout and fuse_dentry_revalidate() sends FUSE_LOOKUP(file_ino, "/"),
which fails with -ENOTDIR.  Because ovl_revalidate_real() turns 0 into
-ESTALE without dropping the overlay dentry, subsequent accesses keep
failing until the overlay dentry is evicted.

Reproducer with a FUSE lowerdir (index=on ensures origin decoding is
enabled for FUSE's null s_uuid even when redirect_dir/xino are off):

  mount -t overlay ovl \
    -o lowerdir=lower,upperdir=upper,workdir=work,index=on merged
  echo copied >> merged/f
  sync && echo 2 > /proc/sys/vm/drop_caches
  stat merged/f   # ok
  cat merged/f    # ESTALE

Check IS_ROOT(d) before fetching the parent in ovl_revalidate_real()
and return 1, matching VFS behavior.  The upper dentry is still
revalidated as usual, and a root or disconnected lower origin dentry
has no parent-child name binding to revalidate.

Fixes: a9d019573e88 ("ovl: lookup non-dir copy-up-origin by file handle")
Cc: stable@vger.kernel.org
Signed-off-by: Song Yan <imeoer@gmail.com>
---
Changes in v2:
- Check IS_ROOT(d) before fetching the parent in ovl_revalidate_real()
  as suggested by Amir Goldstein.
- Update Fixes tag to a9d019573e88 ("ovl: lookup non-dir copy-up-origin
  by file handle").
- Update the FUSE epoch regression version from 6.16 to v7.1.
- Keep index=on in the reproducer (FUSE leaves sb->s_uuid null, so
  ovl_lower_uuid_ok() disables origin decoding when
  ovl_allow_offline_changes() is true).
- Link to v1: https://patch.msgid.link/20261204-b4-ovl-disconnected-revalidate-v1-1-f9bf277d1a43@gmail.com
---
 fs/overlayfs/super.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/fs/overlayfs/super.c b/fs/overlayfs/super.c
index e61aab199..94e1d00ce 100644
--- a/fs/overlayfs/super.c
+++ b/fs/overlayfs/super.c
@@ -95,6 +95,10 @@ static int ovl_revalidate_real(struct dentry *d, unsigned int flags, bool weak)
 		struct inode *dir;
 		struct name_snapshot n;
 
+		/* Like the VFS, do not revalidate a root or disconnected dentry */
+		if (IS_ROOT(d))
+			return 1;
+
 		if (flags & LOOKUP_RCU) {
 			parent = READ_ONCE(d->d_parent);
 			dir = d_inode_rcu(parent);

---
base-commit: 007722b8211f7b34fdf21b1e6a9c32497633ea29
change-id: 20261204-b4-ovl-disconnected-revalidate-58343ebb61ce

Best regards,
--  
Song Yan <imeoer@gmail.com>

