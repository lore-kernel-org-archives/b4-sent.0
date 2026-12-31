From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 02:07:40 +0100
Subject: [PATCH] ceph: fix error pointer dereference in
 ceph_handle_snapdir()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-snapdir-errptr-v1-1-29fc49c74299@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywrCMBBG4Vcps3bApFAvryIucvlrx0UMM1UKp
 e/eqMtvcc5KBhUYXbuVFB8xeZUGd+goTaE8wJKbyR/94HzvOKFObCXULMpQrbNyjzGfEeMQThd
 qZVWMsvyut/vf9o5PpPm7om3bAW0VQvl3AAAA
X-Change-ID: 20261231-ceph-snapdir-errptr-3efd8ebb6a79
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Dan Carpenter <dan@pereq.eu>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798679264; l=2244;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=YxyoecZg1utsQlIXxBIuzMWsA3Cp9bNyEfm1fYvPoFs=;
 b=n/Qyq/DC7Qa+yjP2VpsTka7mu8rC/VNcTrqbjwyKmjU2/YjFId63IwQNqiO/cfPE+NKGLwNRk
 9KDhvSteTx9BmQZHPRdEJF9EokhMtsOASMphgYwCryGasYIVtSMSmX7
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_get_snapdir() returns an error pointer on failure, for example
-ENOMEM when ceph_get_inode() cannot allocate the inode.
d_splice_alias() passes that error on and the callers check for it, but
the debug message in between uses ceph_vinop(inode), which dereferences
the error pointer when the message is enabled.

d_splice_alias() can also fail by itself. It has then already dropped
the inode reference, so the inode must not be used in that case either.

Return the error right after d_splice_alias(), which covers both cases.

Tested on a KASAN kernel with the debug message enabled:

  case                                  without patch    with patch
  stat .snap, inode allocation fails    oops             -ENOMEM
  open .snap, inode allocation fails    oops             -ENOMEM
  d_splice_alias() failure (simulated)  use-after-free   error returned

The allocation failures were injected with failslab. For the last case
the call was replaced with iput(), a delay with drop_caches, and -ELOOP.

Fixes: 38d46409c463 ("ceph: print cluster fsid and client global_id in all debug logs")
Reported-by: Dan Carpenter <dan@pereq.eu>
Closes: https://lore.kernel.org/ceph-devel/azT-VdZfKlScuxwQ@stanley.mountain/
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
This fixes the Smatch warning reported by Dan Carpenter. The error
pointer is only dereferenced when the debug message is enabled.
---
 fs/ceph/dir.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/fs/ceph/dir.c b/fs/ceph/dir.c
index 08030007c26b..d104f8d6b0ab 100644
--- a/fs/ceph/dir.c
+++ b/fs/ceph/dir.c
@@ -746,6 +746,10 @@ struct dentry *ceph_handle_snapdir(struct ceph_mds_request *req,
 		struct inode *inode = ceph_get_snapdir(parent);
 
 		res = d_splice_alias(inode, dentry);
+		/* on error, inode is an ERR_PTR or its reference is gone */
+		if (IS_ERR(res))
+			return res;
+
 		doutc(cl, "ENOENT on snapdir %p '%pd', linking to "
 		      "snapdir %p %llx.%llx. Spliced dentry %p\n",
 		      dentry, dentry, inode, ceph_vinop(inode), res);

---
base-commit: f5661c82a09311edac82bf05f08d74b188e8fc2f
change-id: 20261231-ceph-snapdir-errptr-3efd8ebb6a79

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

