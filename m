From: Song Yan <imeoer@gmail.com>
Date: Fri, 04 Dec 2026 11:19:19 +0800
Subject: [PATCH] ovl: do not revalidate disconnected real dentries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-b4-ovl-disconnected-revalidate-v1-1-f9bf277d1a43@gmail.com>
X-B4-Tracking: v=1; b=H4sIADYxEmsC/yWNzQrCMBAGX6Xs2YUmjUV8FfGQn09dKYlk2yKUv
 rtRj3OYmY0UVaB07jaqWEWl5Abm0FF8+HwHS2pMtrejsb3j4LisEyfRWHJGnJG4iX6S5Gfw8TS
 4ASGMJoJa5FVxk/dvcLn+WZfwbN63Svv+AdcocKOCAAAA
X-Change-ID: 20261204-b4-ovl-disconnected-revalidate-58343ebb61ce
To: Miklos Szeredi <miklos@szeredi.hu>, Amir Goldstein <amir73il@gmail.com>
Cc: linux-unionfs@vger.kernel.org, fuse-devel@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Song Yan <imeoer@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796354358; l=2687;
 i=imeoer@gmail.com; s=20261204; h=from:subject:message-id;
 bh=xDICKJOiZq9t5vo9OxkPVFFHTyrwXGyf2paYlLCkvhs=;
 b=6Q0jT4yTKX+U2lK0lgiB1HThNCf4NK5w/tvWpz3ehjmMdVvkxwrWpVjSiOZjC8wkhSx9SoUl2
 H+vkgwKNTvADTnNP0rDRJEo3pB6mXhSHrjC4mw7HRTIUT+Bk9g+QOyV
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
lowerdir this fails persistently with -ESTALE: since 6.16 (commits
2396356a945b and 5a6baf204610) the d_obtain_alias() dentry has epoch 0
while fc->epoch starts at 1, so fuse_dentry_revalidate() returns 0
immediately; on older kernels fuse_get_dentry() invalidates the entry
timeout and fuse_dentry_revalidate() sends FUSE_LOOKUP(file_ino, "/"),
which fails with -ENOTDIR.  Because ovl_revalidate_real() turns 0 into
-ESTALE without dropping the overlay dentry, subsequent accesses keep
failing until the overlay dentry is evicted.

Reproducer with a FUSE lowerdir:

  mount -t overlay ovl \
    -o lowerdir=lower,upperdir=upper,workdir=work,index=on merged
  echo copied >> merged/f
  sync && echo 2 > /proc/sys/vm/drop_caches
  stat merged/f   # ok
  cat merged/f    # ESTALE

Skip ->d_revalidate() in ovl_revalidate_real() when parent == d.  The
upper dentry is still revalidated as usual, and a disconnected lower
origin (or mount root) has no parent-child name binding to revalidate.

Fixes: 5be1fa8abd7b ("Pass parent directory inode and expected name to ->d_revalidate()")
Cc: stable@vger.kernel.org
Signed-off-by: Song Yan <imeoer@gmail.com>
---
 fs/overlayfs/super.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/fs/overlayfs/super.c b/fs/overlayfs/super.c
index e61aab199..51150b4e8 100644
--- a/fs/overlayfs/super.c
+++ b/fs/overlayfs/super.c
@@ -104,6 +104,15 @@ static int ovl_revalidate_real(struct dentry *d, unsigned int flags, bool weak)
 			parent = dget_parent(d);
 			dir = d_inode(parent);
 		}
+		/*
+		 * A disconnected lower origin dentry or mount root has no
+		 * parent directory or real component name to revalidate.
+		 */
+		if (parent == d) {
+			if (!(flags & LOOKUP_RCU))
+				dput(parent);
+			return 1;
+		}
 		/* In RCU walk the dentry name may go away at any time */
 		if (!take_dentry_name_snapshot(&n, d))
 			return -ECHILD;

---
base-commit: 007722b8211f7b34fdf21b1e6a9c32497633ea29
change-id: 20261204-b4-ovl-disconnected-revalidate-58343ebb61ce

Best regards,
--  
Song Yan <imeoer@gmail.com>

