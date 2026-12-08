From: Felix Huang <akafelixab@gmail.com>
Date: Tue, 08 Dec 2026 02:42:05 +0000
Subject: [PATCH] ocfs2: use kmemdup() for inode block snapshot
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ocfs2-kmemdup-v1-1-fc7319de03f7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHxuF2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwML3fzktGIj3ezc1NyU0gJdA8NEi8QUc0sTo8REJaCegqLUtMwKsHn
 RsbW1ACFxTuBfAAAA
X-Change-ID: 20261208-ocfs2-kmemdup-01a8ad7942aa
To: Mark Fasheh <mark@fasheh.com>, Joel Becker <jlbec@evilplan.org>, 
 Joseph Qi <joseph.qi@linux.alibaba.com>, Heming Zhao <heming.zhao@suse.com>
Cc: ocfs2-devel@lists.linux.dev, Andrew Morton <akpm@linux-foundation.org>, 
 linux-mm@kvack.org, kernel test robot <lkp@intel.com>, 
 Felix Huang <akafelixab@gmail.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796697726; l=1710;
 i=akafelixab@gmail.com; h=from:subject:message-id;
 bh=fQffZDMJmXvdaytFZr+FeEZPh1u5abAjmL7A2hEibaM=;
 b=TqdUJfarsofA+dOItWF9K1pqDteksSsmjO5zy1kEjrXjhojhfXH+QjP66PnhtwXEi8O1Dp8PR
 XvMv80ipEUzCwCyPObCX6nuc+GnYnL3dwYgq+itmrMg+js7ksTtnOEH
X-Developer-Key: i=akafelixab@gmail.com; a=ed25519;
 pk=6MoLrBqDKJkot4/sEt5Pr+LeVaA+/rrfU9vhtrwkj1A=
X-Endpoint-Received: by B4 Relay for akafelixab@gmail.com/default with auth_id=1725
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace kmalloc() followed by memcpy() with kmemdup() when snapshotting
the inode block before filecheck repair.  This simplifies the code
without changing the allocation flags, copy size, error handling, or
snapshot lifetime.

No functional changes intended.

Reported-by: kernel test robot <lkp@intel.com>
Closes: https://lore.kernel.org/oe-kbuild-all/20261207111358.DjlJKfBq-lkp@intel.com/
Signed-off-by: Felix Huang <akafelixab@gmail.com>
---
Cleanup for a Coccinelle warning reported by the kernel test robot
against akpm-mm mm-nonmm-unstable (the commit id in the report,
6a1a4080bd91, no longer exists after a rebase).  This patch is based on
the branch as of d69357a7d8dc.

Build tested with CONFIG_OCFS2_FS=m and =y.
---
 fs/ocfs2/inode.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/fs/ocfs2/inode.c b/fs/ocfs2/inode.c
index bf3b30da86d22638721f8cb9db15be57352e367b..e42e0a06e8840e26916388f6409c6ddc5d924175 100644
--- a/fs/ocfs2/inode.c
+++ b/fs/ocfs2/inode.c
@@ -2291,10 +2291,9 @@ static int ocfs2_filecheck_repair_inode_block(struct super_block *sb,
 	 * taken afterwards would record that stray flip rather than what was
 	 * read from disk.  A field by field undo would not restore it either.
 	 */
-	orig = kmalloc(sb->s_blocksize, GFP_NOFS);
+	orig = kmemdup(bh->b_data, sb->s_blocksize, GFP_NOFS);
 	if (!orig)
 		return -OCFS2_FILECHECK_ERR_FAILED;
-	memcpy(orig, bh->b_data, sb->s_blocksize);
 
 	rc = ocfs2_filecheck_validate_inode_block(sb, bh);
 	if (!rc)

---
base-commit: d69357a7d8dcf4c815773d1f8c2f300b5dd19c82
change-id: 20261208-ocfs2-kmemdup-01a8ad7942aa

Best regards,
-- 
Felix Huang <akafelixab@gmail.com>

