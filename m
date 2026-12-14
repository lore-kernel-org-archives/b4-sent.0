From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 14 Dec 2026 08:24:44 +0100
Subject: [PATCH 1/2] ceph: return the existing snapdir alias from lookup
 and atomic_open
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ceph-snapdir-reconnect-v1-1-963eef9d7855@clyso.com>
References: <20261214-ceph-snapdir-reconnect-v1-0-963eef9d7855@clyso.com>
In-Reply-To: <20261214-ceph-snapdir-reconnect-v1-0-963eef9d7855@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797233087; l=4154;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Y1dMCKvUg2EIcpATdFPP+SmKUEN7D+oOl97Bkd1DF7w=;
 b=dj9DUksA6mVm/FJ/LXPCq0RiK3ZSz+U/3CaTo2EYN+F3jn/zzoSte3cYzupHQM5bE1kThxRLH
 5h/hUDCmS7UBvHaV6438y1CquSeMG5+XFAAivBoSl9bxOEpbHDpShmv
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the MDS answers a lookup of ".snap" with -ENOENT,
ceph_handle_snapdir() splices the snapdir inode with d_splice_alias().
If that inode already has an alias, for example a disconnected dentry
that open_by_handle_at() or nfsd got from ceph_fh_to_dentry(),
d_splice_alias() moves that alias into place and returns it with a
reference.

Neither caller uses it correctly:

 - ceph_lookup() passes the alias to ceph_finish_lookup(), which sees
   that it differs from req->r_dentry and returns
   dget(req->r_dentry), the negative dentry the VFS handed in.  The
   alias reference is leaked and the caller gets the wrong dentry: a
   stat() of dir/.snap racing with the decode of its file handle fails
   with -ENOENT, and on a fresh mount exportfs reconnect_one() fails
   with -ESTALE.  The leaked reference makes umount complain
   "Dentry ... {n=.snap} still in use" and hit the BUG in
   generic_shutdown_super().

 - ceph_atomic_open() opens the alias with finish_open(); the VFS takes
   its own reference to the opened dentry, so the one returned by
   d_splice_alias() is leaked as well.

Return the alias from ceph_lookup(), and pass it to finish_no_open()
from ceph_atomic_open(), so that the VFS gets the reference that
d_splice_alias() returned.

Reproducer: take a file handle of dir/.snap with name_to_handle_at(),
open_by_handle_at() it on a fresh mount, then umount.  Before this
change open_by_handle_at() fails with ESTALE and umount BUGs; with it
the handle opens and umount is clean.  An NFS client that keeps the
handle of dir/.snap while the exported CephFS is remounted on the
server leaks the dentry the same way through nfsd.

Tested on a KASAN build of ceph-client testing against a vstart
cluster, each case on a fresh mount, without -> with this patch:

  case                                   without        with
  open_by_handle_at(dir/.snap)           ESTALE, BUG    ok, clean
  stat(dir/.snap) during that decode     ENOENT, BUG    ok, clean
  open(dir/.snap) during that decode     ok, BUG        ok, clean
  NFSv4.2 client across a server         ok, BUG        ok, clean
  remount (nfsd decodes .snap cold)

"BUG" is the leaked .snap dentry found at umount.  The two "during
that decode" cases widened the window with a test-only msleep() in
ceph_get_parent(); the logs show the alias returned on both paths.

Fixes: aa60cfc3f7ee ("ceph: don't use d_add in ceph_handle_snapdir")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/dir.c  | 10 +++++++++-
 fs/ceph/file.c | 13 ++++++++++---
 2 files changed, 19 insertions(+), 4 deletions(-)

diff --git a/fs/ceph/dir.c b/fs/ceph/dir.c
index 232e9089543a..d911ad0591ab 100644
--- a/fs/ceph/dir.c
+++ b/fs/ceph/dir.c
@@ -891,8 +891,16 @@ static struct dentry *ceph_lookup(struct inode *dir, struct dentry *dentry,
 		res = ceph_handle_snapdir(req, dentry);
 		if (IS_ERR(res)) {
 			err = PTR_ERR(res);
+		} else if (res != dentry) {
+			/*
+			 * The snapdir inode already had an alias, which
+			 * d_splice_alias() returned with a reference: hand
+			 * that one to the VFS, not req->r_dentry.
+			 */
+			ceph_mdsc_put_request(req);
+			doutc(cl, "result=%p (snapdir alias)\n", res);
+			return res;
 		} else {
-			dentry = res;
 			err = 0;
 		}
 	}
diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index b3e6da844762..3a5450170539 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -963,9 +963,16 @@ int ceph_atomic_open(struct inode *dir, struct dentry *dentry,
 	new_inode = NULL;
 	err = ceph_mdsc_do_request(mdsc, (flags & O_CREAT) ? dir : NULL, req);
 	if (err == -ENOENT) {
-		dentry = ceph_handle_snapdir(req, dentry);
-		if (IS_ERR(dentry)) {
-			err = PTR_ERR(dentry);
+		struct dentry *res = ceph_handle_snapdir(req, dentry);
+
+		if (IS_ERR(res)) {
+			err = PTR_ERR(res);
+			goto out_req;
+		}
+		if (res != dentry) {
+			/* existing snapdir alias: make the vfs use it */
+			doutc(cl, "finish_no_open on snapdir alias %p\n", res);
+			err = finish_no_open(file, res);
 			goto out_req;
 		}
 		err = 0;

-- 
2.53.0

