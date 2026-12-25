From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 05:54:51 +0100
Subject: [PATCH 2/3] ceph: clear the page after the EOF before writing it
 back
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-ceph-eof-page-v1-2-67834e1d1060@clyso.com>
References: <20261225-ceph-eof-page-v1-0-67834e1d1060@clyso.com>
In-Reply-To: <20261225-ceph-eof-page-v1-0-67834e1d1060@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Max Kellermann <max.kellermann@ionos.com>, 
 David Howells <dhowells@redhat.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798174496; l=3863;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=m8D4+S/uShmrFOBgy1urHPW43Y/viQydBgnQ+gisjOY=;
 b=RheeZMWzvgwJp/AJloK/6E67sUwb4WSHWl+gRavEmCGawaAxXyBpL6SYNYN3nx/uCcPzPfRlt
 G3IzyWWjJ58Ci83ID5jAoPb59Qs7aadYRboSmhMM7zPBZcgLByARYIG
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An application can store something after the EOF through a shared mapping.
Nobody clears that at writeback, while other filesystems do (for example
block_write_full_folio() and iomap).  It isn't sent to the OSDs, with two
exceptions:

 - fscache gets the whole last page

 - the last block of an encrypted file is encrypted and sent as a whole

When the file has grown later and the page cache was dropped, reading the
page returns what was stored there instead of zeros:

  - map a file of 102943 bytes shared, store to the last byte and to
    the rest of its page, fsync(), drop the page cache
  - ftruncate() to 2M, read the page

cachefiles_collect_write() clears such padding, but only when a write
issued by netfslib jumps over it, which doesn't happen here.

Clear the rest of the page before it is encrypted and written.  The folio
is locked and write-protected at that point.  Use the size that also
limits what is sent to the OSDs: the size of the snapshot when writing
data of one.

cachefiles sometimes hides the problem by clearing what is after the old
EOF, but that also hits data that was written there.  It stops doing that
with "cachefiles: track the size of writes by fscache_write_to_cache()",
which is sent separately and needs this patch.

Files with something else than zeros after the old EOF, on a KASAN and
lockdep kernel:

                                              before     after
  "fsc", ftruncate() up                       16 of 16   0 of 16
  "fsc", snapshot, then ftruncate() up         8 of 8    0 of 8
  encrypted, no "fsc", ftruncate() up          8 of 8    0 of 8
  encrypted, "fsc", ftruncate() up             8 of 8    0 of 8

The snapshot case failed for 3 of 8 files in another run before.

Fixes: 1702e7973410 ("ceph: add fscache writeback support")
Fixes: d55207717ded ("ceph: add encryption support to writepage and writepages")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 6c40a5a870fe..37b1c34d77af 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -1049,6 +1049,25 @@ static u64 get_writepages_data_length(struct inode *inode,
 	return ret;
 }
 
+/*
+ * Clear what follows the EOF in a folio that is about to be written.  A store
+ * through a shared mapping may have left something there.  It must neither get
+ * into fscache, which is given whole pages, nor into the last block of an
+ * encrypted file, or it shows up when the file grows.
+ *
+ * @i_size is the size that limits what is written.  For data of a snapshot that
+ * isn't the size of the inode, which may have been truncated since.
+ *
+ * The folio must be locked, and clean so that nobody can store to it.
+ */
+static void ceph_folio_clear_after_eof(struct folio *folio, loff_t i_size)
+{
+	loff_t pos = folio_pos(folio);
+
+	if (i_size > pos && i_size < pos + folio_size(folio))
+		folio_zero_segment(folio, i_size - pos, folio_size(folio));
+}
+
 /* Write-protect a locked folio, so that the next store to it causes a fault. */
 static void ceph_folio_mkclean(struct folio *folio)
 {
@@ -1232,6 +1251,7 @@ static int write_folio_nounlock(struct folio *folio,
 	if (wlen < len)
 		len = wlen;
 
+	ceph_folio_clear_after_eof(folio, ceph_wbc.i_size);
 	folio_start_writeback(folio);
 	if (caching)
 		ceph_folio_start_fscache(folio);
@@ -1859,6 +1879,11 @@ void ceph_process_folio_batch(struct address_space *mapping,
 			continue;
 		}
 
+		/* before it's encrypted */
+		ceph_folio_clear_after_eof(folio, ceph_wbc->size_stable ?
+					   ceph_wbc->i_size :
+					   i_size_read(inode));
+
 		/*
 		 * We have something to write.  If this is
 		 * the first locked page this time through,

-- 
2.53.0

