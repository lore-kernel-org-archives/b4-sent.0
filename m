From: Artur Serhieiev <as211303@gmail.com>
Date: Sat, 02 Jan 2027 15:27:01 +0000
Subject: [PATCH 7.4.y 03/10] iomap: export
 iomap_bio_read_folio_range_sync()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-exfat-data-loss-7-4-y-v1-3-baf50db3c0d7@gmail.com>
References: <20270102-exfat-data-loss-7-4-y-v1-0-baf50db3c0d7@gmail.com>
In-Reply-To: <20270102-exfat-data-loss-7-4-y-v1-0-baf50db3c0d7@gmail.com>
To: stable@vger.kernel.org, Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Sasha Levin <sashal@kernel.org>, Namjae Jeon <linkinjeon@kernel.org>
Cc: Chi Zhiling <chizhiling@kylinos.cn>, 
 Youling Tang <tangyouling@kylinos.cn>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Christian Brauner <brauner@kernel.org>, 
 "Darrick J. Wong" <djwong@kernel.org>, exfat@lists.linux.dev, 
 linux-fsdevel@vger.kernel.org, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Christoph Hellwig <hch@lst.de>, 
 Artur Serhieiev <as211303@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798903838; l=3226;
 i=as211303@gmail.com; s=20261221; h=from:subject:message-id;
 bh=DbGhibUyHfrp+XRGzfy4YosbnX0RfX24zdk2vNP/9Yk=;
 b=hBGl6PGDgKR8yg+Exa6TwGEJIgK0TP7w7YFKxZASTtZf75xMXTkDc+grKCan6yLXTOgh9BPwc
 WdfL8AmwY4KBw3VuqpItt2HYdfqPn7xpe6GtSNxeOkBh91YLEz7b3ID
X-Developer-Key: i=as211303@gmail.com; a=ed25519;
 pk=oseO+TYUSXnekPutnatxoBBHJQJtL3v6MiPDrEoNTVc=
X-Endpoint-Received: by B4 Relay for as211303@gmail.com/20261221 with auth_id=1955
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Chi Zhiling <chizhiling@kylinos.cn>

commit f9966914f69aa7ac14dd953a71b2b58ebc3b34f3 upstream.

Filesystems that provide a buffered write ->read_folio_range handler
need to perform the same synchronous bio read as the default handler.
Move the declaration of iomap_bio_read_folio_range_sync() from the
internal header to <linux/iomap.h>, together with the !CONFIG_BLOCK
fallback, and export it so that modular filesystems can call it.

exfat will call it from its own ->read_folio_range handler to zero
the stale bytes between valid_size and the end of the block under
the folio lock during buffered writes.

Reviewed-by: Christoph Hellwig <hch@lst.de>
Signed-off-by: Chi Zhiling <chizhiling@kylinos.cn>
Signed-off-by: Namjae Jeon <linkinjeon@kernel.org>
Link: https://patch.msgid.link/20261116085752.3908082-2-chizhiling@163.com
Reviewed-by: Namjae Jeon <linkinjeon@kernel.org>
Signed-off-by: Christian Brauner (Amutable) <brauner@kernel.org>
Signed-off-by: Artur Serhieiev <as211303@gmail.com>
---
 fs/iomap/bio.c        |  1 +
 fs/iomap/internal.h   | 12 ------------
 include/linux/iomap.h |  9 +++++++++
 3 files changed, 10 insertions(+), 12 deletions(-)

diff --git a/fs/iomap/bio.c b/fs/iomap/bio.c
index 256564ebe..659697406 100644
--- a/fs/iomap/bio.c
+++ b/fs/iomap/bio.c
@@ -147,3 +147,4 @@ int iomap_bio_read_folio_range_sync(const struct iomap_iter *iter,
 	bio_uninit(&bio);
 	return error;
 }
+EXPORT_SYMBOL_GPL(iomap_bio_read_folio_range_sync);
diff --git a/fs/iomap/internal.h b/fs/iomap/internal.h
index e69b3ac02..4c9a720e8 100644
--- a/fs/iomap/internal.h
+++ b/fs/iomap/internal.h
@@ -29,16 +29,4 @@ static inline bool iomap_bio_has_room(const struct iomap *iomap,
 u32 iomap_finish_ioend_buffered_read(struct iomap_ioend *ioend);
 u32 iomap_finish_ioend_direct(struct iomap_ioend *ioend);
 
-#ifdef CONFIG_BLOCK
-int iomap_bio_read_folio_range_sync(const struct iomap_iter *iter,
-		struct folio *folio, loff_t pos, size_t len);
-#else
-static inline int iomap_bio_read_folio_range_sync(const struct iomap_iter *iter,
-		struct folio *folio, loff_t pos, size_t len)
-{
-	WARN_ON_ONCE(1);
-	return -EIO;
-}
-#endif /* CONFIG_BLOCK */
-
 #endif /* _IOMAP_INTERNAL_H */
diff --git a/include/linux/iomap.h b/include/linux/iomap.h
index 78a1b7603..066128c88 100644
--- a/include/linux/iomap.h
+++ b/include/linux/iomap.h
@@ -802,6 +802,8 @@ extern struct bio_set iomap_ioend_bioset;
 #ifdef CONFIG_BLOCK
 int iomap_bio_read_folio_range(const struct iomap_iter *iter,
 		struct iomap_read_folio_ctx *ctx, size_t plen);
+int iomap_bio_read_folio_range_sync(const struct iomap_iter *iter,
+		struct folio *folio, loff_t pos, size_t len);
 void iomap_bio_submit_read_endio(const struct iomap_iter *iter,
 		struct iomap_read_folio_ctx *ctx, bio_end_io_t end_io);
 
@@ -828,6 +830,13 @@ static inline void iomap_bio_readahead(struct readahead_control *rac,
 
 	iomap_readahead(next, &ctx, NULL);
 }
+#else /* !CONFIG_BLOCK */
+static inline int iomap_bio_read_folio_range_sync(const struct iomap_iter *iter,
+		struct folio *folio, loff_t pos, size_t len)
+{
+	WARN_ON_ONCE(1);
+	return -EIO;
+}
 #endif /* CONFIG_BLOCK */
 
 #endif /* LINUX_IOMAP_H */

-- 
2.98.0

