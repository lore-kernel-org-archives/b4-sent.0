From: Christopher Lusk <clusk@northecho.dev>
Date: Mon, 07 Dec 2026 22:12:30 -0500
Subject: [PATCH RFC v2 2/2] ext4: don't report a truncate's -EINTR as a
 filesystem error
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-b4-ext4-eintr-v2-2-5131ab55a302@northecho.dev>
References: <20261207-b4-ext4-eintr-v2-0-5131ab55a302@northecho.dev>
In-Reply-To: <20261207-b4-ext4-eintr-v2-0-5131ab55a302@northecho.dev>
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, linux-ext4@vger.kernel.org, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 linux-doc@vger.kernel.org, Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796699551; l=12133;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=v9uIDsZG/dwNMeGfUttkzaKtJC4njrZEwjm20qwkLts=;
 b=wujsEeorsT0Nu/20zoa2AqJNBhpR5cHDvS4wvEmECsFej/OO061GjGqlTg0tjswwyAi6HgnlU
 ++/XFUIjfPMDCAE6Wu3rQ1pXa+McVqIZyTKRzqhBlbv5cQ46NMiFA8K
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With buffered_iomap, ext4 zeroes the tail of the EOF block through
iomap_zero_range(), which fails with -EINTR when a fatal signal is
pending. A truncate whose zeroing finds a fatal signal pending gets that
-EINTR, and ext4_setattr() reports it through ext4_std_error(), which
marks the filesystem in error and, with errors=remount-ro, remounts it
read-only.

A truncate-down zeroes after it has recorded the new size (and, with a
journal, added the inode to the orphan list), so it can't back out
there: have ext4_truncate() zero with iomap_zero_range_nosigcheck().
Its other callers get the same: cleanup after a failed extending write,
orphan cleanup, eviction (which sets the size to 0 first, so it has
nothing to zero) and fs-verity setup and cleanup (a filesystem with the
verity feature doesn't enable buffered_iomap, so nothing changes for
them).

A truncate-up, and a truncate to the same size, zero before they record
a size or the times, so they keep the check: when it finds a fatal
signal pending, they fail with -EINTR, and ext4_setattr() returns that
without reporting it. The truncate helpers tell ext4_setattr() when it
was that zeroing which failed with -EINTR, and only then does it skip
the report; any other error, including any from a truncate-down, is
handled as before. ext4_truncate_up() now sets the times only after the
zeroing succeeds, so a truncate-up whose zeroing fails, killed or for
any other reason, doesn't set them. What came before the zeroing stays
done: a truncate to the same size has dropped the page cache past EOF,
and ext4_setattr() may already have removed privilege xattrs (which
updates the ctime and the iversion) or, in the same call, changed the
owner and its quota, and the inode's jbd2 inode stays attached.

Other zeroing, for buffered writes that start past EOF, fallocate and
punch hole, keeps its current behaviour: it can still fail with -EINTR
when it reaches iomap_write_begin(), and those paths return the error
without reporting it.

Found by LLM-driven ext4 concurrency testing.

Fixes: 68738d77ce86 ("ext4: implement partial block zero range path using iomap")
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
 fs/ext4/inode.c | 100 +++++++++++++++++++++++++++++++++++++++++++-------------
 1 file changed, 77 insertions(+), 23 deletions(-)

diff --git a/fs/ext4/inode.c b/fs/ext4/inode.c
index 07a62d8569d3..5ff10a4212bc 100644
--- a/fs/ext4/inode.c
+++ b/fs/ext4/inode.c
@@ -4882,7 +4882,7 @@ static int ext4_block_journalled_zero_range(struct inode *inode, loff_t from,
 
 static int ext4_block_iomap_zero_range(struct inode *inode, loff_t from,
 				       loff_t length, bool *did_zero,
-				       bool *zero_written)
+				       bool *zero_written, bool nosigcheck)
 {
 	int ret;
 
@@ -4904,9 +4904,14 @@ static int ext4_block_iomap_zero_range(struct inode *inode, loff_t from,
 		WARN_ON_ONCE(!inode_is_locked(inode) &&
 			!rwsem_is_locked(&inode->i_mapping->invalidate_lock));
 
-	ret = iomap_zero_range(inode, from, length, did_zero,
-			       ext4_iomap_zero_next, &ext4_iomap_write_ops,
-			       NULL);
+	if (nosigcheck)
+		ret = iomap_zero_range_nosigcheck(inode, from, length, did_zero,
+						  ext4_iomap_zero_next,
+						  &ext4_iomap_write_ops, NULL);
+	else
+		ret = iomap_zero_range(inode, from, length, did_zero,
+				       ext4_iomap_zero_next,
+				       &ext4_iomap_write_ops, NULL);
 	if (ret)
 		return ret;
 
@@ -4930,7 +4935,7 @@ static int ext4_block_iomap_zero_range(struct inode *inode, loff_t from,
  */
 static int ext4_block_zero_range(struct inode *inode,
 				 loff_t from, loff_t length, bool *did_zero,
-				 bool *zero_written)
+				 bool *zero_written, bool nosigcheck)
 {
 	unsigned blocksize = inode->i_sb->s_blocksize;
 	unsigned int max = blocksize - (from & (blocksize - 1));
@@ -4950,7 +4955,8 @@ static int ext4_block_zero_range(struct inode *inode,
 							did_zero);
 	} else if (ext4_inode_buffered_iomap(inode)) {
 		return ext4_block_iomap_zero_range(inode, from, length,
-						   did_zero, zero_written);
+						   did_zero, zero_written,
+						   nosigcheck);
 	}
 	return ext4_block_do_zero_range(inode, from, length, did_zero,
 					zero_written);
@@ -5080,8 +5086,14 @@ int ext4_iomap_sync_zeroed_eof(struct inode *inode, loff_t offset, loff_t end)
  * This required during truncate up and performing append writes. We need
  * to physically zero the tail end of that block so it doesn't yield old
  * data if the file is grown.
+ *
+ * ext4_truncate() passes @nosigcheck after a truncate-down has recorded
+ * the new size (and, with a journal, the orphan), and for its other
+ * callers: iomap_write_begin() then skips its check for a pending fatal
+ * signal, so that check can't fail the zeroing with -EINTR.
  */
-int ext4_block_zero_eof(struct inode *inode, loff_t from, loff_t end)
+static int __ext4_block_zero_eof(struct inode *inode, loff_t from,
+				 loff_t end, bool nosigcheck)
 {
 	unsigned int blocksize = i_blocksize(inode);
 	unsigned int offset;
@@ -5109,7 +5121,7 @@ int ext4_block_zero_eof(struct inode *inode, loff_t from, loff_t end)
 		length = blocksize - offset;
 
 	err = ext4_block_zero_range(inode, from, length,
-				    &did_zero, &zero_written);
+				    &did_zero, &zero_written, nosigcheck);
 	if (err)
 		return err;
 	/*
@@ -5138,6 +5150,11 @@ int ext4_block_zero_eof(struct inode *inode, loff_t from, loff_t end)
 	trace_ext4_block_zero_eof(inode, from, length, did_zero, zero_written);
 	return 0;
 }
+
+int ext4_block_zero_eof(struct inode *inode, loff_t from, loff_t end)
+{
+	return __ext4_block_zero_eof(inode, from, end, false);
+}
 EXPORT_SYMBOL_FOR_EXT4_TEST(ext4_block_zero_eof);
 
 /*
@@ -5172,7 +5189,7 @@ int ext4_zero_partial_blocks(struct inode *inode, loff_t lstart, loff_t length,
 	if (start == end &&
 	    (partial_start || (partial_end != sb->s_blocksize - 1))) {
 		err = ext4_block_zero_range(inode, lstart, length, &did_zero,
-					    NULL);
+					    NULL, false);
 		if (did_zero)
 			*partial_zeroed |= (EXT4_PARTIAL_ZERO_START |
 					    EXT4_PARTIAL_ZERO_END);
@@ -5181,7 +5198,7 @@ int ext4_zero_partial_blocks(struct inode *inode, loff_t lstart, loff_t length,
 	/* Handle partial zero out on the start of the range */
 	if (partial_start) {
 		err = ext4_block_zero_range(inode, lstart, sb->s_blocksize,
-					    &did_zero, NULL);
+					    &did_zero, NULL, false);
 		if (err)
 			return err;
 		if (did_zero)
@@ -5191,7 +5208,8 @@ int ext4_zero_partial_blocks(struct inode *inode, loff_t lstart, loff_t length,
 	if (partial_end != sb->s_blocksize - 1) {
 		did_zero = false;
 		err = ext4_block_zero_range(inode, byte_end - partial_end,
-					    partial_end + 1, &did_zero, NULL);
+					    partial_end + 1, &did_zero, NULL,
+					    false);
 		if (err)
 			return err;
 		if (did_zero)
@@ -5524,16 +5542,19 @@ EXPORT_SYMBOL_FOR_EXT4_TEST(ext4_inode_attach_jinode);
  * to the right of the truncation point in a crashed ext4 filesystem.  But
  * that's fine - as long as they are linked from the inode, the post-crash
  * ext4_truncate() run will find them and release them.
+ *
+ * With @interrupted NULL (a truncate-down that has recorded the new size,
+ * and ext4_truncate()'s callers), iomap_write_begin() skips its fatal signal
+ * check while zeroing the EOF block. Otherwise the check stays, and if the
+ * zeroing fails with -EINTR, before any blocks are freed, *@interrupted is set.
  */
-int ext4_truncate(struct inode *inode)
+static int __ext4_truncate(struct inode *inode, bool *interrupted)
 {
 	struct ext4_inode_info *ei = EXT4_I(inode);
 	unsigned int credits;
 	int err = 0, err2;
 	handle_t *handle;
 
-	KUNIT_STATIC_STUB_REDIRECT(ext4_truncate, inode);
-
 	/*
 	 * There is a possibility that we're either freeing the inode
 	 * or it's a completely new inode. In those cases we might not
@@ -5564,9 +5585,13 @@ int ext4_truncate(struct inode *inode)
 			goto out_trace;
 
 		/* Zero to the end of the block containing i_size */
-		err = ext4_block_zero_eof(inode, inode->i_size, LLONG_MAX);
-		if (err)
+		err = __ext4_block_zero_eof(inode, inode->i_size, LLONG_MAX,
+					    !interrupted);
+		if (err) {
+			if (interrupted && err == -EINTR)
+				*interrupted = true;
 			goto out_trace;
+		}
 	}
 
 	if (ext4_test_inode_flag(inode, EXT4_INODE_EXTENTS))
@@ -5632,6 +5657,13 @@ int ext4_truncate(struct inode *inode)
 	trace_ext4_truncate_exit(inode);
 	return err;
 }
+
+int ext4_truncate(struct inode *inode)
+{
+	KUNIT_STATIC_STUB_REDIRECT(ext4_truncate, inode);
+
+	return __ext4_truncate(inode, NULL);
+}
 EXPORT_SYMBOL_FOR_EXT4_TEST(ext4_truncate);
 
 static inline u64 ext4_inode_peek_iversion(const struct inode *inode)
@@ -7018,7 +7050,8 @@ static inline void ext4_set_inode_size(struct inode *inode, loff_t newsize)
 	up_write(&EXT4_I(inode)->i_data_sem);
 }
 
-static int ext4_truncate_up(struct inode *inode, loff_t oldsize, loff_t newsize)
+static int ext4_truncate_up(struct inode *inode, loff_t oldsize, loff_t newsize,
+			    bool *interrupted)
 {
 	ext4_lblk_t old_lblk, new_lblk;
 	handle_t *handle;
@@ -7030,13 +7063,20 @@ static int ext4_truncate_up(struct inode *inode, loff_t oldsize, loff_t newsize)
 			return ret;
 	}
 
-	inode_set_mtime_to_ts(inode, inode_set_ctime_current(inode));
+	/*
+	 * The size and times haven't been set yet, so a fatal signal may still
+	 * fail the zeroing with -EINTR; ext4_setattr() doesn't report that.
+	 */
 	if (!IS_ALIGNED(oldsize, i_blocksize(inode))) {
 		ret = ext4_block_zero_eof(inode, oldsize, LLONG_MAX);
-		if (ret)
+		if (ret) {
+			if (ret == -EINTR)
+				*interrupted = true;
 			return ret;
+		}
 	}
 
+	inode_set_mtime_to_ts(inode, inode_set_ctime_current(inode));
 	handle = ext4_journal_start(inode, EXT4_HT_INODE, 3);
 	if (IS_ERR(handle))
 		return PTR_ERR(handle);
@@ -7061,7 +7101,7 @@ static int ext4_truncate_up(struct inode *inode, loff_t oldsize, loff_t newsize)
 }
 
 static int ext4_truncate_down(struct inode *inode, loff_t oldsize,
-			      loff_t newsize, int *orphan)
+			      loff_t newsize, int *orphan, bool *interrupted)
 {
 	ext4_lblk_t start_lblk;
 	handle_t *handle;
@@ -7113,9 +7153,12 @@ static int ext4_truncate_down(struct inode *inode, loff_t oldsize,
 	 * Truncate pagecache after we've waited for commit in data=journal
 	 * mode to make pages freeable.  Call ext4_truncate() even if
 	 * i_size didn't change to truncate possible preallocated blocks.
+	 * A shrink has recorded the new size, so a fatal signal must not fail
+	 * its EOF zeroing; a truncate to the same size hasn't recorded
+	 * anything, so its zeroing may still fail with -EINTR.
 	 */
 	truncate_pagecache(inode, newsize);
-	return ext4_truncate(inode);
+	return __ext4_truncate(inode, newsize < oldsize ? NULL : interrupted);
 }
 
 /*
@@ -7148,6 +7191,7 @@ int ext4_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 	struct inode *inode = d_inode(dentry);
 	int error, rc = 0;
 	int orphan = 0;
+	bool interrupted = false;
 	const unsigned int ia_valid = attr->ia_valid;
 	bool inc_ivers = true;
 
@@ -7266,14 +7310,24 @@ int ext4_setattr(const struct mnt_idmap *idmap, struct dentry *dentry,
 		}
 
 		if (attr->ia_size > oldsize)
-			error = ext4_truncate_up(inode, oldsize, attr->ia_size);
+			error = ext4_truncate_up(inode, oldsize, attr->ia_size,
+						 &interrupted);
 		else {
 			/* Shrink or do not change i_size. */
 			error = ext4_truncate_down(inode, oldsize,
-						   attr->ia_size, &orphan);
+						   attr->ia_size, &orphan,
+						   &interrupted);
 		}
 
 		filemap_invalidate_unlock(inode->i_mapping);
+
+		/*
+		 * A truncate-up, or a truncate to the same size, killed while
+		 * zeroing the EOF block fails with -EINTR before it has
+		 * recorded a size or times: that's not a filesystem error.
+		 */
+		if (interrupted)
+			return error;
 	}
 
 	if (!error) {

-- 
2.56.1

