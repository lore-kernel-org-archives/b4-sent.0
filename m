From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 30 Nov 2026 17:56:19 -0600
Subject: [PATCH] ocfs2: don't free a NULL chunk in
 ocfs2_local_quota_add_chunk()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-kbug-l1059-ocfs2-quota-v1-1-ea88bd28639b@gmail.com>
X-B4-Tracking: v=1; b=H4sIACINDmsC/yXMwQ6CMAyA4VchPdukK0Kir2I8sFmgaJiuzJgQ3
 t0px+/w/yuYJBWDc7VCkreaxrnAHSoIYzcPgnorBiZunasJ7z4P+HDUnDCG3hhfOS4d+iNxaEU
 8E0GJn0l6/fzHl+tuy36SsPxusG1fOOryIXoAAAA=
X-Change-ID: 20261130-kbug-l1059-ocfs2-quota-b402c6eeb200
To: Mark Fasheh <mark@fasheh.com>, Joel Becker <jlbec@evilplan.org>, 
 Joseph Qi <joseph.qi@linux.alibaba.com>
Cc: Heming Zhao <heming.zhao@suse.com>, Jan Kara <jack@suse.cz>, 
 ocfs2-devel@lists.linux.dev, stable@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796082979; l=3251;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=hU7L1nno1ezhxTiJY0rqbyPrOi0DXh7w/cCBz0dL5eY=;
 b=3zZ504Tjx8I31dIsY3mA4ysjIC9ZmPdyhCiCgGelB2T/JVWJGqPc68ulToPGfNSkz9T2bQIxi
 au3w+MsKY8cDm/If1AbzWkElXVWNCagiz+MuCtapUiWXDaZ1Zifkh9o
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ocfs2_local_quota_add_chunk() allocates the in-memory chunk only after
the local quota file has been extended. If ocfs2_extend_no_holes() or
ocfs2_simple_size_update() fails, for example with -ENOSPC on a full
filesystem, or if kmem_cache_alloc() fails, the function jumps to the
out label with chunk still NULL. The out label then calls
kmem_cache_free(ocfs2_qf_chunk_cachep, NULL).

Unlike kfree(), kmem_cache_free() does not accept NULL. It calls
virt_to_slab() on the pointer and reads the struct page derived from
address 0. This can oops, or warn about freeing an object that is not
from a slab page.

Allocate the chunk before the file is extended and return right away if
the allocation fails. Every jump to the out label then has a valid
chunk to free. A failed allocation also no longer leaves the local
quota file grown by two unused blocks.

Found by a static analysis tool.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: 9e33d69f553a ("ocfs2: Implementation of local and global quota file handling")
Cc: stable@vger.kernel.org
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
An alternative was to keep the allocation where it was and guard the free
with "if (chunk)". Allocating first also stops a failed allocation from
leaving the local quota file two blocks larger.

Two related issues on this error path predate the patch and are left out of
it. If ocfs2_simple_size_update() or the chunk initialisation fails, the
extended local quota file is not shrunk back. Also, ocfs2_acquire_dquot()
does not undo the dq_use_count it has already committed when
ocfs2_create_local_dquot() fails. Happy to send separate patches if wanted.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/ocfs2/quota_local.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/ocfs2/quota_local.c | 13 +++++++------
 1 file changed, 7 insertions(+), 6 deletions(-)

diff --git a/fs/ocfs2/quota_local.c b/fs/ocfs2/quota_local.c
index 8be76fa784ac..5a241d465f46 100644
--- a/fs/ocfs2/quota_local.c
+++ b/fs/ocfs2/quota_local.c
@@ -1003,6 +1003,13 @@ static struct ocfs2_quota_chunk *ocfs2_local_quota_add_chunk(
 	struct buffer_head *bh = NULL, *dbh = NULL;
 	u64 p_blkno;
 
+	chunk = kmem_cache_alloc(ocfs2_qf_chunk_cachep, GFP_NOFS);
+	if (!chunk) {
+		status = -ENOMEM;
+		mlog_errno(status);
+		return ERR_PTR(status);
+	}
+
 	/* We are protected by dqio_sem so no locking needed */
 	status = ocfs2_extend_no_holes(lqinode, NULL,
 				       i_size_read(lqinode) + 2 * sb->s_blocksize,
@@ -1018,12 +1025,6 @@ static struct ocfs2_quota_chunk *ocfs2_local_quota_add_chunk(
 		goto out;
 	}
 
-	chunk = kmem_cache_alloc(ocfs2_qf_chunk_cachep, GFP_NOFS);
-	if (!chunk) {
-		status = -ENOMEM;
-		mlog_errno(status);
-		goto out;
-	}
 	/* Local quota info and two new blocks we initialize */
 	handle = ocfs2_start_trans(OCFS2_SB(sb),
 			OCFS2_LOCAL_QINFO_WRITE_CREDITS +

---
base-commit: 19cc08c1a6a650f8e54c0461ff198be6448f425d
change-id: 20261130-kbug-l1059-ocfs2-quota-b402c6eeb200

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

