From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 13:59:19 +0100
Subject: [PATCH v7 02/14] ntfs: allocate and write a compression block run
 by run
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v7-2-f530d07951cd@proton.me>
References: <20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v7-0-f530d07951cd@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>, 
 Baolin Liu <liubaolin@kylinos.cn>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=8791;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=uMlym+Jz2fafeOdnguz+ANi/7U0WxTghKmQpdxvoBVM=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytErUNnntvGCxLVbz82r12qi27ddwa2VWpXW8sN5s+W
 Fk5dbF6RykLgxgXg6yYIkvH/xshPiHfPi2L0+qDmcPKBDKEgYtTACaypoeR4ZBg2e+tP5Z9WREl
 ePTky9IAW9NpEy/4tetPmntgpcz8D1aMDGc2HdnnO2XmgU0f72ZLtMsJmV2aaPlrc/C2E7ukZsx
 7ws0IAA==
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_write_cb() allocates the clusters for a compression block with
a contiguous request and then writes the whole block in one bio starting
at the first allocated cluster. A contiguous request returns a single
run, but that run can be shorter than requested: ntfs_cluster_alloc()
stops at the first cluster in use. On a volume whose free space is split
into holes smaller than the block, the bio runs past the allocated
clusters and overwrites whatever follows them, including data of other
files, directory index blocks and MFT records. Only the short run
is mapped into the file, so reading the block back fails too.

With 512-byte clusters a compression block needs up to 16 clusters,
so writing a few hundred kilobytes to a compressed file on such a volume
is enough to corrupt other files. ntfsck then reports corrupted index
blocks, and other compressed files fail to read with -EIO in ntfs-3g and
-EOVERFLOW in this driver.

Keep asking for the rest of the clusters until the block is covered, and
write the block run by run, each part to the clusters that were
allocated for it. A single non-contiguous request is not an option:
on a fragmented volume ntfs_cluster_alloc() takes only one run from each
bitmap page per pass and fails with -ENOSPC long before the free space
runs out. Each run gets its own bio. Each bio is submitted before
the next one is allocated, as block/bio.c requires of callers that need
several bios from the same pool, and a single wait covers all of them,
so the runs are written together and not one after another.

The data is filled in through a vmap() of the pages in the bios, so flush
that mapping first, for machines whose caches need it.

Reproduced in QEMU on a 32 MiB volume with 512-byte clusters whose free
space consists of 2-cluster holes: writing 256 KiB of text to an empty
file marked compressed changed the contents of other files
on the volume.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
Reviewed-by: Baolin Liu <liubaolin@kylinos.cn>
Tested-by: Baolin Liu <liubaolin@kylinos.cn>
---
 fs/ntfs/compress.c | 163 +++++++++++++++++++++++++++++++++++++++++++----------
 1 file changed, 134 insertions(+), 29 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 0decbf93517..f5317fbc51c 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -17,6 +17,7 @@
 
 #include <linux/fs.h>
 #include <linux/blkdev.h>
+#include <linux/completion.h>
 #include <linux/vmalloc.h>
 #include <linux/slab.h>
 
@@ -1339,6 +1340,133 @@ static void ntfs_copy_cb(struct page **pages, int pages_per_cb,
 	}
 }
 
+/*
+ * ntfs_cb_cluster_alloc - allocate the clusters for a compression block
+ * @vol:	ntfs volume
+ * @vcn:	first vcn of the compression block
+ * @count:	number of clusters needed
+ *
+ * A contiguous request returns a single run, which can be shorter than asked
+ * for when the free space is fragmented.  Ask again for the rest until @count
+ * clusters are allocated, and return them as one runlist.
+ */
+static struct runlist_element *ntfs_cb_cluster_alloc(struct ntfs_volume *vol,
+						     s64 vcn, s64 count)
+{
+	struct runlist_element *rlc, *rl;
+	s64 got = 0;
+	int n = 0;
+
+	rlc = kvzalloc_objs(*rlc, count + 1, GFP_NOFS);
+	if (!rlc)
+		return ERR_PTR(-ENOMEM);
+
+	/*
+	 * Compressed data is written right away and never reserved delayed
+	 * allocation: the clusters reserved for other files are not free.
+	 */
+	while (got < count) {
+		rl = ntfs_cluster_alloc(vol, vcn + got, count - got, -1,
+					DATA_ZONE, false, true, false);
+		if (IS_ERR(rl)) {
+			if (n && ntfs_cluster_free_from_rl(vol, rlc))
+				ntfs_error(vol->sb, "Failed to free hot clusters.");
+			kvfree(rlc);
+			return rl;
+		}
+		if (n && rlc[n - 1].lcn + rlc[n - 1].length == rl->lcn) {
+			rlc[n - 1].length += rl->length;
+		} else {
+			rlc[n].vcn = vcn + got;
+			rlc[n].lcn = rl->lcn;
+			rlc[n].length = rl->length;
+			n++;
+		}
+		got += rl->length;
+		kvfree(rl);
+		rlc[n].vcn = vcn + got;
+		rlc[n].lcn = LCN_RL_NOT_MAPPED;
+		rlc[n].length = 0;
+	}
+	return rlc;
+}
+
+/* The bios of one compression block, see ntfs_cb_write_runs(). */
+struct ntfs_cb_io {
+	atomic_t pending;
+	blk_status_t status;
+	struct completion done;
+};
+
+static void ntfs_cb_end_io(struct bio *bio)
+{
+	struct ntfs_cb_io *io = bio->bi_private;
+
+	if (bio->bi_status)
+		WRITE_ONCE(io->status, bio->bi_status);
+	bio_put(bio);
+	if (atomic_dec_and_test(&io->pending))
+		complete(&io->done);
+}
+
+/*
+ * Write @size bytes from @pages to the clusters of @rl, one bio per run, and
+ * wait for all of them.  Each bio is submitted before the next one is
+ * allocated: holding one back while waiting for another from the same pool
+ * can deadlock when memory is low.
+ */
+static int ntfs_cb_write_runs(struct ntfs_volume *vol, struct page **pages,
+			      const struct runlist_element *rl, u32 size)
+{
+	struct ntfs_cb_io io = { .pending = ATOMIC_INIT(1) };
+	struct blk_plug plug;
+	u32 done = 0;
+	int err = 0;
+
+	init_completion(&io.done);
+	blk_start_plug(&plug);
+	for (; rl->length && done < size; rl++) {
+		u32 run_size = min_t(s64, size - done,
+				     ntfs_cluster_to_bytes(vol, rl->length));
+		s64 pos = ntfs_cluster_to_bytes(vol, rl->lcn);
+		struct bio *bio;
+
+		bio = bio_alloc(vol->sb->s_bdev,
+				DIV_ROUND_UP(offset_in_page(done) + run_size,
+					     PAGE_SIZE),
+				REQ_OP_WRITE | REQ_SYNC, GFP_NOIO);
+		bio->bi_iter.bi_sector = ntfs_bytes_to_bio_sector(pos);
+		bio->bi_private = &io;
+		bio->bi_end_io = ntfs_cb_end_io;
+
+		while (run_size) {
+			unsigned int off = offset_in_page(done);
+			unsigned int len = min_t(u32, run_size, PAGE_SIZE - off);
+
+			if (bio_add_page(bio, pages[done >> PAGE_SHIFT], len,
+					 off) != len) {
+				err = -EIO;
+				break;
+			}
+			done += len;
+			run_size -= len;
+		}
+		if (err) {
+			bio_put(bio);
+			break;
+		}
+		atomic_inc(&io.pending);
+		submit_bio(bio);
+	}
+	blk_finish_plug(&plug);
+
+	if (!atomic_dec_and_test(&io.pending))
+		wait_for_completion_io(&io.done);
+	if (!err && done != size)
+		err = -EIO;
+	return err ? err : blk_status_to_errno(io.status);
+}
+
 static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 		int pages_per_cb, unsigned int page_offset,
 		struct compress_context *ctx, struct ntfs_compress_workspace *ws)
@@ -1346,7 +1474,7 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	struct ntfs_volume *vol = ni->vol;
 	char *outbuf = ws->outbuf, *pbuf;
 	u32 compsz, p, insz = ni->itype.compressed.block_size;
-	s32 rounded, bio_size;
+	u32 rounded, bio_size;
 	int sz;
 	unsigned int bsz;
 	bool fail = false, allzeroes;
@@ -1356,12 +1484,10 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	static char twozeroes[] = {0x02, 0xb0, 0x00, 0x00, 0x00};
 	/* more compressed zeroes, to be followed by some count */
 	static char morezeroes[] = {0x03, 0xb0, 0x02, 0x00};
-	s64 bio_lcn, bio_pos;
 	struct runlist_element *rlc, *rl;
-	int i, err;
+	int err;
 	u32 cb_clusters = ni->itype.compressed.block_clusters;
 	size_t new_rl_count;
-	struct bio *bio = NULL;
 	loff_t cb_pos, new_length;
 	s64 new_vcn;
 
@@ -1431,36 +1557,15 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 
 	new_length = ntfs_bytes_to_cluster(vol, round_up(bio_size, vol->cluster_size));
 
-	/*
-	 * Compressed data is written right away and never reserved delayed
-	 * allocation: the clusters reserved for other files are not free.
-	 */
-	rlc = ntfs_cluster_alloc(vol, new_vcn, new_length, -1, DATA_ZONE,
-			false, true, false);
+	rlc = ntfs_cb_cluster_alloc(vol, new_vcn, new_length);
 	if (IS_ERR(rlc)) {
 		err = PTR_ERR(rlc);
 		goto out;
 	}
 
-	bio_lcn = rlc->lcn;
-	bio_pos = ntfs_cluster_to_bytes(vol, bio_lcn);
-	bio = bio_alloc(vol->sb->s_bdev, DIV_ROUND_UP(bio_size, PAGE_SIZE),
-			REQ_OP_WRITE, GFP_NOIO);
-	bio->bi_iter.bi_sector = ntfs_bytes_to_bio_sector(bio_pos);
-
-	for (i = 0; bio_size; i++) {
-		unsigned int len = min_t(unsigned int, bio_size, PAGE_SIZE);
-
-		if (bio_add_page(bio, ws->pages[i], len, 0) != len) {
-			err = -EIO;
-			bio_put(bio);
-			goto free_rlc;
-		}
-		bio_size -= len;
-	}
-
-	err = submit_bio_wait(bio);
-	bio_put(bio);
+	/* The bios take the pages that outbuf maps. */
+	flush_kernel_vmap_range(outbuf, bio_size);
+	err = ntfs_cb_write_runs(vol, ws->pages, rlc, bio_size);
 	if (err)
 		goto free_rlc;
 

-- 
2.56.1

