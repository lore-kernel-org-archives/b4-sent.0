From: Mark Korenberg <socketpair@gmail.com>
Date: Mon, 21 Dec 2026 14:15:41 +0500
Subject: [PATCH] btrfs-progs: mkfs: add --keep-compressed option for
 --rootdir
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-mkfs-keep-compressed-v1-1-f7e107cc7fab@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyND3dzstGLd7NTUAt3k/NyCotTi4tQU3RRjc1NjYxNzy6RUCyWgVqB
 4WmYF2Njo2NpaABRcY7NmAAAA
X-Change-ID: 20261221-mkfs-keep-compressed-d37533479be8
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Mark Korenberg <socketpair@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797844540; l=15296;
 i=socketpair@gmail.com; s=20261221; h=from:subject:message-id;
 bh=FYSr06LeIM6rAtISxwar88pnuilbipMHeK1hUQQw1Qo=;
 b=yEj7TEtFksfVr+NyHWh2qbWIeECEcdQFFkFSckVMXtCJGStmY1MzioU4hGBf379Sbe4sMbYeG
 kb5VhROcShLDS5tAsJniJ7LtIfx4Wwk/sGArKHaWha+cWj9+wXiINVm
X-Developer-Key: i=socketpair@gmail.com; a=ed25519;
 pk=wsSr4x+6RODps8jIyUqEEoQJyGcF13SK5Wj8cVy8c/0=
X-Endpoint-Received: by B4 Relay for socketpair@gmail.com/20261221 with auth_id=1946
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Currently, compressed extents of source files are read decompressed and
then either written uncompressed or recompressed with --compress.

With --keep-compressed, if the source is on btrfs, read its compressed
extents with BTRFS_IOC_ENCODED_READ and write them to the image as is,
keeping their compression algorithm.  Other data is written as before,
following --compress and --reflink.

Encoded reads require CAP_SYS_ADMIN; if one fails, mkfs fails.  LZO
extents are kept only if the sector sizes match, since the LZO format
depends on it.

The data backref offset now accounts for the file extent offset, which
is non-zero for partially referenced source extents.

Signed-off-by: Mark Korenberg <socketpair@gmail.com>
---
Tested as root with zstd, zlib and lzo compressed sources, with
--compress, --reflink and -s 16k: btrfs check is clean and btrfs restore
output matches the source.
---
 Documentation/mkfs.btrfs.rst |   7 ++
 mkfs/main.c                  |  16 +++--
 mkfs/rootdir.c               | 168 ++++++++++++++++++++++++++++++++++++-------
 mkfs/rootdir.h               |   3 +-
 4 files changed, 163 insertions(+), 31 deletions(-)

diff --git a/Documentation/mkfs.btrfs.rst b/Documentation/mkfs.btrfs.rst
index 43ed0ffa..96e85612 100644
--- a/Documentation/mkfs.btrfs.rst
+++ b/Documentation/mkfs.btrfs.rst
@@ -248,6 +248,13 @@ OPTIONS
         ioctl instead of copying the bytes. This requires the source files and
         the final image to exist on the same filesystem.
 
+--keep-compressed
+        When used with *--rootdir*, copy compressed extents of source files on
+        btrfs as is, without decompressing and recompressing them, keeping
+        their compression algorithm regardless of *--compress*. This uses the
+        BTRFS_IOC_ENCODED_READ ioctl, which requires CAP_SYS_ADMIN and kernel
+        5.18 or newer; mkfs fails if a compressed extent cannot be read.
+
 --shrink
         Shrink the filesystem to its minimal size, only works with *--rootdir* option.
 
diff --git a/mkfs/main.c b/mkfs/main.c
index 49b00996..bf2436be 100644
--- a/mkfs/main.c
+++ b/mkfs/main.c
@@ -490,6 +490,7 @@ static const char * const mkfs_usage[] = {
 	OPTLINE("", "- nodatacow - disable data CoW, implies nodatasum for regular files"),
 	OPTLINE("", "- nodatasum - disable data checksum only"),
 	OPTLINE("--reflink", "(with --rootdir) write file data by cloning ranges"),
+	OPTLINE("--keep-compressed", "(with --rootdir) keep compressed extents of a btrfs source as is"),
 	OPTLINE("--shrink", "(with --rootdir) shrink the filled filesystem to minimal size"),
 	OPTLINE("-K, --nodiscard", "do not perform whole device TRIM"),
 	OPTLINE("-f, --force", "force overwrite of existing filesystem"),
@@ -1514,7 +1515,7 @@ int BOX_MAIN(mkfs)(int argc, char **argv)
 	int close_ret;
 	int i;
 	bool ssd = false;
-	bool shrink_rootdir = false, do_reflink = false;
+	bool shrink_rootdir = false, do_reflink = false, keep_compressed = false;
 	u64 source_dir_size = 0;
 	u64 min_dev_size;
 	u64 shrink_size;
@@ -1567,6 +1568,7 @@ int BOX_MAIN(mkfs)(int argc, char **argv)
 			GETOPT_VAL_INODE_FLAGS,
 			GETOPT_VAL_COMPRESS,
 			GETOPT_VAL_REFLINK,
+			GETOPT_VAL_KEEP_COMPRESSED,
 		};
 		static const struct option long_options[] = {
 			{ "byte-count", required_argument, NULL, 'b' },
@@ -1597,6 +1599,8 @@ int BOX_MAIN(mkfs)(int argc, char **argv)
 			{ "compress", required_argument, NULL,
 				GETOPT_VAL_COMPRESS },
 			{ "reflink", no_argument, NULL, GETOPT_VAL_REFLINK },
+			{ "keep-compressed", no_argument, NULL,
+				GETOPT_VAL_KEEP_COMPRESSED },
 #if EXPERIMENTAL
 			{ "param", required_argument, NULL, GETOPT_VAL_PARAM },
 			{ "num-global-roots", required_argument, NULL, GETOPT_VAL_GLOBAL_ROOTS },
@@ -1774,6 +1778,9 @@ int BOX_MAIN(mkfs)(int argc, char **argv)
 			case GETOPT_VAL_REFLINK:
 				do_reflink = true;
 				break;
+			case GETOPT_VAL_KEEP_COMPRESSED:
+				keep_compressed = true;
+				break;
 			case GETOPT_VAL_HELP:
 			default:
 				usage(&mkfs_cmd, c != GETOPT_VAL_HELP);
@@ -1811,8 +1818,9 @@ int BOX_MAIN(mkfs)(int argc, char **argv)
 		ret = 1;
 		goto error;
 	}
-	if (do_reflink && source_dir == NULL) {
-		error("the option --reflink must be used with --rootdir");
+	if ((do_reflink || keep_compressed) && source_dir == NULL) {
+		error("the option %s must be used with --rootdir",
+		      do_reflink ? "--reflink" : "--keep-compressed");
 		ret = 1;
 		goto error;
 	}
@@ -2498,7 +2506,7 @@ raid_groups:
 		ret = btrfs_mkfs_fill_dir(trans, source_dir, root,
 					  &subvols, &inode_flags_list,
 					  compression, compression_level,
-					  do_reflink);
+					  do_reflink, keep_compressed);
 		if (ret) {
 			errno = -ret;
 			error("error while filling filesystem: %m");
diff --git a/mkfs/rootdir.c b/mkfs/rootdir.c
index 47837ab0..20918191 100644
--- a/mkfs/rootdir.c
+++ b/mkfs/rootdir.c
@@ -20,6 +20,10 @@
 #include <sys/stat.h>
 #include <sys/xattr.h>
 #include <sys/ioctl.h>
+#include <sys/statfs.h>
+#include <linux/fiemap.h>
+#include <linux/fs.h>
+#include <linux/magic.h>
 #include <dirent.h>
 #include <unistd.h>
 #include <fcntl.h>
@@ -165,6 +169,7 @@ static bool g_do_reflink;
 static int g_get_csums_supported = -1; /* -1 = unknown, 0 = no, 1 = yes */
 static dev_t g_last_csums_dev;
 static bool g_last_csums_dev_ok;
+static bool g_keep_compressed;
 
 static inline struct inode_entry *rootdir_path_last(struct rootdir_path *path)
 {
@@ -495,7 +500,7 @@ static int insert_reserved_file_extent(struct btrfs_trans_handle *trans,
 
 	ret = btrfs_inc_extent_ref(trans, disk_bytenr, disk_num_bytes,
 				   0, root->root_key.objectid, ino,
-				   file_pos);
+				   file_pos - btrfs_stack_file_extent_offset(stack_fi));
 	if (ret)
 		goto fail;
 	ret = 0;
@@ -831,6 +836,44 @@ static s32 read_from_source(const struct btrfs_fs_info *fs_info, const char *pat
 	return length;
 }
 
+/*
+ * Write @len bytes of compressed data from @buf to a new data extent and
+ * insert it at @file_pos, using the other file extent fields from @fi.
+ * @buf must have room for padding @len up to the sector size.
+ */
+static int insert_compressed_extent(struct btrfs_trans_handle *trans,
+				    struct btrfs_root *root,
+				    struct btrfs_inode_item *btrfs_inode,
+				    u64 objectid, u64 file_pos, char *buf,
+				    u32 len, struct btrfs_file_extent_item *fi)
+{
+	struct btrfs_fs_info *fs_info = root->fs_info;
+	const u32 blocksize = fs_info->sectorsize;
+	const u32 to_write = round_up(len, blocksize);
+	struct btrfs_key key;
+	int ret;
+
+	memset(buf + len, 0, to_write - len);
+	ret = btrfs_reserve_extent(trans, root, to_write, 0, 0, (u64)-1, &key, 1);
+	if (ret < 0)
+		return ret;
+	ret = write_data_to_disk(fs_info, buf, key.objectid, to_write);
+	if (ret < 0)
+		return ret;
+	for (unsigned int i = 0; i < to_write / blocksize; i++) {
+		ret = btrfs_csum_file_block(trans, key.objectid + (i * blocksize),
+				BTRFS_EXTENT_CSUM_OBJECTID, fs_info->csum_type,
+				buf + (i * blocksize));
+		if (ret)
+			return ret;
+	}
+	btrfs_set_stack_file_extent_type(fi, BTRFS_FILE_EXTENT_REG);
+	btrfs_set_stack_file_extent_disk_bytenr(fi, key.objectid);
+	btrfs_set_stack_file_extent_disk_num_bytes(fi, to_write);
+	return insert_reserved_file_extent(trans, root, objectid, btrfs_inode,
+					   file_pos, fi);
+}
+
 /*
  * Return >0 for the number of bytes read from @source and submitted as
  * compressed write.
@@ -846,13 +889,11 @@ static int try_compressed_write(struct btrfs_trans_handle *trans,
 {
 	struct btrfs_fs_info *fs_info = root->fs_info;
 	struct btrfs_file_extent_item stack_fi = { 0 };
-	struct btrfs_key key;
 	const u32 blocksize = fs_info->sectorsize;
 	const bool first_sector = !(btrfs_stack_inode_flags(btrfs_inode) &
 				    BTRFS_INODE_COMPRESS);
 	u64 inode_flags = btrfs_stack_inode_flags(btrfs_inode);
 	u64 sb_flags = btrfs_super_incompat_flags(fs_info->super_copy);
-	u32 to_write;
 	ssize_t comp_ret;
 	int ret;
 
@@ -893,40 +934,106 @@ static int try_compressed_write(struct btrfs_trans_handle *trans,
 	if (comp_ret < 0)
 		return comp_ret;
 
-	to_write = round_up(comp_ret, blocksize);
-	memset(source->comp_buf + comp_ret, 0, to_write - comp_ret);
 	inode_flags |= BTRFS_INODE_COMPRESS;
 	btrfs_set_stack_inode_flags(btrfs_inode, inode_flags);
 	btrfs_set_super_incompat_flags(fs_info->super_copy, sb_flags);
 
-	ret = btrfs_reserve_extent(trans, root, to_write, 0, 0, (u64)-1, &key, 1);
-	if (ret < 0)
-		return ret;
-	ret = write_data_to_disk(fs_info, source->comp_buf, key.objectid, to_write);
-	if (ret < 0)
-		return ret;
-	for (unsigned int i = 0; i < to_write / blocksize; i++) {
-		ret = btrfs_csum_file_block(trans, key.objectid + (i * blocksize),
-				BTRFS_EXTENT_CSUM_OBJECTID,
-				root->fs_info->csum_type,
-				source->comp_buf + (i * blocksize));
-		if (ret)
-			return ret;
-	}
-	btrfs_set_stack_file_extent_type(&stack_fi, BTRFS_FILE_EXTENT_REG);
-	btrfs_set_stack_file_extent_disk_bytenr(&stack_fi, key.objectid);
-	btrfs_set_stack_file_extent_disk_num_bytes(&stack_fi, to_write);
 	btrfs_set_stack_file_extent_num_bytes(&stack_fi, round_up(length, blocksize));
 	btrfs_set_stack_file_extent_ram_bytes(&stack_fi, round_up(length, blocksize));
 	btrfs_set_stack_file_extent_compression(&stack_fi, g_compression);
-
-	ret = insert_reserved_file_extent(trans, root, objectid, btrfs_inode,
-					  filepos, &stack_fi);
+	ret = insert_compressed_extent(trans, root, btrfs_inode, objectid, filepos,
+				       source->comp_buf, comp_ret, &stack_fi);
 	if (ret < 0)
 		return ret;
 	return length;
 }
 
+/*
+ * Copy the compressed extent at @file_pos of a btrfs source as is, using
+ * BTRFS_IOC_ENCODED_READ.  Return the number of file bytes it covers, 0 if
+ * the range up to @next must be copied the normal way, or <0 on error.
+ * @next is cut at the end of an uncompressed source extent, so that a
+ * following compressed extent is not copied decompressed.
+ */
+static int try_encoded_copy(struct btrfs_trans_handle *trans,
+			    struct btrfs_root *root,
+			    struct btrfs_inode_item *btrfs_inode,
+			    u64 objectid,
+			    const struct source_descriptor *source,
+			    u64 file_pos, off_t *next)
+{
+	struct btrfs_fs_info *fs_info = root->fs_info;
+	const u32 blocksize = fs_info->sectorsize;
+	u64 sb_flags = btrfs_super_incompat_flags(fs_info->super_copy);
+	struct {
+		struct fiemap fm;
+		struct fiemap_extent fe;
+	} map = { .fm = { .fm_start = file_pos, .fm_length = 1,
+			  .fm_flags = FIEMAP_FLAG_SYNC, .fm_extent_count = 1 } };
+	struct iovec iov = { source->buf, BTRFS_MAX_COMPRESSED };
+	struct btrfs_ioctl_encoded_io_args args = {
+		.iov = &iov, .iovcnt = 1, .offset = file_pos };
+	struct btrfs_file_extent_item fi = { 0 };
+	struct statfs stfs;
+	ssize_t len;
+	u8 type;
+	int ret;
+
+	if (ioctl(source->fd, FS_IOC_FIEMAP, &map) < 0)
+		return 0;
+	if (!(map.fe.fe_flags & FIEMAP_EXTENT_ENCODED)) {
+		u64 end = round_down(map.fe.fe_logical + map.fe.fe_length,
+				     blocksize);
+
+		if (end > file_pos && end < *next)
+			*next = end;
+		return 0;
+	}
+	if (fstatfs(source->fd, &stfs) < 0 || stfs.f_type != BTRFS_SUPER_MAGIC)
+		return 0;
+
+	len = ioctl(source->fd, BTRFS_IOC_ENCODED_READ, &args);
+	if (len < 0) {
+		ret = -errno;
+		error("cannot read compressed extent of %s: %m%s", source->path_name,
+		      ret == -EPERM ? " (CAP_SYS_ADMIN is required)" : "");
+		return ret;
+	}
+
+	switch (args.compression) {
+	case BTRFS_ENCODED_IO_COMPRESSION_ZLIB:
+		type = BTRFS_COMPRESS_ZLIB;
+		break;
+	case BTRFS_ENCODED_IO_COMPRESSION_ZSTD:
+		type = BTRFS_COMPRESS_ZSTD;
+		sb_flags |= BTRFS_FEATURE_INCOMPAT_COMPRESS_ZSTD;
+		break;
+	case BTRFS_ENCODED_IO_COMPRESSION_LZO_4K ... BTRFS_ENCODED_IO_COMPRESSION_LZO_64K:
+		/* The LZO format depends on the sector size. */
+		if (SZ_4K << (args.compression - BTRFS_ENCODED_IO_COMPRESSION_LZO_4K) !=
+		    blocksize)
+			return 0;
+		type = BTRFS_COMPRESS_LZO;
+		sb_flags |= BTRFS_FEATURE_INCOMPAT_COMPRESS_LZO;
+		break;
+	default:
+		return 0;
+	}
+	/* Our sector size may be larger than the source one. */
+	if (!IS_ALIGNED(args.unencoded_offset | args.unencoded_len, blocksize) ||
+	    (!IS_ALIGNED(args.len, blocksize) && file_pos + args.len < source->size))
+		return 0;
+
+	btrfs_set_super_incompat_flags(fs_info->super_copy, sb_flags);
+	btrfs_set_stack_file_extent_offset(&fi, args.unencoded_offset);
+	btrfs_set_stack_file_extent_num_bytes(&fi, round_up(args.len, blocksize));
+	btrfs_set_stack_file_extent_ram_bytes(&fi, args.unencoded_len);
+	btrfs_set_stack_file_extent_compression(&fi, type);
+	ret = insert_compressed_extent(trans, root, btrfs_inode, objectid,
+				       file_pos, source->buf, len, &fi);
+	return ret < 0 ? ret : args.len;
+}
+
 static int add_file_item_extent(struct btrfs_trans_handle *trans,
 				struct btrfs_root *root,
 				struct btrfs_inode_item *btrfs_inode,
@@ -988,6 +1095,13 @@ static int add_file_item_extent(struct btrfs_trans_handle *trans,
 	if (next == (off_t)-1 || !IS_ALIGNED(next, sectorsize) || next > source->size)
 		next = source->size;
 
+	if (g_keep_compressed && datasum) {
+		ret = try_encoded_copy(trans, root, btrfs_inode, objectid,
+				       source, file_pos, &next);
+		if (ret)
+			return ret;
+	}
+
 	if (do_comp && next - file_pos > sectorsize) {
 		ret = try_compressed_write(trans, root, btrfs_inode, objectid,
 					   source, file_pos, next - file_pos);
@@ -2159,7 +2273,8 @@ int btrfs_mkfs_fill_dir(struct btrfs_trans_handle *trans, const char *source_dir
 			struct btrfs_root *root, struct list_head *subvols,
 			struct list_head *inode_flags_list,
 			enum btrfs_compression_type compression,
-			unsigned int compression_level, bool do_reflink)
+			unsigned int compression_level, bool do_reflink,
+			bool keep_compressed)
 {
 	int ret;
 	struct stat root_st;
@@ -2208,6 +2323,7 @@ int btrfs_mkfs_fill_dir(struct btrfs_trans_handle *trans, const char *source_dir
 	g_compression = compression;
 	g_compression_level = compression_level;
 	g_do_reflink = do_reflink;
+	g_keep_compressed = keep_compressed;
 	INIT_LIST_HEAD(&current_path.inode_list);
 
 	/*
diff --git a/mkfs/rootdir.h b/mkfs/rootdir.h
index 00c6c41f..9a21bd48 100644
--- a/mkfs/rootdir.h
+++ b/mkfs/rootdir.h
@@ -69,7 +69,8 @@ int btrfs_mkfs_fill_dir(struct btrfs_trans_handle *trans, const char *source_dir
 			struct btrfs_root *root, struct list_head *subvols,
 			struct list_head *inode_flags_list,
 			enum btrfs_compression_type compression,
-			unsigned int compression_level, bool do_reflink);
+			unsigned int compression_level, bool do_reflink,
+			bool keep_compressed);
 u64 btrfs_mkfs_size_dir(const char *dir_name, u32 sectorsize, u64 min_dev_size,
 			u64 meta_profile, u64 data_profile);
 int btrfs_mkfs_shrink_fs(struct btrfs_fs_info *fs_info, u64 *new_size_ret,

---
base-commit: 6555b613c0daa20a860acfb7c9d65a935b05504c
change-id: 20261221-mkfs-keep-compressed-d37533479be8

Best regards,
-- 
Mark Korenberg <socketpair@gmail.com>

