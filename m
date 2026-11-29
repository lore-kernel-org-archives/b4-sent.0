From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 29 Nov 2026 17:58:41 +0000
Subject: [PATCH 6.1.y 2/3] zram: return errors from read_from_bdev_sync
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-zram-sync-61c-v1-2-01e080d45ad1@certik.com>
References: <20261129-zram-sync-61c-v1-0-01e080d45ad1@certik.com>
In-Reply-To: <20261129-zram-sync-61c-v1-0-01e080d45ad1@certik.com>
To: stable@vger.kernel.org
Cc: hch@lst.de, akpm@linux-foundation.org, senozhatsky@chromium.org, 
 minchan@kernel.org, ngupta@vflare.org, linux-block@vger.kernel.org, 
 axboe@kernel.dk, shenxiaogll@gmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795975119; l=2487;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=I9O8mTAYm6OK1eo/G77oVPmrMhIuN9xVIxYXLcZp60s=;
 b=+WOtTGoA69ckB1wPvdI0mNgTnd7BJLCN7ke7gO/KCaAPjeHXshj35AT6fWSYWIoVpSgwHS4x2
 Zk9+UBpEv52CthTOcJ5DAprc0vOKxdgMj+RJTSSJVJy8cZ2XWEadyDw
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Christoph Hellwig <hch@lst.de>

commit 1e9460d132cc728941621f0f7a7b03a7d1c469af upstream.

Propagate read errors to the caller instead of dropping them on the floor,
and stop returning the somewhat dangerous 1 on success from
read_from_bdev*.

Link: https://lkml.kernel.org/r/20230411171459.567614-18-hch@lst.de
Signed-off-by: Christoph Hellwig <hch@lst.de>
Reviewed-by: Sergey Senozhatsky <senozhatsky@chromium.org>
Acked-by: Minchan Kim <minchan@kernel.org>
Cc: Jens Axboe <axboe@kernel.dk>
Signed-off-by: Andrew Morton <akpm@linux-foundation.org>
[ adapted to 6.1.y: preserve errors in int-valued async helper ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
In 6.1 read_from_bdev() returns read_from_bdev_async()'s value
directly, so the 1 to 0 change sits in read_from_bdev_async() instead.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 drivers/block/zram/zram_drv.c | 10 ++++------
 1 file changed, 4 insertions(+), 6 deletions(-)

diff --git a/drivers/block/zram/zram_drv.c b/drivers/block/zram/zram_drv.c
index ab9d1626d660..0a7d83f2e7cb 100644
--- a/drivers/block/zram/zram_drv.c
+++ b/drivers/block/zram/zram_drv.c
@@ -605,9 +605,6 @@ static void zram_page_end_io(struct bio *bio)
 	bio_put(bio);
 }
 
-/*
- * Returns 1 if the submission is successful.
- */
 static int read_from_bdev_async(struct zram *zram, struct bio_vec *bvec,
 			unsigned long entry, struct bio *parent)
 {
@@ -630,7 +627,7 @@ static int read_from_bdev_async(struct zram *zram, struct bio_vec *bvec,
 		bio_chain(bio, parent);
 
 	submit_bio(bio);
-	return 1;
+	return 0;
 }
 
 #define PAGE_WB_SIG "page_index="
@@ -819,6 +816,7 @@ struct zram_work {
 	struct zram *zram;
 	unsigned long entry;
 	struct page *page;
+	int error;
 };
 
 #if PAGE_SIZE != 4096
@@ -831,7 +829,7 @@ static void zram_sync_read(struct work_struct *work)
 	bio_init(&bio, zw->zram->bdev, &bv, 1, REQ_OP_READ);
 	bio.bi_iter.bi_sector = zw->entry * (PAGE_SIZE >> 9);
 	__bio_add_page(&bio, zw->page, PAGE_SIZE, 0);
-	submit_bio_wait(&bio);
+	zw->error = submit_bio_wait(&bio);
 }
 
 /*
@@ -853,7 +851,7 @@ static int read_from_bdev_sync(struct zram *zram, struct page *page,
 	flush_work(&work.work);
 	destroy_work_on_stack(&work.work);
 
-	return 1;
+	return work.error;
 }
 #else
 static int read_from_bdev_sync(struct zram *zram, struct page *page,

-- 
2.43.0

