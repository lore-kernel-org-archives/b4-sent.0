From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:29 +0100
Subject: [PATCH v8 03/16] ntfs: reserve the clusters of a compression block
 before allocating
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v8-3-5d8186590318@proton.me>
References: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2902;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=zjhUJj4OBGZKqywy0Mz5R5Ya0lydnTouxULx9m6HuwY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5R63L5hmVum15PRuU5u1di7b1oWP05yVjXQLgt5aF
 nb8LZ/aUcrCIMbFICumyNLx/0aIT8i3T8vitPpg5rAygQxh4OIUgInUJjIyHPgknDxL1kFYePWa
 +TL++0T/qXAwqU3+u6skR1m8hDOkm+F/mlbU+wbTGUvD34pMnlS+KKxtW1yCno76E82m+S/Oxf5
 jAgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since the previous patch, a compression block takes its clusters run
by run. When several compressed writes compete for the last free
clusters of a fragmented volume, each can take a part of them. Then none
finds the rest, and all fail with -ENOSPC although there is room
for some.

With 40 clusters free in holes of two, four writers that need 16 each
should always see two writes succeed. In 141 of 300 rounds with 512-byte
clusters fewer did, and in 51 of 300 with 4 KiB clusters.

Reserve the whole block before allocating its first run, as delayed
allocation does, and take the runs out of that reservation.

Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 25 +++++++++++++++++++++----
 1 file changed, 21 insertions(+), 4 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index f5317fbc51c..79f81ed7924 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1348,7 +1348,9 @@ static void ntfs_copy_cb(struct page **pages, int pages_per_cb,
  *
  * A contiguous request returns a single run, which can be shorter than asked
  * for when the free space is fragmented.  Ask again for the rest until @count
- * clusters are allocated, and return them as one runlist.
+ * clusters are allocated, and return them as one runlist.  All of them are
+ * reserved first, so that writers that compete for the last free clusters do
+ * not each take a part and then all fail.
  */
 static struct runlist_element *ntfs_cb_cluster_alloc(struct ntfs_volume *vol,
 						     s64 vcn, s64 count)
@@ -1362,13 +1364,28 @@ static struct runlist_element *ntfs_cb_cluster_alloc(struct ntfs_volume *vol,
 		return ERR_PTR(-ENOMEM);
 
 	/*
-	 * Compressed data is written right away and never reserved delayed
-	 * allocation: the clusters reserved for other files are not free.
+	 * The clusters reserved for the delayed allocation of other files are
+	 * not free.  The lock keeps the check and the reservation together.
 	 */
+	if (!NVolFreeClusterKnown(vol))
+		wait_event(vol->free_waitq, NVolFreeClusterKnown(vol));
+	down_write(&vol->lcnbmp_lock);
+	if (ntfs_available_clusters_count(vol, count) < count) {
+		up_write(&vol->lcnbmp_lock);
+		kvfree(rlc);
+		return ERR_PTR(-ENOSPC);
+	}
+	ntfs_hold_dirty_clusters(vol, count);
+	up_write(&vol->lcnbmp_lock);
+
 	while (got < count) {
+		/* This takes the clusters out of the reservation. */
 		rl = ntfs_cluster_alloc(vol, vcn + got, count - got, -1,
-					DATA_ZONE, false, true, false);
+					DATA_ZONE, false, true, true);
 		if (IS_ERR(rl)) {
+			down_write(&vol->lcnbmp_lock);
+			ntfs_release_dirty_clusters(vol, count - got);
+			up_write(&vol->lcnbmp_lock);
 			if (n && ntfs_cluster_free_from_rl(vol, rlc))
 				ntfs_error(vol->sb, "Failed to free hot clusters.");
 			kvfree(rlc);

-- 
2.56.1

