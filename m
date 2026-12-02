From: bob <bobmcd@tuta.io>
Date: Thu, 03 Dec 2026 01:21:25 +0530
Subject: [PATCH] fuse: fix stale @dax kernel-doc for struct fuse_conn::vdax
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-h1-fuse-vdax-doc-v1-1-266ddef82cf0@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQqDQAyF4atI1g2YVCx6ldKFZjI1LrRMqgji3
 TvW5Qfv/Tu4JlOHttgh6Wpu85RBtwJk6Ka3ooVs4JJr4vKO0TYcCOPiimvoNgyzIDNFkUdsqKk
 gXz9J8+6ffb4u+9KPKt+zBcfxA9Kvf7l4AAAA
X-Change-ID: 20261203-fix-h1-fuse-vdax-doc-221fcc7f9194
To: Miklos Szeredi <miklos@szeredi.hu>, Amir Goldstein <amir73il@gmail.com>
Cc: Miklos Szeredi <mszeredi@redhat.com>, fuse-devel@lists.linux.dev, 
 bob <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796241092; l=1730;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=ctNCiw3VswF0Wwc/h3re6TjSP2B3VE3FZqziZHdgmIU=;
 b=t9GQ9dr6JBLkEjFCRfV5tnkWozBJsZrfHfhRDT4SGL0ZiSv45+c1YGVWyTTaF2T0j2kBmW85d
 b9XUF4cXMipAx4FARCW9grZU3cZWsZaPnh/ap4f1Swg1Flgf+F9+BTU
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit b6397651e5ef ("fuse: use "vdax" naming for virtiofs DAX")
renamed the member 'dax' of struct fuse_conn to 'vdax', but the
kernel-doc comment above it still documents '@dax'. scripts/kernel-doc
therefore warns:

  fs/fuse/fuse_i.h:824 struct member 'vdax' not described in 'fuse_conn'
  fs/fuse/fuse_i.h:824 Excess struct member 'dax' description in 'fuse_conn'

Update the comment to name the member @vdax. Documentation only, no
functional change.

This issue was found with scripts/kernel-doc by an AI coding assistant
(Claude Opus 5.5), which also drafted this patch. It has been checked
with scripts/kernel-doc -none -Wall (the two warnings above are gone),
and fs/fuse/dev.o, which includes the header, was compile-tested with
W=1 and smatch on x86_64 allmodconfig without new warnings. Not
runtime-tested (documentation-only change).

Fixes: b6397651e5ef ("fuse: use "vdax" naming for virtiofs DAX")
Signed-off-by: bob <bobmcd@tuta.io>
---
fuse: fix stale @dax kernel-doc for struct fuse_conn::vdax
---
 fs/fuse/fuse_i.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/fuse/fuse_i.h b/fs/fuse/fuse_i.h
index e0992fcbcc55..1f32c7a26a95 100644
--- a/fs/fuse/fuse_i.h
+++ b/fs/fuse/fuse_i.h
@@ -802,7 +802,7 @@ struct fuse_conn {
 	/** @vdax_mode: Virtiofs DAX mode */
 	enum fuse_vdax_mode vdax_mode;
 
-	/** @dax: Dax specific conn data, non-NULL if virtiofs DAX is enabled */
+	/** @vdax: Dax specific conn data, non-NULL if virtiofs DAX is enabled */
 	struct fuse_conn_vdax *vdax;
 #endif
 

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-h1-fuse-vdax-doc-221fcc7f9194

Best regards,
--  
bob <bobmcd@tuta.io>

