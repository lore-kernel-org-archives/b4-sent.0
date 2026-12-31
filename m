From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:35 +0100
Subject: [PATCH 06/11] ceph: check permissions in RCU path walk mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-6-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=5497;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=kljlfKKF/Jg0P4gaRCr8mC/eFkFgyiLqhBqovRXwwSc=;
 b=mzelgOWoQLTYPMQnOqD/dQU/yCL9tBrdfOU6/Ny3mOZxImSnLwLarkj1xKP2SldnW/IKnYLpY
 EWigmb+fuAAA4eS16gzwjcHIYR2D9byHwFylNLoUw6GfNUTP9njZ6BB
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_permission() returns -ECHILD for MAY_NOT_BLOCK, so that no path walk
on CephFS gets past its first directory in RCU mode, although
ceph_d_revalidate() can handle it: each walk starts over in ref mode and
takes and drops a reference to every dentry on the way.  Threads that
work below one directory all change the lockref of that dentry and its
parents.

With AUTH_SHARED, which is what the ref walk asks for as well,
generic_permission() can check the mode, the owner and a cached ACL in
RCU mode: it returns -ECHILD itself if it would need an ACL that is not
cached.  Do that, and return -ECHILD only if the cap is missing.
ceph_caps_issued_mask_metric() moves to caps.c for that, and takes
i_ceph_lock itself.

The check needs the inode, which is freed after a grace period, and fsc
and mdsc, which ceph_kill_sb() frees after bdi_unregister() has waited
for one.

ceph_d_revalidate() is now called in RCU mode for each component.  Do not
print the dentry's offset in its debug message: ceph_d_release() may have
cleared d_fsdata already.

28 threads, latency in us, median of 5 runs, release kernel, cluster of
three OSDs and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
stat         before    670   43.5  57.9  60.4  66.6  73.7    127    399
             after     842   33.8  49.2  51.2  55.8  67.6   99.3    324
stat, deep   before    606   46.1  61.4  66.6  76.8  93.2    123    615
             after     812   34.8  49.2  52.2  58.4  70.7   95.2    472
open, own    before    395   71.7  90.1  95.2   104   116    176   1096
             after     539   51.2  68.6  73.7  78.8  88.1    152    472
open, shared before    386   73.7  91.1  96.3   105   115    166    368
             after     516   55.3  71.7  75.8  80.9  87.0    152    302

"stat" and "own" are of one file per thread, each in its own directory
below a common one, "deep" of files in one directory five levels down,
"shared" of files in one directory.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c  | 25 +++++++++++++++++++++++++
 fs/ceph/dir.c   |  3 +--
 fs/ceph/inode.c | 15 +++++++++++++--
 fs/ceph/super.h | 12 +++---------
 4 files changed, 42 insertions(+), 13 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index 60c6dacde55d..634c2a3e2ebc 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -1066,6 +1066,31 @@ int __ceph_caps_issued_mask_metric(struct ceph_inode_info *ci, int mask,
 	return r;
 }
 
+int ceph_caps_issued_mask_metric(struct ceph_inode_info *ci, int mask,
+				 int touch)
+{
+	int r;
+
+	spin_lock(&ci->i_ceph_lock);
+	r = __ceph_caps_issued_mask_metric(ci, mask, touch);
+	spin_unlock(&ci->i_ceph_lock);
+	return r;
+}
+
+/* Like the above with touch set, but only count a hit, not a miss. */
+bool ceph_caps_issued_mask_hit(struct ceph_inode_info *ci, int mask)
+{
+	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(&ci->netfs.inode);
+	bool hit;
+
+	spin_lock(&ci->i_ceph_lock);
+	hit = __ceph_caps_issued_mask(ci, mask, 1);
+	spin_unlock(&ci->i_ceph_lock);
+	if (hit)
+		ceph_update_cap_hit(&fsc->mdsc->metric);
+	return hit;
+}
+
 /*
  * Return true if mask caps are currently being revoked by an MDS.
  */
diff --git a/fs/ceph/dir.c b/fs/ceph/dir.c
index 4a6eed65a8e3..7d4e7794e18d 100644
--- a/fs/ceph/dir.c
+++ b/fs/ceph/dir.c
@@ -2063,8 +2063,7 @@ static int ceph_d_revalidate(struct inode *dir, const struct qstr *name,
 
 	inode = d_inode_rcu(dentry);
 
-	doutc(cl, "%p '%pd' inode %p offset 0x%llx nokey %d\n",
-	      dentry, dentry, inode, ceph_dentry(dentry)->offset,
+	doutc(cl, "%p '%pd' inode %p nokey %d\n", dentry, dentry, inode,
 	      !!(dentry->d_flags & DCACHE_NOKEY_NAME));
 
 	mdsc = ceph_sb_to_fs_client(dir->i_sb)->mdsc;
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index cdb4622bd463..4f6592659dfe 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -3223,8 +3223,19 @@ int ceph_permission(const struct mnt_idmap *idmap, struct inode *inode,
 {
 	int err;
 
-	if (mask & MAY_NOT_BLOCK)
-		return -ECHILD;
+	if (mask & MAY_NOT_BLOCK) {
+		/*
+		 * RCU path walk: the inode may be going away, but it and
+		 * the mds client stay until the end of the grace period.
+		 * Without the cap the walk starts over in ref mode, which
+		 * then counts the miss.
+		 */
+		if (ceph_snap(inode) != CEPH_SNAPDIR &&
+		    !ceph_caps_issued_mask_hit(ceph_inode(inode),
+					       CEPH_CAP_AUTH_SHARED))
+			return -ECHILD;
+		return generic_permission(idmap, inode, mask);
+	}
 
 	err = ceph_do_getattr(inode, CEPH_CAP_AUTH_SHARED, false);
 
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index f0890218b39b..266dadaa200e 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -921,15 +921,9 @@ static inline int ceph_caps_issued(struct ceph_inode_info *ci)
 	return issued;
 }
 
-static inline int ceph_caps_issued_mask_metric(struct ceph_inode_info *ci,
-					       int mask, int touch)
-{
-	int r;
-	spin_lock(&ci->i_ceph_lock);
-	r = __ceph_caps_issued_mask_metric(ci, mask, touch);
-	spin_unlock(&ci->i_ceph_lock);
-	return r;
-}
+int ceph_caps_issued_mask_metric(struct ceph_inode_info *ci, int mask,
+				 int touch);
+bool ceph_caps_issued_mask_hit(struct ceph_inode_info *ci, int mask);
 
 static inline int __ceph_caps_dirty(struct ceph_inode_info *ci)
 {

-- 
2.53.0

