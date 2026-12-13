From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 13 Dec 2026 17:47:38 +0000
Subject: [PATCH 6.18.y] block: unpin all pages of a bvec in
 bio_iov_iter_align_down()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-bvecpin-618-v1-1-a0a59e3054de@certik.com>
X-B4-Tracking: v=1; b=H4sIADnaHmsC/02NSw7CMAxEr1J5jQsOJYq4SsUiH0ODUFrFpQJVv
 TsJbFjO08ybFYRzZIFzs0LmJUocUwm0a8APNt0YYygZ1EFpUnREt7CfYkJNBrkL2tCp0yo4KIs
 p8zW+vrYedEumfcPlx+Xp7uznqqpNZ4XRZZv8UJFwCvM4PrDy/d8FbNsHCfLZEqMAAAA=
X-Change-ID: 20261213-bvecpin-618-e4d6815462db
To: stable@vger.kernel.org
Cc: tz2294@columbia.edu, axboe@kernel.dk, hare@kernel.org, 
 shinichiro.kawasaki@wdc.com, hch@lst.de, linux-block@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797184057; l=4466;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=mPXnHUwLye4V741B6/0dssSxj0CEgbXAMS8O8tMhOCM=;
 b=7xdonpAWJjPN4vpTiCAwef8aF+80ZcmTjjvNyTk/32JSaHKVZI/RA2Of67LnDGgULtlBVt4V9
 Tt6fkZk/O5LBFefOY0qzvO+n+BlrOkKp50s0RqB8Qdyru0Z2vk5pOO1
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Tal Zussman <tz2294@columbia.edu>

commit b91a661514f3a3ce5add42fc1f2eb17b61eacaca upstream.

bio_iov_iter_align_down() drops trailing bvecs with unpin_user_page(),
but a bvec built by iov_iter_extract_bvecs() can span several pages of
one folio, each with its own pin. All but the first pin leak.

The partially trimmed bvec has the same problem. Shrinking bv_len does
not release the pins for the pages cut off by the trim, and
__bio_release_pages() only unpins the pages bv_len still covers at
completion.

Both issues occur only with a logical block size above PAGE_SIZE and a
large folio backing the user buffer. On a device with a 64K logical
block size, an O_DIRECT pwritev() from a hugetlb mapping that ends 16K
past a block boundary leaks one huge page per call, whether the
remainder is its own bvec or the tail of a larger one.

Unpin all pages of a dropped bvec with bvec_unpin(), and unpin the
pages trimmed off the last bvec as well. Move bvec_unpin() up and split
its page count into a helper so both sites share it.

Fixes: 20a0e6276edb ("block: align the bio after building it")
Assisted-by: Claude:claude-fable-5
Reviewed-by: Hannes Reinecke <hare@kernel.org>
Tested-by: Shin'ichiro Kawasaki <shinichiro.kawasaki@wdc.com>
Reviewed-by: Christoph Hellwig <hch@lst.de>
Signed-off-by: Tal Zussman <tz2294@columbia.edu>
Link: https://patch.msgid.link/20261009-blkdev-fixes-v6-8-307939c387df@columbia.edu
Signed-off-by: Jens Axboe <axboe@kernel.dk>
[ adapted to 6.18.y: use range unpin for bvecs spanning several folios ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.18.y has no bvec_unpin() and its bio_add_folio() can merge
contiguous pages from different folios into one bvec, so the helper
unpins by page range with unpin_user_page_range_dirty_lock() instead
of unpin_user_folio() on the first folio. Page arithmetic replaces
nth_page(), which this branch lacks. The fix is already in 7.3.y as
2bfdba4243ac.

Tested on v6.18.67: allmodconfig W=1 builds of block/bio.o, base vs
patched, no new warnings. Under QEMU/KVM with a virtio-blk disk
reporting 64K logical sectors, O_DIRECT write/read round trips at
64K, 256K and 1M pass on both kernels with balanced GUP pin counters,
and the gup_test PIN_BASIC_TEST and PIN_FAST_BENCHMARK cases pass.
The hugetlb tail-trim leak itself was not reproduced.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 block/bio.c | 29 ++++++++++++++++++++++++++++-
 1 file changed, 28 insertions(+), 1 deletion(-)

diff --git a/block/bio.c b/block/bio.c
index 63994b8cd8e1f..e3e3ac04877be 100644
--- a/block/bio.c
+++ b/block/bio.c
@@ -1284,6 +1284,20 @@ static int __bio_iov_iter_get_pages(struct bio *bio, struct iov_iter *iter)
 	return ret;
 }
 
+static unsigned int bvec_nr_pages(const struct bio_vec *bv)
+{
+	return ((u64)bv->bv_offset + bv->bv_len - 1) / PAGE_SIZE -
+		bv->bv_offset / PAGE_SIZE + 1;
+}
+
+static void bvec_unpin(const struct bio_vec *bv, unsigned int first,
+		       unsigned int nr_pages)
+{
+	struct page *page = bv->bv_page + bv->bv_offset / PAGE_SIZE + first;
+
+	unpin_user_page_range_dirty_lock(page, nr_pages, false);
+}
+
 /*
  * Aligns the bio size to the len_align_mask, releasing excessive bio vecs that
  * __bio_iov_iter_get_pages may have inserted, and reverts the trimmed length
@@ -1303,11 +1317,24 @@ static int bio_iov_iter_align_down(struct bio *bio, struct iov_iter *iter,
 		struct bio_vec *bv = &bio->bi_io_vec[bio->bi_vcnt - 1];
 
 		if (nbytes < bv->bv_len) {
+			unsigned int npages, kept_pages;
+
+			/*
+			 * __bio_release_pages() only unpins the pages still covered by
+			 * the trimmed bv_len. Count the pages spanned before and after
+			 * the trim and unpin the difference.
+			 */
+			npages = bvec_nr_pages(bv);
 			bv->bv_len -= nbytes;
+			kept_pages = bvec_nr_pages(bv);
+			npages -= kept_pages;
+			if (npages && bio_flagged(bio, BIO_PAGE_PINNED))
+				bvec_unpin(bv, kept_pages, npages);
 			break;
 		}
 
-		bio_release_page(bio, bv->bv_page);
+		if (bio_flagged(bio, BIO_PAGE_PINNED))
+			bvec_unpin(bv, 0, bvec_nr_pages(bv));
 		bio->bi_vcnt--;
 		nbytes -= bv->bv_len;
 	} while (nbytes);

---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261213-bvecpin-618-e4d6815462db

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

