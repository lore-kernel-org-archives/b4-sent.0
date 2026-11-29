From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 29 Nov 2026 17:58:42 +0000
Subject: [PATCH 6.1.y 3/3] zram: read slot block idx under slot lock
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-zram-sync-61c-v1-3-01e080d45ad1@certik.com>
References: <20261129-zram-sync-61c-v1-0-01e080d45ad1@certik.com>
In-Reply-To: <20261129-zram-sync-61c-v1-0-01e080d45ad1@certik.com>
To: stable@vger.kernel.org
Cc: hch@lst.de, akpm@linux-foundation.org, senozhatsky@chromium.org, 
 minchan@kernel.org, ngupta@vflare.org, linux-block@vger.kernel.org, 
 axboe@kernel.dk, shenxiaogll@gmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795975119; l=2214;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=veCPVIyCCnf7anpOjI8JrEHitxOFDDes5xMSLK3BmC0=;
 b=/5Afh61OdGbyHavCnT2hdFYEEsO++Vh7lSnBmb9hzzIBacqIgMXPBnKP28jSxafm3kNBiv9kP
 AccALG3NsaNClYG3G2e/LvegxFq/8mLfH+SUbRazqEQPiBH78XBc6tQ
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sergey Senozhatsky <senozhatsky@chromium.org>

commit 1b1a4e4d6797a57fefa40569fc920ce573bbf75b upstream.

Read slot's block id under slot-lock.  We release the slot-lock for bdev
read so, technically, slot still can get freed in the meantime, but at
least we will read bdev block (page) that holds previous know slot data,
not from slot->handle bdev block, which can be anything at that point.

Link: https://lkml.kernel.org/r/20251122074029.3948921-7-senozhatsky@chromium.org
Signed-off-by: Sergey Senozhatsky <senozhatsky@chromium.org>
Cc: Brian Geffon <bgeffon@google.com>
Cc: Minchan Kim <minchan@google.com>
Cc: Richard Chang <richardycc@google.com>
Cc: Yuwen Chen <ywen.chen@foxmail.com>
Signed-off-by: Andrew Morton <akpm@linux-foundation.org>
[ adapted to 6.1.y: snapshot zram_get_element() under the slot lock ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1 keeps the backing block index in the slot element, so this reads
zram_get_element() under the slot lock where upstream reads the handle.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 drivers/block/zram/zram_drv.c | 5 ++---
 1 file changed, 2 insertions(+), 3 deletions(-)

diff --git a/drivers/block/zram/zram_drv.c b/drivers/block/zram/zram_drv.c
index 0a7d83f2e7cb..8da719a562e0 100644
--- a/drivers/block/zram/zram_drv.c
+++ b/drivers/block/zram/zram_drv.c
@@ -1272,6 +1272,7 @@ static int __zram_bvec_read(struct zram *zram, struct page *page, u32 index,
 	zram_slot_lock(zram, index);
 	if (zram_test_flag(zram, index, ZRAM_WB)) {
 		struct bio_vec bvec;
+		unsigned long blk_idx = zram_get_element(zram, index);
 
 		zram_slot_unlock(zram, index);
 		/* A null bio means rw_page was used, we must fallback to bio */
@@ -1281,9 +1282,7 @@ static int __zram_bvec_read(struct zram *zram, struct page *page, u32 index,
 		bvec.bv_page = page;
 		bvec.bv_len = PAGE_SIZE;
 		bvec.bv_offset = 0;
-		return read_from_bdev(zram, &bvec,
-				zram_get_element(zram, index),
-				bio, partial_io);
+		return read_from_bdev(zram, &bvec, blk_idx, bio, partial_io);
 	}
 
 	handle = zram_get_handle(zram, index);

-- 
2.43.0

