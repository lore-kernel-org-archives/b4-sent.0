From: Samridh <samridh@modal.com>
Date: Mon, 21 Dec 2026 21:33:07 -0500
Subject: [PATCH v2] virtiofs: wait for pending release requests on submount
 unmount
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-samridh-virtiofs-submount-release-v2-1-9066c8b75b0f@modal.com>
X-B4-Tracking: v=1; b=H4sIAGLhKWsC/5WOQQ6CMBBFr0K6dgwtiuDKexgWhQ4yhlLTKY2Gc
 HcLnsDlS/5//y+C0ROyuGaL8BiJyU0J1CET3aCnBwKZxELlqpRKVsDaejIDRPKBXM/Ac2vdPAX
 wOKJmhNbkypizri/yJJLn5bGn975xb36cOk/swibeEgNxcP6zn4hyy/2zFyVI0KhQ1mVbVLq4W
 Wf0eOycFc26rl9JAsCJ5AAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797906790; l=4172;
 i=samridh@modal.com; s=20261208; h=from:subject:message-id;
 bh=2w8X8zydgqFJ+sOqf1NDKHSWsxQhvg/39W4PDvOnNzo=;
 b=fC52y3A7LoBVACT6lhMGJvyCwO00FME+ODMS1u49k7Veh5BBJ9vDvOvfXJiRlbwwPrBpYqaxm
 Vonax2BnuK4DF23lNFpuqOEyfJrTTUgHnJ6rh050Vr6KzMvSaXVLvKl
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
the unmount of any mount but the last wait for them. Only connections
with auto_submounts can have such a mount, so only they keep the count.

I wrote this patch with help from an AI coding assistant (Claude Code),
then reviewed and tested it.

Fixes: bf109c64040f ("fuse: implement crossmounts")
Cc: stable@vger.kernel.org
Signed-off-by: Samridh <samridh@modal.com>
---
Changes in v2:
- Count only on auto_submounts connections, so other FUSE mounts do
  not touch the counter (Sashiko).
- Link to v1: https://patch.msgid.link/20261218-samridh-virtiofs-submount-release-v1-1-ae2e196b38a3@modal.com
---
 fs/fuse/file.c   | 15 +++++++++++++++
 fs/fuse/fuse_i.h |  3 +++
 fs/fuse/inode.c  |  9 +++++++++
 3 files changed, 27 insertions(+)

diff --git a/fs/fuse/file.c b/fs/fuse/file.c
index f20982e2aa37..2917744a1efe 100644
--- a/fs/fuse/file.c
+++ b/fs/fuse/file.c
@@ -94,12 +94,23 @@ static struct fuse_file *fuse_file_get(struct fuse_file *ff)
 	return ff;
 }
 
+/* Only a submount of an auto_submounts connection waits for these */
+static struct fuse_mount *fuse_release_mount(struct inode *inode)
+{
+	if (!inode || !get_fuse_conn(inode)->auto_submounts)
+		return NULL;
+	return get_fuse_mount(inode);
+}
+
 static void fuse_release_end(struct fuse_args *args, int error)
 {
 	struct fuse_release_args *ra = container_of(args, typeof(*ra), args);
+	struct fuse_mount *fm = fuse_release_mount(ra->inode);
 
 	iput(ra->inode);
 	kfree(ra);
+	if (fm && atomic_dec_and_test(&fm->num_release))
+		wake_up_var(&fm->num_release);
 }
 
 static void fuse_file_put(struct fuse_file *ff, bool sync)
@@ -318,6 +329,7 @@ static void fuse_prepare_release(struct fuse_inode *fi, struct fuse_file *ff,
 {
 	struct fuse_conn *fc = ff->fm->fc;
 	struct fuse_release_args *ra = &ff->args->release_args;
+	struct fuse_mount *fm;
 
 	if (fuse_is_passthrough(ff))
 		fuse_passthrough_release(ff, fi ? fuse_inode_backing(fi) : NULL);
@@ -356,6 +368,9 @@ static void fuse_prepare_release(struct fuse_inode *fi, struct fuse_file *ff,
 	 * synchronous, so we are fine with not doing igrab() here.
 	 */
 	ra->inode = sync ? NULL : igrab(&fi->inode);
+	fm = fuse_release_mount(ra->inode);
+	if (fm)
+		atomic_inc(&fm->num_release);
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

