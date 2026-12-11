From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Fri, 11 Dec 2026 23:31:19 +0100
Subject: [PATCH v3 1/6] ntfs: allocate and write a compression block run by
 run
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-ntfs-compress-fix-v3-1-bb0a356aa6e2@proton.me>
References: <20261211-b4-ntfs-compress-fix-v3-0-bb0a356aa6e2@proton.me>
In-Reply-To: <20261211-b4-ntfs-compress-fix-v3-0-bb0a356aa6e2@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=7033;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=1kH8CPdn18b1Qw1lBIwpfYRZuF9EoF2MYKw7leZueM4=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyZym1FJ9zY47W/SC3jOTmH93C+7HKLEyf5/zldiVpxS
 6svXr+go5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABMRPcjI8M8vR+APq6zm97rF
 kxsu7f+x/Izr2wXK5uEhv2zdRczeVzH8U+u7k8l85GDGGa+D3fELf+x3Zj6ptu9M+wvv/L1p6TO
 deAA=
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
runs out. Each run gets its own bio. The bios are chained and submitted
before a single wait, so the runs are written together and not one after
another.

Reproduced in QEMU on a 32 MiB volume with 512-byte clusters whose free
space consists of 2-cluster holes: writing 256 KiB of text to an empty
file marked compressed changed the contents of other files
on the volume.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/compress.c | 120 +++++++++++++++++++++++++++++++++++++++++++----------
 1 file changed, 99 insertions(+), 21 deletions(-)

diff --git a/fs/ntfs/compress.c b/fs/ntfs/compress.c
index 688d13239a8..657b0c600d1 100644
--- a/fs/ntfs/compress.c
+++ b/fs/ntfs/compress.c
@@ -1339,6 +1339,53 @@ static void ntfs_copy_cb(struct page **pages, int pages_per_cb,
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
+	while (got < count) {
+		rl = ntfs_cluster_alloc(vol, vcn + got, count - got, -1,
+					DATA_ZONE, false, true, true);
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
 static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 		int pages_per_cb, unsigned int page_offset,
 		struct compress_context *ctx, struct ntfs_compress_workspace *ws)
@@ -1346,7 +1393,7 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	struct ntfs_volume *vol = ni->vol;
 	char *outbuf = ws->outbuf, *pbuf;
 	u32 compsz, p, insz = ni->itype.compressed.block_size;
-	s32 rounded, bio_size;
+	u32 rounded, bio_size;
 	int sz;
 	unsigned int bsz;
 	bool fail = false, allzeroes;
@@ -1356,12 +1403,13 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 	static char twozeroes[] = {0x02, 0xb0, 0x00, 0x00, 0x00};
 	/* more compressed zeroes, to be followed by some count */
 	static char morezeroes[] = {0x03, 0xb0, 0x02, 0x00};
-	s64 bio_lcn, bio_pos;
+	s64 bio_pos;
 	struct runlist_element *rlc, *rl;
-	int i, err;
+	u32 done;
+	int err;
 	u32 cb_clusters = ni->itype.compressed.block_clusters;
 	size_t new_rl_count;
-	struct bio *bio = NULL;
+	struct bio *bio = NULL, *prev;
 	loff_t cb_pos, new_length;
 	s64 new_vcn;
 
@@ -1431,34 +1479,64 @@ static int ntfs_write_cb(struct ntfs_inode *ni, loff_t pos, struct page **pages,
 
 	new_length = ntfs_bytes_to_cluster(vol, round_up(bio_size, vol->cluster_size));
 
-	rlc = ntfs_cluster_alloc(vol, new_vcn, new_length, -1, DATA_ZONE,
-			false, true, true);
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
+	/*
+	 * One bio per run, chained so that the runs are written in parallel
+	 * and waited for once.
+	 */
+	done = 0;
+	err = 0;
+	prev = NULL;
+	for (rl = rlc; rl->length && done < bio_size; rl++) {
+		u32 run_size = min_t(s64, bio_size - done,
+				     ntfs_cluster_to_bytes(vol, rl->length));
+
+		bio_pos = ntfs_cluster_to_bytes(vol, rl->lcn);
+		bio = bio_alloc(vol->sb->s_bdev,
+				DIV_ROUND_UP(run_size, PAGE_SIZE) + 1,
+				REQ_OP_WRITE, GFP_NOIO);
+		bio->bi_iter.bi_sector = ntfs_bytes_to_bio_sector(bio_pos);
+
+		while (run_size) {
+			unsigned int off = offset_in_page(done);
+			unsigned int len = min_t(u32, run_size, PAGE_SIZE - off);
+
+			if (bio_add_page(bio, ws->pages[done >> PAGE_SHIFT],
+					 len, off) != len) {
+				err = -EIO;
+				break;
+			}
+			done += len;
+			run_size -= len;
+		}
+		if (err) {
 			bio_put(bio);
-			goto free_rlc;
+			break;
+		}
+		if (prev) {
+			bio_chain(prev, bio);
+			submit_bio(prev);
 		}
-		bio_size -= len;
+		prev = bio;
 	}
+	if (prev) {
+		int wait_err = submit_bio_wait(prev);
 
-	err = submit_bio_wait(bio);
-	bio_put(bio);
+		bio_put(prev);
+		if (!err)
+			err = wait_err;
+	}
 	if (err)
 		goto free_rlc;
+	if (done != bio_size) {
+		err = -EIO;
+		goto free_rlc;
+	}
 
 	/* Do not discard the old compression block until the new one is safe. */
 	err = ntfs_non_resident_attr_punch_hole(ni, new_vcn, cb_clusters);

-- 
2.56.1

