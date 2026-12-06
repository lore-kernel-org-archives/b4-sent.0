From: Yihan Yang <yihany5@illinois.edu>
Date: Sun, 06 Dec 2026 16:40:31 -0600
Subject: [PATCH] apparmor: fix NULL dentry deref in policy_get_link()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-kbug-l1060-apparmor-v1-1-9e7c13239775@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAF7kFWsC/yXMQQqDMBBA0avIrB2YRBDsVcRFEkcdWzVMaimId
 2+qy7f4/4DEKpzgURyg/JEk25phygLC5NaRUfpssGRrY8ng0+8jvgzVhC5Gp8um6N3Q9L6yVaA
 GchmVB/le17a7nXY/c3j/V3CeP4GB/3Z3AAAA
X-Change-ID: 20261201-kbug-l1060-apparmor-baf9db323c09
To: John Johansen <john.johansen@canonical.com>, 
 Georgia Garcia <georgia.garcia@canonical.com>
Cc: Paul Moore <paul@paul-moore.com>, James Morris <jmorris@namei.org>, 
 "Serge E. Hallyn" <serge@hallyn.com>, 
 Seth Arnold <seth.arnold@canonical.com>, apparmor@lists.ubuntu.com, 
 linux-security-module@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Yihan Yang <yihany5@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796596830; l=3092;
 i=yihany5@illinois.edu; s=20261202; h=from:subject:message-id;
 bh=j3bQ/0Q8W5qpdMMzJc0VtIXR7X3Gsm/wSZ06nfw5U0k=;
 b=AJz2qkyzcreS1lgbYLgDXOb893yf3HWM6Yp+qu0lynogBbudS0jUw0XkYcErIB6HZILxiaeQ+
 ctANSJPyCwgAFZdwPZ4vazLsMeOrwwkDdaEfQ8xvwIanP/+xX26Qy5D
X-Developer-Key: i=yihany5@illinois.edu; a=ed25519;
 pk=ARRu2uE58lMxOa0a0T9PhX70oHN1wkRQMsWDfHrM3tE=
X-Endpoint-Received: by B4 Relay for yihany5@illinois.edu/20261202 with auth_id=1716
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

policy_get_link() jumps to the directory of the caller's policy
namespace with dget(ns_dir(ns)), without holding ns->lock and without
checking the result. When a namespace is removed, __aafs_ns_rmdir()
clears ns->dents[] under ns->lock, so a task whose label still
resolves to the removed namespace gets a NULL dentry here.
nd_jump_link() then dereferences path->dentry->d_inode and the kernel
oopses on a lookup of the apparmorfs "policy" link.

This happens without any race with nested namespaces: destroying a
child namespace redirects its unconfined label to the parent's, and
aa_get_newest_label() follows only one proxy hop, so a task labelled
in the removed child resolves to the removed parent, whose dents have
been cleared. It can also happen when the lookup races with the
removal.

  KASAN: null-ptr-deref in range [0x0000000000000030-0x0000000000000037]
  RIP: 0010:nd_jump_link+0x15b/0x320
  Call Trace:
   policy_get_link+0xd3/0x1a0
   pick_link+0xa4e/0x1390
   step_into_slowpath+0x77f/0xf10
   path_lookupat+0x480/0xa70
   filename_lookup+0x1d1/0x560
   vfs_statx+0xb3/0x340

Read ns_dir() and take the dentry reference under ns->lock, and fail
the lookup with -ENOENT if the namespace directory is gone.

Found by a static analysis tool.

Fixes: a481f4d91783 ("apparmor: add custom apparmorfs that will be used by policy namespace files")
Cc: stable@vger.kernel.org
Signed-off-by: Yihan Yang <yihany5@illinois.edu>
---
Tested on next-20261201 (x86_64, KASAN, QEMU): with :foo: removed while a task
confined in :foo//bar: stats /sys/kernel/security/apparmor/policy, the unpatched
kernel hits a KASAN null-ptr-deref from policy_get_link() and panics; patched,
stat() fails with ENOENT. A control run without the removal is clean on both.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  security/apparmor/apparmorfs.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 security/apparmor/apparmorfs.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/security/apparmor/apparmorfs.c b/security/apparmor/apparmorfs.c
index a99366467217..a4bbd47613c8 100644
--- a/security/apparmor/apparmorfs.c
+++ b/security/apparmor/apparmorfs.c
@@ -2872,8 +2872,15 @@ static const char *policy_get_link(struct dentry *dentry,
 		return ERR_PTR(-ECHILD);
 
 	ns = aa_get_current_ns();
-	path.mnt = mntget(aafs_mnt);
+	/* ns->lock serializes against __aafs_ns_rmdir() clearing ns->dents */
+	mutex_lock_nested(&ns->lock, ns->level);
 	path.dentry = dget(ns_dir(ns));
+	mutex_unlock(&ns->lock);
+	if (!path.dentry) {
+		aa_put_ns(ns);
+		return ERR_PTR(-ENOENT);
+	}
+	path.mnt = mntget(aafs_mnt);
 	error = nd_jump_link(&path);
 	aa_put_ns(ns);
 

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261201-kbug-l1060-apparmor-baf9db323c09

Best regards,
--  
Yihan Yang <yihany5@illinois.edu>

