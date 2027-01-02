From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 02 Jan 2027 05:37:01 +0100
Subject: [PATCH v2 2/2] ceph: don't treat every LSM as one that uses
 security xattrs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ceph-security-xattr-wanted-v2-2-6c0a568374c3@clyso.com>
References: <20270102-ceph-security-xattr-wanted-v2-0-6c0a568374c3@clyso.com>
In-Reply-To: <20270102-ceph-security-xattr-wanted-v2-0-6c0a568374c3@clyso.com>
To: Paul Moore <paul@paul-moore.com>, James Morris <jmorris@namei.org>, 
 "Serge E. Hallyn" <serge@hallyn.com>, 
 Stephen Smalley <stephen.smalley.work@gmail.com>, 
 Casey Schaufler <casey@schaufler-ca.com>, Ilya Dryomov <idryomov@gmail.com>, 
 Alex Markuze <amarkuze@redhat.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: =?utf-8?q?Ondrej_Mosn=C3=A1=C4=8Dek?= <omosnacek@gmail.com>, 
 =?utf-8?q?Micka=C3=ABl_Sala=C3=BCn?= <mic@digikod.net>, 
 =?utf-8?q?G=C3=BCnther_Noack?= <gnoack@google.com>, 
 ceph-devel@vger.kernel.org, linux-security-module@vger.kernel.org, 
 selinux@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, Zhipeng Li <qiuxinyidian@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864626; l=3814;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=ISabtiGpnwxd7FTHpqQzZ0j0GqW+Lk2lXRW1BmOB8xI=;
 b=uBgFoq5klN1NCndcwstLp5LUvpThPHx23EqjCyF2qcO74Gr2GDcxNNM1xO+iTynQfU1JEWIat
 X+yEiwlzFWACEknjeTc7SxFUOX7MDLMzy+aBAJ00bvoV2dYbcRd0jgH
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_security_xattr_wanted() and ceph_security_xattr_deadlock() take a
set inode->i_security as "the LSM reads a security xattr of the inode in
d_instantiate()". Only SELinux and Smack do that, but i_security is set
as soon as any enabled LSM asks for an inode blob, and Landlock, the BPF
LSM and IMA/EVM do so as well.

With SELinux and Smack off, readdir therefore does not link a new inode
to its dentry ("security xattr deadlock"), and the inode and its caps are
dropped again. "ls -l" then has to look up every file and get its
attributes from the MDS in separate requests. If another client has just
written the files, those requests can also wait for the MDS journal, up
to 5 seconds each on an MDS that does not flush it for them.

Ask the LSM framework with security_d_instantiate_xattr() instead.
Nothing changes when SELinux or Smack is enabled.

Number of the 300 new dentries that readdir skips, by enabled LSM (the
kernel has IMA and EVM built in, they are enabled in every row):

  lsm=                                     without   with
  selinux                                  300       300
  smack                                    300       300
  landlock                                 300       0
  bpf                                      300       0
  lockdown,yama,integrity,landlock,bpf     300       0
  capability                               300       0

ls -lta (cold cache) of 1200 files of 4k, 3 seconds after another client
created them, on a cluster of ceph main (764a27d2e60b), whose MDS flushes
the journal for such requests. Release kernel, SELinux and Smack off,
Landlock on, 6 runs each:

                     without              with
  MDS requests       2768 - 3043          1323 - 1975
  seconds, median    1.91 (1.83 - 2.73)   1.44 (1.22 - 2.23)

With SELinux in enforcing mode, a confined domain that may read only one
of two file types got exactly the right 150 of 300 files, and EACCES for
the others, with and without this patch. That was checked after readdir
with a cold cache and after another client had changed the labels. With
Smack, all 300 labels set by another client were read back right (its
CIPSO labels on kernel sockets, which break libceph mounts, were stubbed
out for the test).

xfstests (419 generic and ceph tests, of which 284 don't run on ceph) on
a KASAN and lockdep kernel, Landlock on, this series together with fixes
for writeback that are posted separately: the same results as without
them, except that generic/029 and generic/732 failed once each with
"umount: target is busy". Repeating 12 such tests 720 times gave that
error once with the patches and twice without.

Fixes: 315f24088048 ("ceph: fix security xattr deadlock")
Reported-by: Zhipeng Li <qiuxinyidian@gmail.com>
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/xattr.c | 10 ++++++++--
 1 file changed, 8 insertions(+), 2 deletions(-)

diff --git a/fs/ceph/xattr.c b/fs/ceph/xattr.c
index 39634c777c4e..c38110a4bb67 100644
--- a/fs/ceph/xattr.c
+++ b/fs/ceph/xattr.c
@@ -1381,16 +1381,22 @@ static const struct xattr_handler ceph_other_xattr_handler = {
 };
 
 #ifdef CONFIG_SECURITY
+/*
+ * A set i_security does not mean that an LSM reads an xattr of the inode in
+ * d_instantiate(): Landlock, for example, attaches a blob to every inode
+ * without using any xattr.
+ */
 bool ceph_security_xattr_wanted(struct inode *in)
 {
-	return in->i_security != NULL;
+	return in->i_security && security_d_instantiate_xattr();
 }
 
 bool ceph_security_xattr_deadlock(struct inode *in)
 {
 	struct ceph_inode_info *ci;
 	bool ret;
-	if (!in->i_security)
+
+	if (!ceph_security_xattr_wanted(in))
 		return false;
 	ci = ceph_inode(in);
 	spin_lock(&ci->i_ceph_lock);

-- 
2.53.0

