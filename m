From: Christopher Lusk <clusk@northecho.dev>
Date: Sat, 12 Dec 2026 08:58:03 -0500
Subject: [PATCH RFC v4 1/3] iomap: add iomap_zero_range_killable()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-ext4-eintr-v4-1-08bf52277046@northecho.dev>
References: <20261212-b4-ext4-eintr-v4-0-08bf52277046@northecho.dev>
In-Reply-To: <20261212-b4-ext4-eintr-v4-0-08bf52277046@northecho.dev>
To: Christian Brauner <brauner@kernel.org>, Theodore Ts'o <tytso@mit.edu>, 
 Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Christoph Hellwig <hch@infradead.org>, Michal Hocko <mhocko@suse.com>, 
 Andreas Dilger <adilger.kernel@dilger.ca>, 
 Baokun Li <libaokun@linux.alibaba.com>, Jan Kara <jack@suse.cz>, 
 Ojaswin Mujoo <ojaswin@linux.ibm.com>, 
 "Ritesh Harjani (IBM)" <ritesh.list@gmail.com>, 
 Zhang Yi <yi.zhang@huawei.com>, Carlos Maiolino <cem@kernel.org>, 
 Andreas Gruenbacher <agruenba@redhat.com>, 
 Sungjong Seo <sj1557.seo@samsung.com>, Yuezhang Mo <yuezhang.mo@sony.com>, 
 Zhan Xusheng <zhanxusheng1024@gmail.com>, linux-ext4@vger.kernel.org, 
 linux-xfs@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 linux-mm@kvack.org, gfs2@lists.linux.dev, ntfs3@lists.linux.dev, 
 ntfs@lists.linux.dev, exfat@lists.linux.dev, 
 Christopher Lusk <clusk@northecho.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797083892; l=4148;
 i=clusk@northecho.dev; s=20261128; h=from:subject:message-id;
 bh=HpxsiFQnLfUnj/JFlvqWVy5Ol/U4QP4yIYaBAZ8cQbM=;
 b=k3HbQPkcAnDO8M5Xhkf0U485LpjOelyCcGi7GlAiAkOIZKRK6n+bxMrqNWeWHjt2b+SWvvzKH
 YLHxnupsarlCcbm3ldl5cke4R40EJ7X0sthxQlW/N2DzAVDC7VY8slB
X-Developer-Key: i=clusk@northecho.dev; a=ed25519;
 pk=ZM3GLuxrIQN40dt+s1cLwHjpuFeiMfiEYnQ/qyYhVGo=
X-Endpoint-Received: by B4 Relay for clusk@northecho.dev/20261128 with auth_id=1681
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a variant of iomap_zero_range() whose zeroing stops with -EINTR
when a fatal signal is pending. It sets a new iter flag,
IOMAP_KILLABLE.

No change yet: iomap_write_begin() already stops zeroing for a fatal
signal.

Suggested-by: Christoph Hellwig <hch@infradead.org>
Signed-off-by: Christopher Lusk <clusk@northecho.dev>
---
 fs/iomap/buffered-io.c | 34 +++++++++++++++++++++++++++++-----
 fs/iomap/trace.h       |  3 ++-
 include/linux/iomap.h  |  4 ++++
 3 files changed, 35 insertions(+), 6 deletions(-)

diff --git a/fs/iomap/buffered-io.c b/fs/iomap/buffered-io.c
index 25915c0f5e1c..9bf7eed9b2b8 100644
--- a/fs/iomap/buffered-io.c
+++ b/fs/iomap/buffered-io.c
@@ -1767,17 +1767,17 @@ iomap_fill_dirty_folios(
 }
 EXPORT_SYMBOL_GPL(iomap_fill_dirty_folios);
 
-int
-iomap_zero_range(struct inode *inode, loff_t pos, loff_t len, bool *did_zero,
-		iomap_iter_next_fn next,
-		const struct iomap_write_ops *write_ops, void *private)
+static int
+__iomap_zero_range(struct inode *inode, loff_t pos, loff_t len, bool *did_zero,
+		iomap_iter_next_fn next, const struct iomap_write_ops *write_ops,
+		void *private, unsigned int flags)
 {
 	struct folio_batch fbatch;
 	struct iomap_iter iter = {
 		.inode		= inode,
 		.pos		= pos,
 		.len		= len,
-		.flags		= IOMAP_ZERO,
+		.flags		= IOMAP_ZERO | flags,
 		.private	= private,
 		.fbatch		= &fbatch,
 	};
@@ -1816,8 +1816,32 @@ iomap_zero_range(struct inode *inode, loff_t pos, loff_t len, bool *did_zero,
 	}
 	return ret;
 }
+
+int
+iomap_zero_range(struct inode *inode, loff_t pos, loff_t len, bool *did_zero,
+		iomap_iter_next_fn next,
+		const struct iomap_write_ops *write_ops, void *private)
+{
+	return __iomap_zero_range(inode, pos, len, did_zero, next, write_ops,
+			private, 0);
+}
 EXPORT_SYMBOL_GPL(iomap_zero_range);
 
+/*
+ * Like iomap_zero_range(), but a fatal signal stops the zeroing with -EINTR.
+ * For callers that zero a range as large as the user makes it, such as up to
+ * an initialized size, and that can back out when the zeroing fails.
+ */
+int
+iomap_zero_range_killable(struct inode *inode, loff_t pos, loff_t len,
+		bool *did_zero, iomap_iter_next_fn next,
+		const struct iomap_write_ops *write_ops, void *private)
+{
+	return __iomap_zero_range(inode, pos, len, did_zero, next, write_ops,
+			private, IOMAP_KILLABLE);
+}
+EXPORT_SYMBOL_GPL(iomap_zero_range_killable);
+
 int
 iomap_truncate_page(struct inode *inode, loff_t pos, bool *did_zero,
 		iomap_iter_next_fn next,
diff --git a/fs/iomap/trace.h b/fs/iomap/trace.h
index d36a77b854aa..9b7f8a8255bb 100644
--- a/fs/iomap/trace.h
+++ b/fs/iomap/trace.h
@@ -104,7 +104,8 @@ DEFINE_RANGE_EVENT(iomap_zero_iter);
 	{ IOMAP_UNSHARE,	"UNSHARE" }, \
 	{ IOMAP_DAX,		"DAX" }, \
 	{ IOMAP_ATOMIC,		"ATOMIC" }, \
-	{ IOMAP_DONTCACHE,	"DONTCACHE" }
+	{ IOMAP_DONTCACHE,	"DONTCACHE" }, \
+	{ IOMAP_KILLABLE,	"KILLABLE" }
 
 #define IOMAP_F_FLAGS_STRINGS \
 	{ IOMAP_F_NEW,		"NEW" }, \
diff --git a/include/linux/iomap.h b/include/linux/iomap.h
index 78a1b7603a4f..59b76b3a5481 100644
--- a/include/linux/iomap.h
+++ b/include/linux/iomap.h
@@ -212,6 +212,7 @@ struct iomap_write_ops {
 #endif /* CONFIG_FS_DAX */
 #define IOMAP_ATOMIC		(1 << 9) /* torn-write protection */
 #define IOMAP_DONTCACHE		(1 << 10)
+#define IOMAP_KILLABLE		(1 << 11) /* zeroing stops for a fatal signal */
 
 /*
  * Return the existing mapping at pos, or reserve space starting at pos for up
@@ -454,6 +455,9 @@ unsigned int iomap_fill_dirty_folios(struct iomap_iter *iter, loff_t *start,
 int iomap_zero_range(struct inode *inode, loff_t pos, loff_t len,
 		bool *did_zero, iomap_iter_next_fn next,
 		const struct iomap_write_ops *write_ops, void *private);
+int iomap_zero_range_killable(struct inode *inode, loff_t pos, loff_t len,
+		bool *did_zero, iomap_iter_next_fn next,
+		const struct iomap_write_ops *write_ops, void *private);
 int iomap_truncate_page(struct inode *inode, loff_t pos, bool *did_zero,
 		iomap_iter_next_fn next,
 		const struct iomap_write_ops *write_ops, void *private);

-- 
2.56.1

