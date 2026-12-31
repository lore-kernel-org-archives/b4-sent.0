From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 20:21:37 +0100
Subject: [PATCH v8 8/9] ntfs: do not end readdir at an empty index block
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ntfs-metadata-folio-nofs-v8-8-03cc4734122a@proton.me>
References: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
In-Reply-To: <20261231-ntfs-metadata-folio-nofs-v8-0-03cc4734122a@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1360;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=vHViiTiYaSYi3SxfAAIJ9xhSpcv3rkaYdxlwTVW+OXY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyz1dZ/2Tojjm6v030Uopkhvi1sc+zJCxb6ehYvZRQP6
 P5bs6Wko5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABOpnczIsE5gxdOrKmIie2W8
 XKftcV7bf/Fv4Cahy8uv8b0snJsruZDhv89lQdH5R0tW9Epz7D7ubcD6TZXx8vcu30aB2o2+Hyd
 UMAAA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_index_next() returns the first entry of the leaf that it walks down
to. When the leaf has no names, that is the end entry, which is
then taken for the end of the whole index, and readdir does not show
the names after that leaf.

Walk up from such an entry, as is already done for the end of a leaf
that has names.

tests/ntfs_readdir_error.sh in linux-ntfs [1] fails without this
change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/index.c | 9 ++++-----
 1 file changed, 4 insertions(+), 5 deletions(-)

diff --git a/fs/ntfs/index.c b/fs/ntfs/index.c
index 9cdb262a6aa..493c4b60f74 100644
--- a/fs/ntfs/index.c
+++ b/fs/ntfs/index.c
@@ -2437,12 +2437,11 @@ struct index_entry *ntfs_index_next(struct index_entry *ie, struct ntfs_index_co
 			next = ntfs_index_walk_down(next, ictx);
 			if (IS_ERR(next))
 				return next;
-		} else {
-
-			/* walk up it has no subnode, nor data */
-			if (flags & INDEX_ENTRY_END)
-				next = ntfs_index_walk_up(next, ictx);
 		}
+
+		/* walk up if there is no data, also from an empty leaf */
+		if (next->flags & INDEX_ENTRY_END)
+			next = ntfs_index_walk_up(next, ictx);
 	}
 
 	/* return NULL if stuck at end of a block */

-- 
2.98.0

