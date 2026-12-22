From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:22 +0100
Subject: [PATCH v7 6/9] ntfs: return an error from readdir when the index
 cannot be read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ntfs-metadata-folio-nofs-v7-6-7b0302ea8641@proton.me>
References: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
In-Reply-To: <20261222-ntfs-metadata-folio-nofs-v7-0-7b0302ea8641@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4077;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=Yg0riHxICbHg9KZPN3CYRIYo5Ygbrw5pFC3b96O/YkI=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5XY3/e2aq+vyL3R1pp6+rlO//dqFs6zVKWbd2+NSH
 23n1SnqKGVhEONikBVTZOn4fyPEJ+Tbp2VxWn0wc1iZQIYwcHEKwEQ0/jH8jy+6qDU/Pf+muKz9
 uWrX+er/Iou0BbvPuMhoJ4mc/SnawsjwxbIqY2F0ja3QOvaP0zi7pYKmvjzpE1ffXbFYutg+7RI
 HAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_readdir() returns 0 when it cannot read an index block, runs out
of memory or finds a damaged index. The directory then looks shorter
than it is, or empty, and "rm -r" or a backup goes on without
the missing names. ntfs_index_walk_up() also returns NULL, as at the end
of the index, when it cannot read a parent block.

Return the error. getdents64() drops it when it already has names
to return, but the next call starts after them and meets it again.
An error about an entry behind the one where the caller stops
is not returned, since the caller has not got there.

tests/ntfs_readdir_error.sh in linux-ntfs [1] fails without this change.

Link: https://github.com/xerrni/linux-ntfs [1]
Fixes: 0a8ac0c1fa0b ("ntfs: update directory operations")
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/dir.c   | 27 +++++++++++++++++----------
 fs/ntfs/index.c |  8 ++++----
 2 files changed, 21 insertions(+), 14 deletions(-)

diff --git a/fs/ntfs/dir.c b/fs/ntfs/dir.c
index de734a3d003..801368e9be6 100644
--- a/fs/ntfs/dir.c
+++ b/fs/ntfs/dir.c
@@ -832,7 +832,8 @@ static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
 			if (!err || (next->flags & INDEX_ENTRY_END)) {
 				next = ntfs_index_next(next, ictx);
 				if (IS_ERR_OR_NULL(next)) {
-					err = next ? PTR_ERR(next) : -ENOENT;
+					err = PTR_ERR_OR_ZERO(next);
+					private->end_in_iterate = !next;
 					goto out;
 				}
 			}
@@ -864,12 +865,15 @@ static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
 	}
 
 	/* Find the index root attribute in the mft record. */
-	if (ntfs_attr_lookup(AT_INDEX_ROOT, I30, 4, CASE_SENSITIVE, 0, NULL, 0,
-				ctx)) {
-		ntfs_error(sb, "Index root attribute missing in directory inode %llu",
-				ndir->mft_no);
+	err = ntfs_attr_lookup(AT_INDEX_ROOT, I30, 4, CASE_SENSITIVE, 0, NULL,
+			0, ctx);
+	if (err) {
+		if (err == -ENOENT) {
+			ntfs_error(sb, "Index root attribute missing in directory inode %llu",
+				   ndir->mft_no);
+			err = -EIO;
+		}
 		ntfs_attr_put_search_ctx(ctx);
-		err = -ENOMEM;
 		goto out;
 	}
 
@@ -1042,10 +1046,6 @@ static int ntfs_readdir_fill(struct file *file, const struct dir_context *actor,
 		kfree(cnir);
 	}
 
-	if (err) {
-		private->end_in_iterate = true;
-		err = 0;
-	}
 	ntfs_index_ctx_put(ictx);
 	kfree(nir);
 	kfree(ra);
@@ -1152,6 +1152,13 @@ static int ntfs_readdir(struct file *file, struct dir_context *actor)
 			       fn->file_name_length * sizeof(__le16));
 		}
 		private->curr_pos = actor->pos;
+		/* The error is about an entry that was not reached yet. */
+		if (stop)
+			err = 0;
+		/*
+		 * getdents() drops an error if it returned names. The next call
+		 * then starts after them and meets it again.
+		 */
 		if (err || stop || private->end_in_iterate)
 			break;
 
diff --git a/fs/ntfs/index.c b/fs/ntfs/index.c
index b951d8db6d6..179097966de 100644
--- a/fs/ntfs/index.c
+++ b/fs/ntfs/index.c
@@ -2296,7 +2296,7 @@ static struct index_entry *ntfs_index_walk_up(struct index_entry *ie,
 					&ictx->ir->index,
 					ictx->parent_pos[ictx->pindex]);
 			else
-				entry = NULL;
+				entry = ERR_PTR(-EIO);
 		} else {
 			/* up into non-root node */
 			vcn = ictx->parent_vcn[ictx->pindex];
@@ -2305,10 +2305,10 @@ static struct index_entry *ntfs_index_walk_up(struct index_entry *ie,
 					&ictx->ib->index,
 					ictx->parent_pos[ictx->pindex]);
 			} else
-				entry = NULL;
+				entry = ERR_PTR(-EIO);
 		}
 		ictx->entry = entry;
-	} while (entry && (ictx->pindex > 0) &&
+	} while (!IS_ERR_OR_NULL(entry) && (ictx->pindex > 0) &&
 		 (entry->flags & INDEX_ENTRY_END));
 	return entry;
 }
@@ -2381,7 +2381,7 @@ struct index_entry *ntfs_index_next(struct index_entry *ie, struct ntfs_index_co
 	}
 
 	/* return NULL if stuck at end of a block */
-	if (next && (next->flags & INDEX_ENTRY_END))
+	if (!IS_ERR_OR_NULL(next) && (next->flags & INDEX_ENTRY_END))
 		next = NULL;
 
 	return next;

-- 
2.56.1

