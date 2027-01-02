From: Fedor Truntsev <ftruncev@gmail.com>
Date: Fri, 01 Jan 2027 22:42:20 -0600
Subject: [PATCH v2] btrfs: tree-log: avoid O(n^2) ordered extent scan in
 log_extent_csums()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-btrfs-log-csums-cursor-v2-1-4a43204c7876@gmail.com>
X-B4-Tracking: v=1; b=H4sIACuAOGsC/x3MMQqAMAxA0atIZgO1DkWvIg61jRpQK4mKIN7d4
 viG/x9QEiaFtnhA6GLltGXYsoAw+20i5JgN1lhnKlPhcMiouKQJg56rYjhFk2AzeGpcdHX0EXK
 8C418/+Ouf98PtClqomgAAAA=
To: fdmanana@suse.com, dsterba@suse.com
Cc: linux-kernel@vger.kernel.org, mason@kernel.org, 
 linux-btrfs@vger.kernel.org, Josef Bacik <josef@bacik.io>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864939; l=4706;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=stRQZyr3MKUeU14Grsw9rfPmq35rtXybKmWwF/xPcFw=;
 b=C09xMRc9kejlIsvR3hPb/f/D0AXhqwbP2K0wTz+iwsZ1gNfrSOedVCW3RjSXk5P5Tg0yklYkh
 xlbgOUIWLASB9tXhIZgFKnSUVmJQ//jdvXESM6uufIE6/GQlPgB8q0W
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the fast-fsync path, btrfs_get_ordered_extents_for_logging() builds
ctx->ordered_extents from inode->ordered_tree in strictly ascending,
non-overlapping file_offset order, and btrfs_log_changed_extents() sorts
the collected extent_maps (up to SZ_16K) in ascending em->start order
via list_sort(..., extent_cmp).

Despite both lists being sorted in ascending file-offset order,
log_extent_csums() restarts list_for_each_entry() from the head of
ctx->ordered_extents for every extent_map, resulting in O(N * M)
traversal when many ordered extents are pending during fast fsync.

Maintain a two-pointer cursor across calls from
btrfs_log_changed_extents() -> log_one_extent() -> log_extent_csums(),
advancing the cursor past entries with ordered_end <= em->start so each
ordered extent is skipped at most once (O(N + M) total). Entries
spanning past em_end remain at the cursor for subsequent extent_maps,
and ctx->ordered_extents itself is left intact for post-loop cleanup.

Compiled with W=1 (0 warnings) and boot-tested on Linux 7.4.0 x86_64 KVM
with Btrfs fast-fsync stress tests and CONFIG_PROVE_LOCKING=y (0
warnings).

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
Changes since v1:
- Resend via b4 to prevent Gmail line-wrapping of diff hunk headers.
- Drop obsolete clm@fb.com Cc (replaced with mason@kernel.org).
---
 fs/btrfs/tree-log.c | 23 +++++++++++++++++------
 1 file changed, 17 insertions(+), 6 deletions(-)

diff --git a/fs/btrfs/tree-log.c b/fs/btrfs/tree-log.c
index a27fbee6c..0fd77a95a 100644
--- a/fs/btrfs/tree-log.c
+++ b/fs/btrfs/tree-log.c
@@ -5090,7 +5090,8 @@ static int log_csums_from_ordered_extent(struct btrfs_trans_handle *trans,
 static int log_extent_csums(struct btrfs_trans_handle *trans,
 			    struct btrfs_inode *inode,
 			    const struct extent_map *em,
-			    struct btrfs_log_ctx *ctx)
+			    struct btrfs_log_ctx *ctx,
+			    struct list_head **ordered_cur)
 {
 	struct btrfs_ordered_extent *ordered;
 	const u64 em_end = btrfs_extent_map_end(em);
@@ -5105,12 +5106,19 @@ static int log_extent_csums(struct btrfs_trans_handle *trans,
 	    em->disk_bytenr == EXTENT_MAP_HOLE)
 		return 0;
 
-	list_for_each_entry(ordered, &ctx->ordered_extents, log_list) {
+	if (*ordered_cur == &ctx->ordered_extents)
+		goto out_csum_root;
+
+	ordered = list_entry(*ordered_cur, struct btrfs_ordered_extent,
+			     log_list);
+	list_for_each_entry_from(ordered, &ctx->ordered_extents, log_list) {
 		const u64 ordered_end = ordered->file_offset + ordered->num_bytes;
 		int ret;
 
-		if (ordered_end <= mod_start)
+		if (ordered_end <= em->start) {
+			*ordered_cur = ordered->log_list.next;
 			continue;
+		}
 		if (em_end <= ordered->file_offset)
 			break;
 
@@ -5144,6 +5152,7 @@ static int log_extent_csums(struct btrfs_trans_handle *trans,
 		mod_start = ordered_end;
 	}
 
+out_csum_root:
 	/* If we're compressed we have to save the entire range of csums. */
 	if (btrfs_extent_map_is_compressed(em)) {
 		ASSERT(mod_start == em->start);
@@ -5161,7 +5170,8 @@ static int log_one_extent(struct btrfs_trans_handle *trans,
 			  struct btrfs_inode *inode,
 			  const struct extent_map *em,
 			  struct btrfs_path *path,
-			  struct btrfs_log_ctx *ctx)
+			  struct btrfs_log_ctx *ctx,
+			  struct list_head **ordered_cur)
 {
 	struct btrfs_drop_extents_args drop_args = { 0 };
 	struct btrfs_root *log = inode->root->log_root;
@@ -5198,7 +5208,7 @@ static int log_one_extent(struct btrfs_trans_handle *trans,
 	btrfs_set_stack_file_extent_ram_bytes(&fi, em->ram_bytes);
 	btrfs_set_stack_file_extent_compression(&fi, compress_type);
 
-	ret = log_extent_csums(trans, inode, em, ctx);
+	ret = log_extent_csums(trans, inode, em, ctx, ordered_cur);
 	if (ret)
 		return ret;
 
@@ -5387,6 +5397,7 @@ static int btrfs_log_changed_extents(struct btrfs_trans_handle *trans,
 {
 	struct btrfs_ordered_extent *ordered;
 	struct btrfs_ordered_extent *tmp;
+	struct list_head *ordered_cur = ctx->ordered_extents.next;
 	struct extent_map *em, *n;
 	LIST_HEAD(extents);
 	struct extent_map_tree *tree = &inode->extent_tree;
@@ -5442,7 +5453,7 @@ static int btrfs_log_changed_extents(struct btrfs_trans_handle *trans,
 
 		write_unlock(&tree->lock);
 
-		ret = log_one_extent(trans, inode, em, path, ctx);
+		ret = log_one_extent(trans, inode, em, path, ctx, &ordered_cur);
 		write_lock(&tree->lock);
 		btrfs_clear_em_logging(inode, em);
 		btrfs_free_extent_map(em);

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270101-btrfs-log-csums-cursor-9bae97d73dad

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

