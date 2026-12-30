From: Xiubo Li <xiubo.li@clyso.com>
Date: Wed, 30 Dec 2026 04:52:30 +0100
Subject: [PATCH] ceph: don't treat every LSM as one that uses security
 xattrs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-ceph-security-xattr-wanted-v1-1-f121a04a4e47@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ7CMAwAwK9UnrGUBoEEX0EMxnGoGUIVu6Wo6
 t8JMN5yK5hUFYNzt0KVWU2fpaHfdcADlbugpmaIIR77uA/IMg5owlNVf+NC7hVfVFwS0umQOAe
 KOWRowVgl6/LLL9e/bbo9hP07wrZ9ADSY+s1+AAAA
X-Change-ID: 20261230-ceph-security-xattr-wanted-a95dcf0a2f0f
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: =?utf-8?q?Micka=C3=ABl_Sala=C3=BCn?= <mic@digikod.net>, 
 =?utf-8?q?G=C3=BCnther_Noack?= <gnoack@google.com>, 
 ceph-devel@vger.kernel.org, linux-security-module@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zhipeng Li <qiuxinyidian@gmail.com>, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798602760; l=4316;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=hystDC7HVMJLBuBT5vk2q4w8Z7HySRolsMSn05WbRJI=;
 b=/9sTIDg88YE2rlez0uG+9InOuTwIjQn7KgZUZ4FoaD92YRTR4LRtC0emBdmjihwIh8VXc4lQI
 6O95fFK7UzeD9/k57CcxE5Bo16gUMtdCiDQCP+PGsOw8tPVhNCXrQSw
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_security_xattr_wanted() and ceph_security_xattr_deadlock() take a
set inode->i_security as "the LSM reads a security xattr of the inode in
d_instantiate()". Only SELinux and Smack do that, but i_security is set
as soon as any enabled LSM asks for an inode blob, and Landlock and the
BPF LSM do so as well.

With Landlock enabled and SELinux and Smack off, readdir therefore does
not link a new inode to its dentry ("security xattr deadlock"), and the
inode and its caps are dropped again. "ls -l" then has to look up every
file and get its attributes from the MDS in separate requests. If another
client has just written the files, those requests can also wait for the
MDS journal, up to 5 seconds each on an MDS that does not flush it for
them.

Ask the LSMs with security_ismaclabel() whether the SELinux or the Smack
label is in use. Nothing changes when one of the two is enabled.

ls -lta (cold cache) of 1200 files of 4k, 3 seconds after another client
created them. Ceph 18.2.8, SELinux and Smack off, 3 runs each, seconds:

  MDS            LSMs                 without          with
  18.2.8         landlock,apparmor    34.3 34.3 34.5   0.72 0.79 0.81
  18.2.8 + fix   landlock,apparmor    4.2 4.5 8.4      0.62 1.45 1.53
  18.2.8         apparmor (2 runs)    0.56 0.74        0.75 0.80

"fix" is the MDS change that flushes the journal for such requests (ceph
commit 483c915d482). With it, the number of requests drops from about
2530 to 1600.

Number of the 300 new dentries that readdir skips, by enabled LSM:

  LSMs                                without   with
  SELinux (enforcing)                 300       300
  Smack                               300       300
  bpf,landlock,ipe (SELinux off)      300       0
  bpf only                            300       0
  landlock only                       300       0

With SELinux in enforcing mode, a confined domain that may read only one
of two file types got exactly the right 150 of 300 files, and EACCES for
the others, with and without this patch. That was checked after readdir
with a cold cache and after another client had changed the labels.

xfstests (652 ceph and generic tests, 480 of them not run, KASAN and
lockdep kernel) gave the same results with and without this patch, both
with SELinux enforcing and with SELinux off. ceph/006 fails in all four
runs. generic/030 failed once with "umount: target is busy", which also
happens without this patch when several tests run in parallel (31 of 238
runs without, 28 of 247 with it).

Fixes: 315f24088048 ("ceph: fix security xattr deadlock")
Reported-by: Zhipeng Li <qiuxinyidian@gmail.com>
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
This was found with "ls -lta" on a directory that another client had just
filled: more than 30 seconds for 1200 files with Landlock enabled, less
than a second with this patch.

An LSM that isn't in the tree and reads its own security xattr in
d_instantiate() is no longer covered by the workaround for the deadlock.
In the tree only SELinux and Smack do that.
---
 fs/ceph/xattr.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/fs/ceph/xattr.c b/fs/ceph/xattr.c
index 39634c777c4e..dc3a448eba7d 100644
--- a/fs/ceph/xattr.c
+++ b/fs/ceph/xattr.c
@@ -1381,16 +1381,23 @@ static const struct xattr_handler ceph_other_xattr_handler = {
 };
 
 #ifdef CONFIG_SECURITY
+/*
+ * SELinux and Smack read the label xattr of an inode in d_instantiate().
+ * A set i_security alone does not mean that: other LSMs, e.g. Landlock,
+ * attach a blob to every inode without using any security xattr.
+ */
 bool ceph_security_xattr_wanted(struct inode *in)
 {
-	return in->i_security != NULL;
+	return in->i_security &&
+	       (security_ismaclabel(XATTR_SELINUX_SUFFIX) ||
+		security_ismaclabel(XATTR_SMACK_SUFFIX));
 }
 
 bool ceph_security_xattr_deadlock(struct inode *in)
 {
 	struct ceph_inode_info *ci;
 	bool ret;
-	if (!in->i_security)
+	if (!ceph_security_xattr_wanted(in))
 		return false;
 	ci = ceph_inode(in);
 	spin_lock(&ci->i_ceph_lock);

---
base-commit: f5661c82a09311edac82bf05f08d74b188e8fc2f
change-id: 20261230-ceph-security-xattr-wanted-a95dcf0a2f0f

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

