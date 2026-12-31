From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:38 +0100
Subject: [PATCH 09/11] ceph: do not build the path if the MDS auth caps
 cannot deny access
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-9-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=11277;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=irK/FaxKo+OS2f9DIar/uh0kuKK8HwhtHkqZWQkpQo4=;
 b=NX/ZOJBWXl8Ftym+1w3hcWA51aiwAznHlBPN5NQQBTO809cLkMR3ArHSXk5raDMql3DaQWbjF
 Zj70FCfjvCsDoZzQ83RItot4LAbluoyyNpvzhLtxQRNi+37Sxxy6lmY
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_open(), ceph_atomic_open(), ceph_unlink() and __ceph_setattr() check
the MDS auth caps.  For that they build the path of the inode, which takes
the d_lock of each dentry up to the root and changes its reference count,
and then take mdsc->mutex.  All threads that open files, whichever these
are, meet there.

ceph_mds_check_access() can only return -EACCES for an auth cap that is
not readable, not writeable, or that has root_squash.  Most clients have
none of that sort, whether or not their caps are for one path only: then
the path does not matter.  Remember if there is one when a session is
opened, and return early if not.  A file that has no name any more, for
which no path can be built, is still left to the MDS.

Put the four copies of the check into one function for that.

Open and close, 28 threads,
latency in us, median of 5 runs, release kernel, cluster of three OSDs
and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
open, own    before    891   31.2  44.0  46.6  52.2  64.5   94.2    506
             after    1222   25.3  28.2  29.4  32.5  35.8   63.5    362
open, shared before    888   31.2  44.0  46.6  52.2  64.0   87.0    365
             after    1223   25.3  28.2  29.2  32.5  35.8   71.7    327

"own" is one file per thread, each in its own directory below a common
one, "shared" are files in one directory.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/dir.c        | 28 ++++-----------------
 fs/ceph/file.c       | 69 ++++++++++++----------------------------------------
 fs/ceph/inode.c      | 28 ++++-----------------
 fs/ceph/mds_client.c | 52 ++++++++++++++++++++++++++++++++++++++-
 fs/ceph/mds_client.h |  5 ++--
 5 files changed, 79 insertions(+), 103 deletions(-)

diff --git a/fs/ceph/dir.c b/fs/ceph/dir.c
index 90b0f56d7425..2140d290fcb4 100644
--- a/fs/ceph/dir.c
+++ b/fs/ceph/dir.c
@@ -1371,10 +1371,8 @@ static int ceph_unlink(struct inode *dir, struct dentry *dentry)
 	struct ceph_inode_info *ci = ceph_inode(inode);
 	struct ceph_mds_request *req;
 	bool try_async = ceph_test_mount_opt(fsc, ASYNC_DIROPS);
-	struct dentry *dn;
 	int err = -EROFS;
 	int op;
-	char *path;
 
 	if (ceph_snap(dir) == CEPH_SNAPDIR) {
 		/* rmdir .snap/foo is RMSNAP */
@@ -1389,28 +1387,12 @@ static int ceph_unlink(struct inode *dir, struct dentry *dentry)
 	} else
 		goto out;
 
-	dn = d_find_alias(dir);
-	if (!dn) {
+	err = ceph_mds_check_inode_access(mdsc, dir, MAY_WRITE);
+	if (err < 0)
+		return err;
+	if (err) {
 		try_async = false;
-	} else {
-		struct ceph_path_info path_info = {0};
-		path = ceph_mdsc_build_path(mdsc, dn, &path_info, 0);
-		if (IS_ERR(path)) {
-			try_async = false;
-			err = 0;
-		} else {
-			err = ceph_mds_check_access(mdsc, path, MAY_WRITE);
-		}
-		ceph_mdsc_free_path_info(&path_info);
-		dput(dn);
-
-		/* For none EACCES cases will let the MDS do the mds auth check */
-		if (err == -EACCES) {
-			return err;
-		} else if (err < 0) {
-			try_async = false;
-			err = 0;
-		}
+		err = 0;
 	}
 
 retry:
diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index bc3f6654ffca..3e51ff4b57ad 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -368,8 +368,6 @@ int ceph_open(struct inode *inode, struct file *file)
 	struct ceph_file_info *fi = file->private_data;
 	int err;
 	int flags, fmode, wanted;
-	struct dentry *dentry;
-	char *path;
 	bool do_sync = false;
 	int mask = MAY_READ;
 
@@ -408,28 +406,12 @@ int ceph_open(struct inode *inode, struct file *file)
 
 	if (fmode & CEPH_FILE_MODE_WR)
 		mask |= MAY_WRITE;
-	dentry = d_find_alias(inode);
-	if (!dentry) {
+	err = ceph_mds_check_inode_access(mdsc, inode, mask);
+	if (err < 0)
+		return err;
+	if (err) {
 		do_sync = true;
-	} else {
-		struct ceph_path_info path_info = {0};
-		path = ceph_mdsc_build_path(mdsc, dentry, &path_info, 0);
-		if (IS_ERR(path)) {
-			do_sync = true;
-			err = 0;
-		} else {
-			err = ceph_mds_check_access(mdsc, path, mask);
-		}
-		ceph_mdsc_free_path_info(&path_info);
-		dput(dentry);
-
-		/* For none EACCES cases will let the MDS do the mds auth check */
-		if (err == -EACCES) {
-			return err;
-		} else if (err < 0) {
-			do_sync = true;
-			err = 0;
-		}
+		err = 0;
 	}
 
 	/* snapped files are read-only */
@@ -803,9 +785,8 @@ int ceph_atomic_open(struct inode *dir, struct dentry *dentry,
 	struct dentry *dn;
 	struct ceph_acl_sec_ctx as_ctx = {};
 	bool try_async = ceph_test_mount_opt(fsc, ASYNC_DIROPS);
-	int mask;
+	int fmode, mask;
 	int err;
-	char *path;
 
 	doutc(cl, "%p %llx.%llx dentry %p '%pd' %s flags %d mode 0%o\n",
 	      dir, ceph_vinop(dir), dentry, dentry,
@@ -823,36 +804,16 @@ int ceph_atomic_open(struct inode *dir, struct dentry *dentry,
 	 */
 	flags &= ~O_TRUNC;
 
-	dn = d_find_alias(dir);
-	if (!dn) {
+	fmode = ceph_flags_to_mode(flags);
+	mask = MAY_READ;
+	if (fmode & CEPH_FILE_MODE_WR)
+		mask |= MAY_WRITE;
+	err = ceph_mds_check_inode_access(mdsc, dir, mask);
+	if (err < 0)
+		return err;
+	if (err) {
 		try_async = false;
-	} else {
-		struct ceph_path_info path_info = {0};
-		path = ceph_mdsc_build_path(mdsc, dn, &path_info, 0);
-		if (IS_ERR(path)) {
-			try_async = false;
-			err = 0;
-		} else {
-			int fmode = ceph_flags_to_mode(flags);
-
-			if (fsc->mount_options->flags & CEPH_MOUNT_OPT_LAZYIO)
-				fmode |= CEPH_FILE_MODE_LAZY;
-
-			mask = MAY_READ;
-			if (fmode & CEPH_FILE_MODE_WR)
-				mask |= MAY_WRITE;
-			err = ceph_mds_check_access(mdsc, path, mask);
-		}
-		ceph_mdsc_free_path_info(&path_info);
-		dput(dn);
-
-		/* For none EACCES cases will let the MDS do the mds auth check */
-		if (err == -EACCES) {
-			return err;
-		} else if (err < 0) {
-			try_async = false;
-			err = 0;
-		}
+		err = 0;
 	}
 
 retry:
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index 7d2d2590408b..813ff3e8a31d 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -2714,32 +2714,14 @@ int __ceph_setattr(const struct mnt_idmap *idmap, struct inode *inode,
 	bool lock_snap_rwsem = false;
 	bool fill_fscrypt;
 	int truncate_retry = 20; /* The RMW will take around 50ms */
-	struct dentry *dentry;
-	char *path;
 	bool do_sync = false;
 
-	dentry = d_find_alias(inode);
-	if (!dentry) {
+	err = ceph_mds_check_inode_access(mdsc, inode, MAY_WRITE);
+	if (err < 0)
+		return err;
+	if (err) {
 		do_sync = true;
-	} else {
-		struct ceph_path_info path_info = {0};
-		path = ceph_mdsc_build_path(mdsc, dentry, &path_info, 0);
-		if (IS_ERR(path)) {
-			do_sync = true;
-			err = 0;
-		} else {
-			err = ceph_mds_check_access(mdsc, path, MAY_WRITE);
-		}
-		ceph_mdsc_free_path_info(&path_info);
-		dput(dentry);
-
-		/* For none EACCES cases will let the MDS do the mds auth check */
-		if (err == -EACCES) {
-			return err;
-		} else if (err < 0) {
-			do_sync = true;
-			err = 0;
-		}
+		err = 0;
 	}
 
 retry:
diff --git a/fs/ceph/mds_client.c b/fs/ceph/mds_client.c
index 64f1ebffe30c..98c78bac66f0 100644
--- a/fs/ceph/mds_client.c
+++ b/fs/ceph/mds_client.c
@@ -4578,6 +4578,7 @@ static void handle_session(struct ceph_mds_session *session,
 	void *end = p + msg->front.iov_len;
 	struct ceph_mds_session_head *h;
 	struct ceph_mds_cap_auth *cap_auths = NULL;
+	bool deny = false;
 	u32 op, cap_auths_num = 0;
 	u64 seq, features = 0;
 	int wake = 0;
@@ -4704,6 +4705,9 @@ static void handle_session(struct ceph_mds_session *session,
 			ceph_decode_8_safe(&p, end, cap_auths[i].match.root_squash, bad);
 			ceph_decode_8_safe(&p, end, cap_auths[i].readable, bad);
 			ceph_decode_8_safe(&p, end, cap_auths[i].writeable, bad);
+			if (cap_auths[i].match.root_squash ||
+			    !cap_auths[i].readable || !cap_auths[i].writeable)
+				deny = true;
 			doutc(cl, "uid %lld, num_gids %u, path %s, fs_name %s, root_squash %d, readable %d, writeable %d\n",
 			      cap_auths[i].match.uid, cap_auths[i].match.num_gids,
 			      cap_auths[i].match.path, cap_auths[i].match.fs_name,
@@ -4725,6 +4729,7 @@ static void handle_session(struct ceph_mds_session *session,
 		}
 		mdsc->s_cap_auths_num = cap_auths_num;
 		mdsc->s_cap_auths = cap_auths;
+		WRITE_ONCE(mdsc->s_cap_auths_deny, deny);
 
 		session->s_features = features;
 		if (test_bit(CEPHFS_FEATURE_METRIC_COLLECT,
@@ -6856,7 +6861,8 @@ static int ceph_mds_auth_match(struct ceph_mds_client *mdsc,
 	return 1;
 }
 
-int ceph_mds_check_access(struct ceph_mds_client *mdsc, char *tpath, int mask)
+static int ceph_mds_check_access(struct ceph_mds_client *mdsc, char *tpath,
+				 int mask)
 {
 	const struct cred *cred = get_current_cred();
 	u32 caller_uid = from_kuid(&init_user_ns, cred->fsuid);
@@ -6916,6 +6922,50 @@ int ceph_mds_check_access(struct ceph_mds_client *mdsc, char *tpath, int mask)
 	return -EACCES;
 }
 
+/*
+ * Check the MDS auth caps for an access to an inode.
+ *
+ * Returns 0 if they allow it, -EACCES if they do not, and 1 if we cannot
+ * tell and have to leave it to the MDS.
+ */
+int ceph_mds_check_inode_access(struct ceph_mds_client *mdsc,
+				struct inode *inode, int mask)
+{
+	bool deny = READ_ONCE(mdsc->s_cap_auths_deny);
+	struct ceph_path_info path_info = {0};
+	struct dentry *dentry;
+	char *path;
+	int err;
+
+	/* a directory that has a dentry always has an alias */
+	if (!deny && S_ISDIR(inode->i_mode) && !hlist_empty(&inode->i_dentry))
+		return 0;
+
+	/* leave a file without a name, e.g. an unlinked one, to the MDS */
+	dentry = d_find_alias(inode);
+	if (!dentry)
+		return 1;
+
+	/* no need for the path if no match can deny anything */
+	if (!deny) {
+		dput(dentry);
+		return 0;
+	}
+
+	path = ceph_mdsc_build_path(mdsc, dentry, &path_info, 0);
+	if (IS_ERR(path))
+		err = PTR_ERR(path);
+	else
+		err = ceph_mds_check_access(mdsc, path, mask);
+	ceph_mdsc_free_path_info(&path_info);
+	dput(dentry);
+
+	/* for none EACCES cases will let the MDS do the mds auth check */
+	if (IS_ERR(path) || (err && err != -EACCES))
+		return 1;
+	return err;
+}
+
 /*
  * called before mount is ro, and before dentries are torn down.
  * (hmm, does this still race with new lookups?)
diff --git a/fs/ceph/mds_client.h b/fs/ceph/mds_client.h
index feea9376a034..63253691f2f2 100644
--- a/fs/ceph/mds_client.h
+++ b/fs/ceph/mds_client.h
@@ -615,6 +615,7 @@ struct ceph_mds_client {
 	/* protected by mutex */
 	u32			 s_cap_auths_num;
 	struct ceph_mds_cap_auth *s_cap_auths;
+	bool			 s_cap_auths_deny; /* one of them can deny */
 
 	char nodename[__NEW_UTS_LEN + 1];
 };
@@ -699,8 +700,8 @@ extern void ceph_queue_cap_unlink_work(struct ceph_mds_client *mdsc);
 extern int ceph_iterate_session_caps(struct ceph_mds_session *session,
 				     int (*cb)(struct inode *, int mds, void *),
 				     void *arg);
-extern int ceph_mds_check_access(struct ceph_mds_client *mdsc, char *tpath,
-				 int mask);
+int ceph_mds_check_inode_access(struct ceph_mds_client *mdsc,
+				struct inode *inode, int mask);
 
 extern void ceph_mdsc_pre_umount(struct ceph_mds_client *mdsc);
 

-- 
2.53.0

