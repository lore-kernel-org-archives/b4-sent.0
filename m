From: Peder Bergan <peder.bergan@gmail.com>
Date: Sun, 20 Dec 2026 12:30:57 +0100
Subject: [PATCH 3/3] btrfs: send: reuse the clone source leaf for
 consecutive extents
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-perf-btrfs-send-clone-source-v1-3-471cfc8a64a4@gmail.com>
References: <20261220-perf-btrfs-send-clone-source-v1-0-471cfc8a64a4@gmail.com>
In-Reply-To: <20261220-perf-btrfs-send-clone-source-v1-0-471cfc8a64a4@gmail.com>
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797766259; l=4058;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=Ay48BveLcb8iRxemqFGx7BBWQZKHlzmdcdsc6U20nDk=;
 b=gyDMTiFaQHthIRbGzR0MiJDu720Kaz+/5zh2mEOKvt6lsGjhV1osPoifKinpkwrO9LdWNb48P
 tRh/meGjaQfA9WzOr5x4UreYxnVTy6LurPHGydI2R1goczlQh4xs8Lc
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When successive clones read consecutive file extent items from the
same source inode, clone_range() searches the tree and copies the
same leaf for each item.

Keep the path from the previous lookup. A search with need_commit_sem
leaves a private copy of the leaf with no tree locks held. Release it
when the cached inode or commit root changes.

Use the next slot only when its key exactly matches the source inode,
type and offset. Otherwise fall back to the full search, including the
previous slot check for an extent covering the requested offset. Keep
the existing checks on extent contents, source size and how far the
receiver has progressed when cloning within the send root.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/btrfs/send.c | 43 ++++++++++++++++++++++++++++++++++++++-----
 1 file changed, 38 insertions(+), 5 deletions(-)

diff --git a/fs/btrfs/send.c b/fs/btrfs/send.c
index 6daf6a2f3d1c9f..d1e38bf0f41a47 100644
--- a/fs/btrfs/send.c
+++ b/fs/btrfs/send.c
@@ -94,6 +94,7 @@ struct clone_source {
 	u64 root_gen;
 	u64 size;
 	struct fs_path *path;
+	struct btrfs_path *extent_path;
 };
 
 #define SEND_MAX_NAME_CACHE_SIZE			256
@@ -5758,6 +5759,8 @@ static int prepare_clone_source(struct send_ctx *sctx, const struct clone_root *
 
 	if (src->path)
 		fs_path_reset(src->path);
+	if (src->extent_path)
+		btrfs_release_path(src->extent_path);
 	src->root = root;
 	src->ino = clone->ino;
 	src->root_bytenr = start;
@@ -5767,11 +5770,37 @@ static int prepare_clone_source(struct send_ctx *sctx, const struct clone_root *
 	return 0;
 }
 
+/*
+ * Searches with need_commit_sem leave a private copy of the leaf and no
+ * tree locks. When cloning consecutive extents, the exact source key is
+ * often in the next slot. Otherwise do the normal search, including the
+ * check for a covering extent in the previous slot in clone_range().
+ */
+static int find_clone_extent(const struct clone_root *clone, const struct btrfs_key *key,
+			     struct btrfs_path *path)
+{
+	struct extent_buffer *leaf = path->nodes[0];
+	int slot = path->slots[0] + 1;
+
+	if (leaf && slot < btrfs_header_nritems(leaf)) {
+		struct btrfs_key next;
+
+		btrfs_item_key_to_cpu(leaf, &next, slot);
+		if (btrfs_comp_cpu_keys(&next, key) == 0) {
+			path->slots[0] = slot;
+			return 0;
+		}
+	}
+
+	btrfs_release_path(path);
+	return btrfs_search_slot(NULL, clone->root, key, path, 0, 0);
+}
+
 static int clone_range(struct send_ctx *sctx, struct btrfs_path *dst_path,
 		       struct clone_root *clone_root, const u64 disk_byte,
 		       u64 data_offset, u64 offset, u64 len)
 {
-	BTRFS_PATH_AUTO_FREE(path);
+	struct btrfs_path *path = sctx->clone_src.extent_path;
 	struct btrfs_key key;
 	int ret;
 	u64 clone_src_i_size;
@@ -5795,9 +5824,12 @@ static int clone_range(struct send_ctx *sctx, struct btrfs_path *dst_path,
 	    len == sctx->send_root->fs_info->sectorsize)
 		return send_extent_data(sctx, dst_path, offset, len);
 
-	path = alloc_path_for_send();
-	if (!path)
-		return -ENOMEM;
+	if (!path) {
+		path = alloc_path_for_send();
+		if (!path)
+			return -ENOMEM;
+		sctx->clone_src.extent_path = path;
+	}
 
 	/*
 	 * There are inodes that have extents that lie behind its i_size. Don't
@@ -5833,7 +5865,7 @@ static int clone_range(struct send_ctx *sctx, struct btrfs_path *dst_path,
 	key.objectid = clone_root->ino;
 	key.type = BTRFS_EXTENT_DATA_KEY;
 	key.offset = clone_root->offset;
-	ret = btrfs_search_slot(NULL, clone_root->root, &key, path, 0, 0);
+	ret = find_clone_extent(clone_root, &key, path);
 	if (ret < 0)
 		return ret;
 	if (ret > 0 && path->slots[0] > 0) {
@@ -8356,6 +8388,7 @@ long btrfs_ioctl_send(struct btrfs_root *send_root, const struct btrfs_ioctl_sen
 
 		kvfree(sctx->clone_roots);
 		fs_path_free(sctx->clone_src.path);
+		btrfs_free_path(sctx->clone_src.extent_path);
 		kfree(sctx->send_buf_pages);
 		kvfree(sctx->send_buf);
 		kvfree(sctx->verity_descriptor);

-- 
2.56.1

