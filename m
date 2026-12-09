From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Wed, 09 Dec 2026 19:39:45 +0100
Subject: [PATCH] ntfs: keep metadata folio reads out of filesystem reclaim
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-ntfs-metadata-folio-nofs-v1-1-999c43d64dc7@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMyw7CIBBFf6WZtURA6+tXjAuggx2jg2HQNGn67
 0JdnpN7zwyCmVDg0s2Q8UtCiSuYTQdhdHxHRUNlsNoejNUnxSWKemFxgytOxfSkpDhVp3U0Z9P
 3u+O+h3p/Z4w0renr7c/y8Q8MpfXawjtB5bPjMDbVyts1zzgVWJYfBC5SFp0AAAA=
X-Change-ID: 20261208-ntfs-metadata-folio-nofs-00f191553745
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3889;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=P31EEHe/awyMWRAUUePyqkPnJVEyAWpUqkV1zpbrGnY=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzJBQXpD371XTrOFsa98c6ShfFHvF6oncoUtbcs//3ix
 WY9n8QvHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZhIATsjw4aUKXyz3GesWzen
 Z8sbFeY9tb/FvXm9jq3d2rnIesqlbwaMDP9ObQ8UcHihzbeeY9/ldUcUn99QONl0Ma5Gs3/qzv6
 P0ZwA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_read_metadata_folio() allocates the page cache folio with the gfp
mask of the mapping, which allows __GFP_FS, and ->read_folio() allocates
its bio the same way. Callers hold an inode's mrec_lock across the read,
for example __ntfs_write_inode() through map_mft_record(). Reclaim from
such an allocation can evict an unused inode, and when that inode's mft
record is still dirty after a failed write, ntfs_evict_big_inode()
commits it and takes its mrec_lock inside reclaim. The lock is then
taken both inside reclaim and around an allocation that can enter
reclaim, an order that lockdep reports as a possible deadlock.

Run the whole read in a memalloc_nofs_save() scope, so that reclaim from
its allocations does not enter the filesystem.

Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
There is no reproducer. Lockdep reports the order only after reclaim has
evicted an inode whose mft record write failed. Any metadata read that
allocates a folio under an mrec_lock records the other half.

The reproducers in https://github.com/xerrni/linux-ntfs give the same
results on a lockdep kernel with and without the patch.
---
 fs/ntfs/aops.c | 44 +++++++++++++++++++++++++++++++-------------
 1 file changed, 31 insertions(+), 13 deletions(-)

diff --git a/fs/ntfs/aops.c b/fs/ntfs/aops.c
index d0d1a8402bc..6050d8ef7e3 100644
--- a/fs/ntfs/aops.c
+++ b/fs/ntfs/aops.c
@@ -7,6 +7,7 @@
  * Copyright (c) 2025 LG Electronics Co., Ltd.
  */
 
+#include <linux/sched/mm.h>
 #include <linux/swap.h>
 #include <linux/writeback.h>
 
@@ -305,19 +306,8 @@ static int ntfs_swap_activate(struct swap_info_struct *sis,
 			ntfs_read_iomap_next);
 }
 
-/**
- * ntfs_read_metadata_folio - read a metadata folio, ignoring fatal signals
- * @mapping:	address space of the metadata inode or block device
- * @index:	page cache index to read
- *
- * Like read_mapping_folio(), but the wait for the read cannot be interrupted,
- * so a fatal signal cannot fail a metadata read in the middle of an update.
- * The caller must not hold the lock of the folio at @index.
- *
- * Return: the uptodate folio with a reference held, or an ERR_PTR().
- */
-struct folio *ntfs_read_metadata_folio(struct address_space *mapping,
-				       pgoff_t index)
+static struct folio *__ntfs_read_metadata_folio(struct address_space *mapping,
+						pgoff_t index)
 {
 	struct folio *folio;
 	int err;
@@ -364,6 +354,34 @@ struct folio *ntfs_read_metadata_folio(struct address_space *mapping,
 	return folio;
 }
 
+/**
+ * ntfs_read_metadata_folio - read a metadata folio, ignoring fatal signals
+ * @mapping:	address space of the metadata inode or block device
+ * @index:	page cache index to read
+ *
+ * Like read_mapping_folio(), but the wait for the read cannot be interrupted,
+ * so a fatal signal cannot fail a metadata read in the middle of an update.
+ * The caller must not hold the lock of the folio at @index.
+ *
+ * Return: the uptodate folio with a reference held, or an ERR_PTR().
+ */
+struct folio *ntfs_read_metadata_folio(struct address_space *mapping,
+				       pgoff_t index)
+{
+	unsigned int nofs_flags;
+	struct folio *folio;
+
+	/*
+	 * Callers can hold an mrec_lock. Reclaim takes one when it evicts an
+	 * inode whose mft record is still dirty, so keep the allocations of
+	 * the read out of the filesystem.
+	 */
+	nofs_flags = memalloc_nofs_save();
+	folio = __ntfs_read_metadata_folio(mapping, index);
+	memalloc_nofs_restore(nofs_flags);
+	return folio;
+}
+
 const struct address_space_operations ntfs_aops = {
 	.read_folio		= ntfs_read_folio,
 	.readahead		= ntfs_readahead,

---
base-commit: dfefdcb22d581ba4606caf43720efbca72d6dd59
change-id: 20261208-ntfs-metadata-folio-nofs-00f191553745

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

