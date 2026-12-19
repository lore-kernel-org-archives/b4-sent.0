From: Samridh <samridh@modal.com>
Date: Fri, 18 Dec 2026 23:52:49 -0500
Subject: [PATCH] virtiofs: wait for pending release requests on submount
 unmount
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-samridh-virtiofs-submount-release-v1-1-ae2e196b38a3@modal.com>
X-B4-Tracking: v=1; b=H4sIAKENJmsC/yXNSw6DMAxF0a0gj2uJRKW/rVQMAjbFVUkqO6BKi
 L2TtsMzePetYKzCBrdqBeVFTFIscIcK+jHEB6NQMfjan5x3F7QwqdCIi2iWNBja3E1pjhmVXxy
 MsaPaEzXhenZHKJ238iCf38e9/btsntznbxi2bQfJsjaqhQAAAA==
X-Change-ID: 20261218-samridh-virtiofs-submount-release-bd02dd5a9714
To: Miklos Szeredi <miklos@szeredi.hu>, 
 German Maglione <gmaglione@redhat.com>, Vivek Goyal <vgoyal@redhat.com>, 
 Stefan Hajnoczi <stefanha@redhat.com>
Cc: =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 Greg Kurz <gkurz@redhat.com>, Zhihao Cheng <chengzhihao1@huawei.com>, 
 fuse-devel@lists.linux.dev, virtualization@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, stable@vger.kernel.org, 
 Samridh <samridh@modal.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797655989; l=3228;
 i=samridh@modal.com; s=20261208; h=from:subject:message-id;
 bh=SI34Kmx5+z2gBnbpIVqFPtdsiX+bl2Pe/F01t5VT2J4=;
 b=CvhzQEbY93aIpwb1nBN76vakKDTcRybFcMRbUM5iwwEHL4Y2EqgjbhEw5EfkTZiwWG45sfueW
 Ml8NppLC0uWDw8YUHLL2h7jaJ835TaOJ0i2Ihu2rroBTDp7zvMNcd2S
X-Developer-Key: i=samridh@modal.com; a=ed25519;
 pk=I3ItLRmIPxYynrapgTe5NRG+jJC28D50c6S+4At2r4I=
X-Endpoint-Received: by B4 Relay for samridh@modal.com/20261208 with auth_id=1789
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iput() called from fuse_release_end() can Oops if the super block has
already been destroyed. Only the last mount of a connection waits for
its requests before shutdown, so release requests on virtiofs are
synchronous at close.

Readahead holds its own reference to the fuse_file, though. If the file
is closed while readahead is in flight, fuse_readpages_end() drops the
last reference and an asynchronous release is sent. Nothing waits for
it when a submount is unmounted. The READ reply can also arrive after
the unmount and fault.

Count the release requests holding an inode of each fuse_mount and make
the unmount of any mount but the last wait for them.

I wrote this patch with help from an AI coding assistant (Claude Code),
then reviewed and tested it.

Fixes: bf109c64040f ("fuse: implement crossmounts")
Cc: stable@vger.kernel.org
Signed-off-by: Samridh <samridh@modal.com>
---
 fs/fuse/file.c   | 5 +++++
 fs/fuse/fuse_i.h | 3 +++
 fs/fuse/inode.c  | 9 +++++++++
 3 files changed, 17 insertions(+)

diff --git a/fs/fuse/file.c b/fs/fuse/file.c
index f20982e2aa37..45a6eb0707e6 100644
--- a/fs/fuse/file.c
+++ b/fs/fuse/file.c
@@ -97,9 +97,12 @@ static struct fuse_file *fuse_file_get(struct fuse_file *ff)
 static void fuse_release_end(struct fuse_args *args, int error)
 {
 	struct fuse_release_args *ra = container_of(args, typeof(*ra), args);
+	struct fuse_mount *fm = ra->inode ? get_fuse_mount(ra->inode) : NULL;
 
 	iput(ra->inode);
 	kfree(ra);
+	if (fm && atomic_dec_and_test(&fm->num_release))
+		wake_up_var(&fm->num_release);
 }
 
 static void fuse_file_put(struct fuse_file *ff, bool sync)
@@ -356,6 +359,8 @@ static void fuse_prepare_release(struct fuse_inode *fi, struct fuse_file *ff,
 	 * synchronous, so we are fine with not doing igrab() here.
 	 */
 	ra->inode = sync ? NULL : igrab(&fi->inode);
+	if (ra->inode)
+		atomic_inc(&get_fuse_mount(ra->inode)->num_release);
 }
 
 void fuse_file_release(struct inode *inode, struct fuse_file *ff,
diff --git a/fs/fuse/fuse_i.h b/fs/fuse/fuse_i.h
index f741c31ea56e..0227184ddf6d 100644
--- a/fs/fuse/fuse_i.h
+++ b/fs/fuse/fuse_i.h
@@ -850,6 +850,9 @@ struct fuse_mount {
 	/* Entry on fc->mounts */
 	struct list_head fc_entry;
 	struct rcu_head rcu;
+
+	/* Number of release requests still holding an inode of this mount */
+	atomic_t num_release;
 };
 
 /*
diff --git a/fs/fuse/inode.c b/fs/fuse/inode.c
index aad3e3a10703..dadc88d98a1a 100644
--- a/fs/fuse/inode.c
+++ b/fs/fuse/inode.c
@@ -2089,6 +2089,15 @@ bool fuse_mount_remove(struct fuse_mount *fm)
 		last = true;
 	up_write(&fc->killsb);
 
+	/*
+	 * The last mount aborts the connection and waits for all requests.
+	 * Any other mount must still wait for the release requests holding one
+	 * of its inodes, e.g. those that readahead delayed past close.
+	 */
+	if (!last)
+		wait_var_event(&fm->num_release,
+			       !atomic_read_acquire(&fm->num_release));
+
 	return last;
 }
 EXPORT_SYMBOL_GPL(fuse_mount_remove);

---
base-commit: ea21efc2291b39657a3482141d80f35f306257e2
change-id: 20261218-samridh-virtiofs-submount-release-bd02dd5a9714

Best regards,
--  
Samridh <samridh@modal.com>

