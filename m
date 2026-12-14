From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 13 Dec 2026 18:51:43 -0600
Subject: [PATCH] NFS: Bound the hostname copy in legacy binary mount data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kbug-l2572-v1-1-d87fe8af78ab@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAJ49H2sC/yXMQQ5AMBBA0avIrDXRESquIhZag0GQVkUi7q5Yv
 sX/FziyTA7K6AJLBztelwAZR2CGZulJcBsMmGAuUaZi0r4XM2YKhaIWpdEFqURDCDZLHZ/frKp
 /O69HMvt7gPt+AJvhvvhuAAAA
X-Change-ID: 20261213-kbug-l2572-7ed21cb8e70b
To: Trond Myklebust <trondmy@kernel.org>, Anna Schumaker <anna@kernel.org>
Cc: Benjamin Coddington <bcodding@hammerspace.com>, 
 Chuck Lever <cel@kernel.org>, Tom Talpey <tom@talpey.com>, 
 linux-nfs@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797209502; l=1686;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=z6z8ECwDUx8EU4+CAq30hMxC/062pZ9GqsQs8ODwHLg=;
 b=GJerJRJVIMgaU/AT1YDhPx5nxGNvUGes9ZD6eXO3qx3vfMeZGzpN2+di1DjfbDGIZ7ItuPsX2
 ZO2oOnFtM4cC5I68aZMLHegvfKQMM4Dx/SMvefV2FtT2BSgieuHePO7
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nfs23_parse_monolithic() calls kstrdup() on the fixed-size hostname
field of the binary mount data supplied by user space. The field is
not guaranteed to be NUL-terminated, so strlen() can run past the end
of the 4 KiB mount data copy and read adjacent slab memory. Use
kstrndup() bounded by the field size.

Found by a static analysis tool.

Fixes: 2283f8d6ed21 ("NFS: use in-kernel mount argument structure for nfsv[23] mounts")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/nfs/fs_context.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/nfs/fs_context.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/fs/nfs/fs_context.c b/fs/nfs/fs_context.c
index 0f65cd4aa591..04dbe877eb2d 100644
--- a/fs/nfs/fs_context.c
+++ b/fs/nfs/fs_context.c
@@ -1239,7 +1239,9 @@ static int nfs23_parse_monolithic(struct fs_context *fc,
 		if (!(data->flags & NFS_MOUNT_TCP))
 			ctx->nfs_server.protocol = XPRT_TRANSPORT_UDP;
 		/* N.B. caller will free nfs_server.hostname in all cases */
-		ctx->nfs_server.hostname = kstrdup(data->hostname, GFP_KERNEL);
+		ctx->nfs_server.hostname = kstrndup(data->hostname,
+						    sizeof(data->hostname) - 1,
+						    GFP_KERNEL);
 		if (!ctx->nfs_server.hostname)
 			goto out_nomem;
 

---
base-commit: ba92c8e1771d5abde20da68570e7a5b1a2c63f1f
change-id: 20261213-kbug-l2572-7ed21cb8e70b

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

