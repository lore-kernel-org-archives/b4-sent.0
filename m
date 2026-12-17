From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 16 Dec 2026 18:53:42 -0600
Subject: [PATCH] isofs: Unmap the zisofs output page with the address from
 kmap
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l2571-v1-1-b206517e3085@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAJYyI2sC/yXMTQ5AMBBA4avIrDUxjbaJq4iFn1GDIC0iadxds
 fwW7wXw5Jg8FEkARyd7XpcITBNoh3qxJLiLBplJjRK1mJrDilkqg0LpHJXKDZleQww2Rz1f36y
 sfvujGand3wPc9wPT9DapbgAAAA==
X-Change-ID: 20261216-kbug-l2571-56415547e7f6
To: Jan Kara <jack@suse.cz>
Cc: Andrew Morton <akpm@linux-foundation.org>, 
 linux-fsdevel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797468823; l=3419;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=X/iCLDxcyv4pZZ5gBMYK4RdFwZdYGG4LB6WHXIhtfJ0=;
 b=JSUVAMorrej6tn/JRowknXqsKC31dh86S2hBYbBpu8Um713hvkxfdEbCeShp+xf0vbP/HhWDF
 1aXA6ts5FYiB1+bzpWwgbT9AzrmFvvle/wEdQkyFMee8Mi1MXCCOs1O
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

zisofs_uncompress_block() keeps the kmap_local_folio() address only in
stream.next_out, which zlib advances. Once a page is full, next_out
points past the mapped page and is passed to kunmap_local(). On a
32-bit HIGHMEM kernel, kunmap_local() then warns and the mapping is not
released, so reading a zisofs file gives:

  WARNING: mm/highmem.c:623 at kunmap_local_indexed+0x124/0x160, CPU#0: init/1
  Call Trace:
   zisofs_read_folio+0x984/0xaf4
   read_pages+0x154/0x1e8
   page_cache_ra_unbounded+0xff/0x19c
   [...]
  DEBUG_LOCKS_WARN_ON(current->kmap_ctrl.idx)
  WARNING: include/linux/highmem-internal.h:17 at do_int80_syscall_32+0x2d8/0x448, CPU#0: init/1

A full sink page is also passed to kunmap_local(), though it
was never mapped.

Remember the mapped address in a local variable and unmap that. It is
NULL for the sink page, so that case needs no special check.

Found by a static analysis tool.

Fixes: 5bb6ce3aeb02 ("fs/isofs: replace kmap() with kmap_local_page()")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Boot-tested on i386 (HIGHMEM4G) in QEMU: reading a zisofs file gives the two warnings above without the patch and none with it; the file contents are identical.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/isofs/compress.o; no
  new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/isofs/compress.c | 14 ++++++++------
 1 file changed, 8 insertions(+), 6 deletions(-)

diff --git a/fs/isofs/compress.c b/fs/isofs/compress.c
index 2d23abaeb874..ecd6ddc168ca 100644
--- a/fs/isofs/compress.c
+++ b/fs/isofs/compress.c
@@ -47,6 +47,7 @@ static loff_t zisofs_uncompress_block(struct inode *inode, loff_t block_start,
 	unsigned int bufshift = ISOFS_BUFFER_BITS(inode);
 	unsigned int bufmask = bufsize - 1;
 	int i, block_size = block_end - block_start;
+	void *kaddr = NULL;
 	z_stream stream = { .total_out = 0,
 			    .avail_in = 0,
 			    .avail_out = 0, };
@@ -124,7 +125,8 @@ static loff_t zisofs_uncompress_block(struct inode *inode, loff_t block_start,
 
 		if (!stream.avail_out) {
 			if (folio) {
-				stream.next_out = kmap_local_folio(folio, poffset);
+				kaddr = kmap_local_folio(folio, poffset);
+				stream.next_out = kaddr;
 				stream.avail_out = folio_size(folio) - poffset;
 				poffset = 0;
 			} else {
@@ -179,9 +181,9 @@ static loff_t zisofs_uncompress_block(struct inode *inode, loff_t block_start,
 				flush_dcache_folio(folio);
 				folio_mark_uptodate(folio);
 			}
-			if (stream.next_out != (unsigned char *)zisofs_sink_page) {
-				kunmap_local(stream.next_out);
-				stream.next_out = NULL;
+			if (kaddr) {
+				kunmap_local(kaddr);
+				kaddr = NULL;
 			}
 			curpage++;
 		}
@@ -190,8 +192,8 @@ static loff_t zisofs_uncompress_block(struct inode *inode, loff_t block_start,
 	}
 inflate_out:
 	zlib_inflateEnd(&stream);
-	if (stream.next_out && stream.next_out != (unsigned char *)zisofs_sink_page)
-		kunmap_local(stream.next_out);
+	if (kaddr)
+		kunmap_local(kaddr);
 
 z_eio:
 	mutex_unlock(&zisofs_zlib_lock);

---
base-commit: db76e4b3b62c3466ba829ce49da26324be6ae1f2
change-id: 20261216-kbug-l2571-56415547e7f6

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

