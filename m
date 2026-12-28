From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 28 Dec 2026 22:06:13 +0100
Subject: [PATCH v2] mm/readahead: inline the empty batch check in
 read_pages()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-perf-readahead-empty-batch-v2-1-4b5a499f3cf1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAETPMmsC/42OQQ6DIBBFr2JYd1rAqrGr3qNxATgKTVEDlNQY7
 16wF+hmkjf5ef9vxKMz6Mmt2IjDaLyZpwT8VBClxTQimD4x4ZTXjHMGC7oBHIpe6HQA7RJWkCI
 oDSVHSetKNqWiJAkWh4P5HPJH92P/lk9UIRtzQgqPIJ2YlM6vjJc4eLD26MkRbXyY3XoMjCyr/
 toSGTBoaHulVduKvqruoxXmdVazJd2+719w2fQ8+QAAAA==
X-Change-ID: 20261221-perf-readahead-empty-batch-32eb065b73c0
To: "Matthew Wilcox (Oracle)" <willy@infradead.org>, 
 Jan Kara <jack@suse.cz>, Andrew Morton <akpm@linux-foundation.org>
Cc: linux-fsdevel@vger.kernel.org, linux-mm@kvack.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798491980; l=3731;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=3OTzGBVIZ8ORDzdAR2evGh9u50RlQENEChX8Gm9LDGQ=;
 b=Z26tBwth0OhKWdNTT60zHQUs/56GJv5o26lj8tm46XtvruSvkXu3239VjMygxRr6DYADT7Djh
 A4ZMbuA4MRzC0GVs1C6WSPtJXxPQdxNomdnSl0cmz3p/ZJz1QqiVz94
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

page_cache_ra_unbounded() calls read_pages() on every cache hit,
but only the first hit in a run can have folios to submit. GCC and
Clang set up a stack frame even when the batch is empty.

Move the count check into a small wrapper. Use __always_inline
because Clang 23.1 otherwise folds __read_pages() into the wrapper
and leaves the call in the loop.

On x86-64, I timed repeated POSIX_FADV_WILLNEED calls on a fully
cached ext4 file. Median time savings over 12 paired runs were

                         128 KiB     2 MiB
  GCC 16.2                 19.5%     22.7%
  Clang 23.1               11.0%     16.2%
  Clang 23.1 ThinLTO        4.8%     11.5%

With GCC the median time per 128 KiB call fell from 205 to 164 ns.

Suggested-by: Andrew Morton <akpm@linux-foundation.org>
Link: https://lore.kernel.org/r/20261227183714.6ff680df0f82a6f494bfcfb5@linux-foundation.org
Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
With GCC on ext4, a 64-page hint with only the second page missing
took 4.0% longer than v1 and 3.2% less time than the unmodified
kernel. I saw no consistent speedup in ordinary sequential reads.
---
Changes in v2:
- Move the check and kernel-doc to a wrapper as Andrew suggested.
- Link to v1: https://patch.msgid.link/20261221-perf-readahead-empty-batch-v1-1-70940599ad55@gmail.com
---
 mm/readahead.c | 33 ++++++++++++++++++---------------
 1 file changed, 18 insertions(+), 15 deletions(-)

diff --git a/mm/readahead.c b/mm/readahead.c
index 6e5563290287ed..fbb33c0426ddb0 100644
--- a/mm/readahead.c
+++ b/mm/readahead.c
@@ -146,26 +146,12 @@ file_ra_state_init(struct file_ra_state *ra, struct address_space *mapping)
 }
 EXPORT_SYMBOL_GPL(file_ra_state_init);
 
-/**
- * read_pages() - Start IO for a contiguous range of allocated folios in the
- *                page cache.
- * @rac: Readahead control.
- *
- * When read_pages() returns, it is guaranteed that all of the folios will have
- * been processed or removed so that ``readahead_count(rac) == 0``. However,
- * that does not imply that ``readahead_index(rac)`` will be updated to point
- * to the end of the originally requested range because, for example, the
- * filesystem may expand the range upwards.
- */
-static void read_pages(struct readahead_control *rac)
+static void __read_pages(struct readahead_control *rac)
 {
 	const struct address_space_operations *aops = rac->mapping->a_ops;
 	struct folio *folio;
 	struct blk_plug plug;
 
-	if (!readahead_count(rac))
-		return;
-
 	if (unlikely(rac->_workingset))
 		psi_memstall_enter(&rac->_pflags);
 	blk_start_plug(&plug);
@@ -192,6 +178,23 @@ static void read_pages(struct readahead_control *rac)
 	BUG_ON(readahead_count(rac));
 }
 
+/**
+ * read_pages() - Start IO for a contiguous range of allocated folios in the
+ *                page cache.
+ * @rac: Readahead control.
+ *
+ * When read_pages() returns, it is guaranteed that all of the folios will have
+ * been processed or removed so that ``readahead_count(rac) == 0``. However,
+ * that does not imply that ``readahead_index(rac)`` will be updated to point
+ * to the end of the originally requested range because, for example, the
+ * filesystem may expand the range upwards.
+ */
+static __always_inline void read_pages(struct readahead_control *rac)
+{
+	if (readahead_count(rac))
+		__read_pages(rac);
+}
+
 static struct folio *ractl_alloc_folio(struct readahead_control *ractl,
 				       gfp_t gfp_mask, unsigned int order)
 {

---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261221-perf-readahead-empty-batch-32eb065b73c0

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

