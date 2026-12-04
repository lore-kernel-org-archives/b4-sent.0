From: Karthick Kumaran <karthickkumaran.asv@gmail.com>
Date: Fri, 04 Dec 2026 15:15:18 -0800
Subject: [PATCH] btrfs: release path before ending transaction in verity
 item helpers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-btrfs-verity-release-path-v1-1-4ff9dd47f8e5@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MMQqAMAxA0atIZgO1qBSvIg61phoQlaSIIt7d4
 viH9x9QEiaFrnhA6GTlfctRlQWExW8zIU+5wRrbVtbUOCaJimdW6UahlbwSHj4t2Ljog5ucCTZ
 C9odQ5Ot/98P7fsY2A7hrAAAA
X-Change-ID: 20261204-btrfs-verity-release-path-58fac8d80c2f
To: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Boris Burkov <boris@bur.io>, Eric Biggers <ebiggers@google.com>
Cc: linux-btrfs@vger.kernel.org, 
 Karthick Kumaran <karthickkumaran.asv@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796426126; l=4148;
 i=karthickkumaran.asv@gmail.com; s=20261201; h=from:subject:message-id;
 bh=Dl+CQa1Glwy2XhnCbIA+6Y+n8qFgdBMNKk9Idxw1xQU=;
 b=fKlFZ8nNyROwdxAlNJSJ+bIFtfMmpwN/T+ARMaHGe725LX8KjPvDLrlCVnC8NYLSybYUVE/Q6
 ztUgK9PnMP0B9Jfn5K6GbuIZVXArq3E3Y2a3aEb8dmvEPSSD8YYwF9t
X-Developer-Key: i=karthickkumaran.asv@gmail.com; a=ed25519;
 pk=HwK16Nrj8POCgNqn86RsHS7oXoo+y5CTJNTtHf95UBQ=
X-Endpoint-Received: by B4 Relay for karthickkumaran.asv@gmail.com/20261201 with auth_id=1715
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drop_verity_items() and write_key_bytes() use a BTRFS_PATH_AUTO_FREE
path that is only freed when the function returns. Both release the
path before btrfs_end_transaction() on their normal per-item path, but
not on every exit:

 - drop_verity_items() breaks out of its loop when there are no more
   items of the given type (path->slots[0] == 0, or the previous key is
   for another inode or key type) and calls btrfs_end_transaction()
   with the leaf, and possibly upper nodes, still write locked from
   btrfs_search_slot(..., cow=1). This is the normal way the loop ends,
   so it happens on every fs-verity enable and on every cleanup of a
   failed or interrupted enable.

 - drop_verity_items() does the same when btrfs_del_items() fails.

 - write_key_bytes() does the same when btrfs_insert_empty_item()
   fails with -EEXIST, where btrfs_search_slot() found the key and left
   the path locked.

Tree locks must not be held across btrfs_end_transaction(). It may
insert pending block group items, which searches and locks other trees,
and it drops the handle's writer count, which lets a waiting commit go
ahead. The commit write locks every dirty extent buffer to write it out
(lock_extent_buffer_for_io()), and the leaf we still hold is dirty in
that transaction, so the committing task blocks on our lock. Today the
functions return right after, so the commit only stalls until the path
is freed, but it is the same lock inversion that turns into a deadlock
as soon as anything that waits for the transaction runs before the path
is released. Lockdep does not report it.

Tracing drop_verity_items() with the function tracer during 100
fs-verity enables shows btrfs_end_transaction() called with the leaf
still write locked, which is only unlocked later from btrfs_free_path(),
on all 200 drop_verity_items() calls; with this patch on none of them.

Found by the Sashiko automated review of linux-btrfs patches.

Release the path before ending the transaction on all of these exits.
In drop_verity_items() funnel the error exits through the common exit
so the release is done in one place.

Link: https://sashiko.dev/#/bug/linux-b28e7923-735f-4781-b6d9-ce76311edb53
Fixes: 146054090b08 ("btrfs: initial fsverity support")
Signed-off-by: Karthick Kumaran <karthickkumaran.asv@gmail.com>
---
 fs/btrfs/verity.c | 22 ++++++++++++++++------
 1 file changed, 16 insertions(+), 6 deletions(-)

diff --git a/fs/btrfs/verity.c b/fs/btrfs/verity.c
index 79ace98714ad..4ef2390355ce 100644
--- a/fs/btrfs/verity.c
+++ b/fs/btrfs/verity.c
@@ -154,8 +154,7 @@ static int drop_verity_items(struct btrfs_inode *inode, u8 key_type)
 				break;
 			path->slots[0]--;
 		} else if (ret < 0) {
-			btrfs_end_transaction(trans);
-			return ret;
+			break;
 		}
 
 		btrfs_item_key_to_cpu(path->nodes[0], &key, path->slots[0]);
@@ -171,15 +170,20 @@ static int drop_verity_items(struct btrfs_inode *inode, u8 key_type)
 		 * items
 		 */
 		ret = btrfs_del_items(trans, root, path, path->slots[0], 1);
-		if (ret) {
-			btrfs_end_transaction(trans);
-			return ret;
-		}
+		if (ret)
+			break;
 		count++;
 		btrfs_release_path(path);
 		btrfs_end_transaction(trans);
 	}
+	/*
+	 * The search above can leave the path holding write locks on the leaf
+	 * (and possibly upper nodes). Release them before ending the transaction.
+	 */
+	btrfs_release_path(path);
 	btrfs_end_transaction(trans);
+	if (ret < 0)
+		return ret;
 	return count;
 }
 
@@ -257,6 +261,12 @@ static int write_key_bytes(struct btrfs_inode *inode, u8 key_type, u64 offset,
 
 		ret = btrfs_insert_empty_item(trans, root, path, &key, copy_bytes);
 		if (ret) {
+			/*
+			 * On -EEXIST the search succeeded and the path still
+			 * holds write locks, release them before ending the
+			 * transaction.
+			 */
+			btrfs_release_path(path);
 			btrfs_end_transaction(trans);
 			break;
 		}

---
base-commit: 14bf1d1d36414abf5f7f5b8e69a1810617c5f22f
change-id: 20261204-btrfs-verity-release-path-58fac8d80c2f

Best regards,
-- 
Karthick Kumaran <karthickkumaran.asv@gmail.com>

