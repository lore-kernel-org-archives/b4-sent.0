From: Peder Bergan <peder.bergan@gmail.com>
Date: Sun, 20 Dec 2026 12:30:56 +0100
Subject: [PATCH 2/3] btrfs: send: reuse the last clone source inode and
 path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-perf-btrfs-send-clone-source-v1-2-471cfc8a64a4@gmail.com>
References: <20261220-perf-btrfs-send-clone-source-v1-0-471cfc8a64a4@gmail.com>
In-Reply-To: <20261220-perf-btrfs-send-clone-source-v1-0-471cfc8a64a4@gmail.com>
To: David Sterba <dsterba@suse.com>
Cc: Chris Mason <mason@kernel.org>, linux-btrfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797766259; l=7145;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=cJPLluHW+Z4xUnb12j380cVjHm1EomxW9ZO9ok2m0ok=;
 b=zxQIsICVhk51F7xu0vRkoIkBEC52XyhWwVXdI+220Bq0Ne+kUaQk1XOr7mn1beJ62/CUZyZQn
 nszd7SZCqKvCM4PUAJN4ptaGbSLCK8CskN9sn8dU79eWmtcz8Vi0RAZ
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each clone of a fragmented file looks up the source inode item to
check its size. For clones within the send root we look up the same
item again for its generation. For external roots we also resolve
the source pathname from scratch for each clone.

Keep the size and generation returned by the first lookup. Match
the root and inode number and check the commit root address and
generation before reuse. Limit reuse to committed generations, since
a new commit root can be published before writeback completes.

Resolve the source path on demand and reuse it for the same external
read-only source. Keep resolving paths within the send root on every
clone because the receiver may have processed renames in the meantime.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/btrfs/send.c | 102 +++++++++++++++++++++++++++++++++++++++++++-------------
 1 file changed, 79 insertions(+), 23 deletions(-)

diff --git a/fs/btrfs/send.c b/fs/btrfs/send.c
index d991bf4ea02264..6daf6a2f3d1c9f 100644
--- a/fs/btrfs/send.c
+++ b/fs/btrfs/send.c
@@ -85,6 +85,17 @@ struct clone_root {
 	bool is_send_root;
 };
 
+/* The last inode used as a clone source, shared by successive extents. */
+struct clone_source {
+	struct btrfs_root *root;
+	u64 ino;
+	u64 inode_gen;
+	u64 root_bytenr;
+	u64 root_gen;
+	u64 size;
+	struct fs_path *path;
+};
+
 #define SEND_MAX_NAME_CACHE_SIZE			256
 
 /*
@@ -311,6 +322,7 @@ struct send_ctx {
 	struct btrfs_lru_cache dir_utimes_cache;
 
 	struct fs_path cur_inode_path;
+	struct clone_source clone_src;
 };
 
 struct pending_dir_move {
@@ -5226,36 +5238,39 @@ static int send_clone(struct send_ctx *sctx,
 		      struct clone_root *clone_root)
 {
 	int ret = 0;
-	struct fs_path *p;
+	struct fs_path *p = sctx->clone_src.path;
 	struct fs_path *cur_inode_path;
-	u64 gen;
+
+	ASSERT(sctx->clone_src.root == clone_root->root);
+	ASSERT(sctx->clone_src.ino == clone_root->ino);
 
 	cur_inode_path = get_cur_inode_path(sctx);
 	if (IS_ERR(cur_inode_path))
 		return PTR_ERR(cur_inode_path);
 
-	p = fs_path_alloc();
-	if (!p)
-		return -ENOMEM;
+	if (!p) {
+		p = fs_path_alloc();
+		if (!p)
+			return -ENOMEM;
+		sctx->clone_src.path = p;
+	}
 
 	ret = begin_cmd(sctx, BTRFS_SEND_C_CLONE);
 	if (ret < 0)
-		goto out;
+		return ret;
 
 	TLV_PUT_U64(sctx, BTRFS_SEND_A_FILE_OFFSET, offset);
 	TLV_PUT_U64(sctx, BTRFS_SEND_A_CLONE_LEN, len);
 	TLV_PUT_PATH(sctx, BTRFS_SEND_A_PATH, cur_inode_path);
 
 	if (clone_root->is_send_root) {
-		ret = get_inode_gen(sctx->send_root, clone_root->ino, &gen);
-		if (ret < 0)
-			goto out;
-		ret = get_cur_path(sctx, clone_root->ino, gen, p);
-	} else {
+		/* Paths in the send root depend on the receiver's progress. */
+		ret = get_cur_path(sctx, clone_root->ino, sctx->clone_src.inode_gen, p);
+	} else if (!fs_path_len(p)) {
 		ret = get_inode_path(clone_root->root, clone_root->ino, p);
 	}
 	if (ret < 0)
-		goto out;
+		return ret;
 
 	/*
 	 * If the parent we're using has a received_uuid set then use that as
@@ -5278,11 +5293,9 @@ static int send_clone(struct send_ctx *sctx,
 	TLV_PUT_U64(sctx, BTRFS_SEND_A_CLONE_OFFSET,
 			clone_root->offset);
 
-	ret = send_cmd(sctx);
+	return send_cmd(sctx);
 
 tlv_put_failure:
-out:
-	fs_path_free(p);
 	return ret;
 }
 
@@ -5709,6 +5722,51 @@ static int send_capabilities(struct send_ctx *sctx)
 	return ret;
 }
 
+/*
+ * A run of clones often uses the same inode. The source roots are pinned
+ * read-only throughout send. Check the commit root too, so that a change
+ * between lookups invalidates the cached information. Sample its identity
+ * before the search to avoid attributing old results to a newer root.
+ */
+static int prepare_clone_source(struct send_ctx *sctx, const struct clone_root *clone)
+{
+	struct clone_source *src = &sctx->clone_src;
+	struct btrfs_root *root = clone->root;
+	struct btrfs_inode_info info;
+	u64 start;
+	u64 gen;
+	int ret;
+
+	down_read(&root->fs_info->commit_root_sem);
+	if (unlikely(!extent_buffer_uptodate(root->commit_root))) {
+		up_read(&root->fs_info->commit_root_sem);
+		return -EIO;
+	}
+	start = root->commit_root->start;
+	gen = btrfs_header_generation(root->commit_root);
+	up_read(&root->fs_info->commit_root_sem);
+
+	/* A newly published commit root can still be waiting for writeback. */
+	if (root == src->root && clone->ino == src->ino &&
+	    start == src->root_bytenr && gen == src->root_gen &&
+	    gen <= btrfs_get_last_trans_committed(root->fs_info))
+		return 0;
+
+	ret = get_inode_info(root, clone->ino, &info);
+	if (ret < 0)
+		return ret;
+
+	if (src->path)
+		fs_path_reset(src->path);
+	src->root = root;
+	src->ino = clone->ino;
+	src->root_bytenr = start;
+	src->root_gen = gen;
+	src->size = info.size;
+	src->inode_gen = info.gen;
+	return 0;
+}
+
 static int clone_range(struct send_ctx *sctx, struct btrfs_path *dst_path,
 		       struct clone_root *clone_root, const u64 disk_byte,
 		       u64 data_offset, u64 offset, u64 len)
@@ -5716,8 +5774,7 @@ static int clone_range(struct send_ctx *sctx, struct btrfs_path *dst_path,
 	BTRFS_PATH_AUTO_FREE(path);
 	struct btrfs_key key;
 	int ret;
-	struct btrfs_inode_info info;
-	u64 clone_src_i_size = 0;
+	u64 clone_src_i_size;
 
 	/*
 	 * Prevent cloning from a zero offset with a length matching the sector
@@ -5746,11 +5803,10 @@ static int clone_range(struct send_ctx *sctx, struct btrfs_path *dst_path,
 	 * There are inodes that have extents that lie behind its i_size. Don't
 	 * accept clones from these extents.
 	 */
-	ret = get_inode_info(clone_root->root, clone_root->ino, &info);
-	btrfs_release_path(path);
+	ret = prepare_clone_source(sctx, clone_root);
 	if (ret < 0)
 		return ret;
-	clone_src_i_size = info.size;
+	clone_src_i_size = sctx->clone_src.size;
 
 	/*
 	 * We can't send a clone operation for the entire range if we find
@@ -5992,7 +6048,6 @@ static int send_write_or_clone(struct send_ctx *sctx,
 	u64 disk_byte;
 	u64 data_offset;
 	u64 num_bytes;
-	struct btrfs_inode_info info = { 0 };
 
 	end = min_t(u64, btrfs_file_extent_end(path), sctx->cur_inode_size);
 	if (offset >= end)
@@ -6014,11 +6069,11 @@ static int send_write_or_clone(struct send_ctx *sctx,
 	if (end != sctx->cur_inode_size)
 		goto write_data;
 
-	ret = get_inode_info(clone_root->root, clone_root->ino, &info);
+	ret = prepare_clone_source(sctx, clone_root);
 	if (ret < 0)
 		return ret;
 
-	if (clone_root->offset + num_bytes == info.size) {
+	if (clone_root->offset + num_bytes == sctx->clone_src.size) {
 		/*
 		 * The final size of our file matches the end offset, but it may
 		 * be that its current size is larger, so we have to truncate it
@@ -8300,6 +8355,7 @@ long btrfs_ioctl_send(struct btrfs_root *send_root, const struct btrfs_ioctl_sen
 			fput(sctx->send_filp);
 
 		kvfree(sctx->clone_roots);
+		fs_path_free(sctx->clone_src.path);
 		kfree(sctx->send_buf_pages);
 		kvfree(sctx->send_buf);
 		kvfree(sctx->verity_descriptor);

-- 
2.56.1

