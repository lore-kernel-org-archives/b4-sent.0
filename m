From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 02 Jan 2027 03:48:22 +0100
Subject: [PATCH] ceph: zero the holes that a partial write to an encrypted
 file reads
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ceph-fscrypt-rmw-hole-v1-1-2b4dcb7ba25d@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQ6CQAxA4auQrmkyjCjGqxAWTi1OjcKkHf9Cu
 LujLr/FewsYq7DBoVpA+SEm81TQ1BVQPE5nRjkVg3e+c43zSJwijkb6Thn19sQ4Xxn9ptuGPYV
 21wYobVIe5fX79sPfdg8Xpvydwbp+ABePyKN5AAAA
X-Change-ID: 20270102-ceph-fscrypt-rmw-hole-2375b8cb464b
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798858104; l=7353;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=VZThY7OsTNo229PwCpz5UWCtD377f089OW9N8qFjYC0=;
 b=5gtZ61u2Ay2Z7KKUzwSS0/tx9y5WfSbR/xNA0tXBiSPGxmAL2F9CQW8pgXv/jYbkuxZZQU9sV
 LcoChR50WDBCxX+o+TJc3nJTNshKA/s/bM6bHG2JKi38Jd4XdwSWPni
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A synchronous write to part of a crypto block reads the block, decrypts it,
copies the data over it and writes it back encrypted.  If the block is a
hole there is no ciphertext: the sparse read puts nothing in the page and
returns no extent.  The code then zeroes the page only up to the start of
the block (nothing at all with 4K pages) if it is the first block, and
decrypts the first and the last block regardless.  So the bytes around the
data become garbage, which is written to the file: silent corruption of
data that should read as zeroes.

If the object does not exist there is no decryption, but for the first
block the same wrong range is zeroed.  What was in the newly allocated
page is then written to the file, unless init_on_alloc has zeroed it.

Zero the whole block in both cases, and only decrypt a block that was read.
Put that in a helper, as the first and the last block need the same.

Tested with a test_dummy_encryption mount, 4M objects and a second client
that has the file open, which makes the writes synchronous.  Each write is
compared with what the second client reads, 20 tries each, number of tries
with wrong data (release kernel, init_on_alloc=0, Ceph main 764a27d2e60b):

  written to                            without this patch   with it
  a hole in an existing object
    50 bytes at 100 of a block                          20         0
    50 bytes at 0 of a block                            20         0
    the last 96 bytes of a block                        20         0
    3000 bytes over two blocks                          20         0
  a missing object
    50 bytes at 100 of a block                          20         0
    50 bytes at 0 of a block                             0         0
    the last 96 bytes of a block                        20         0
    3000 bytes over two blocks                          20         0
  3000 bytes over two blocks
    data and data                                        0         0
    data and a hole                                     20         0
    a hole and data                                     20         0

With init_on_alloc=1 the writes to a missing object are right without this
patch too, those to a hole in an existing object are not.

Fixes: 33a5f1709a44 ("ceph: add read/modify/write to ceph_sync_write")
Cc: stable@vger.kernel.org
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Testing this needs "ceph: don't decrypt a sync read that found no object",
sent separately: without it, reading a hole can crash the kernel.  The two
patches do not depend on each other otherwise.
---
 fs/ceph/file.c | 109 ++++++++++++++++++++++++++-------------------------------
 1 file changed, 49 insertions(+), 60 deletions(-)

diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index 09993acee60a..3b7cdc3577a3 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -1854,6 +1854,37 @@ ceph_direct_read_write(struct kiocb *iocb, struct iov_iter *iter,
 	return ret;
 }
 
+static void ceph_fscrypt_zero_block(struct page *page, u64 pos)
+{
+	unsigned int off = offset_in_page(pos);
+
+	zero_user_segment(page, off, off + CEPH_FSCRYPT_BLOCK_SIZE);
+}
+
+/*
+ * Prepare the crypto block at @pos for a partial overwrite, after the sparse
+ * read @op of just that block: decrypt it, or zero it if it is a hole.  There
+ * is no ciphertext for a hole, and nothing was received into the page.
+ */
+static int ceph_fscrypt_rmw_block(struct inode *inode,
+				  struct ceph_osd_req_op *op,
+				  struct page *page, u64 pos)
+{
+	if (op->extent.sparse_ext_cnt == 0) {
+		ceph_fscrypt_zero_block(page, pos);
+		return 0;
+	}
+
+	if (op->extent.sparse_ext_cnt != 1 ||
+	    ceph_sparse_ext_map_end(op) != CEPH_FSCRYPT_BLOCK_SIZE)
+		return -EIO;
+
+	return ceph_fscrypt_decrypt_block_inplace(inode, page,
+						  CEPH_FSCRYPT_BLOCK_SIZE,
+						  offset_in_page(pos),
+						  pos >> CEPH_FSCRYPT_BLOCK_SHIFT);
+}
+
 /*
  * Synchronous write, straight from __user pointer or user pages.
  *
@@ -2052,16 +2083,14 @@ ceph_sync_write(struct kiocb *iocb, struct iov_iter *from, loff_t pos,
 				ret = 0;
 
 				/*
-				 * zero out the soon-to-be uncopied parts of the
-				 * first and last pages.
+				 * zero out the first and last blocks, the data
+				 * is copied over them.
 				 */
 				if (first)
-					zero_user_segment(pages[0], 0,
-							  offset_in_page(first_pos));
+					ceph_fscrypt_zero_block(pages[0], first_pos);
 				if (last)
-					zero_user_segment(pages[num_pages - 1],
-							  offset_in_page(last_pos),
-							  PAGE_SIZE);
+					ceph_fscrypt_zero_block(pages[num_pages - 1],
+								last_pos);
 			} else {
 				if (ret < 0) {
 					ceph_osdc_put_request(req);
@@ -2069,66 +2098,26 @@ ceph_sync_write(struct kiocb *iocb, struct iov_iter *from, loff_t pos,
 					break;
 				}
 
-				op = &req->r_ops[0];
-				if (op->extent.sparse_ext_cnt == 0) {
-					if (first)
-						zero_user_segment(pages[0], 0,
-								  offset_in_page(first_pos));
-					else
-						zero_user_segment(pages[num_pages - 1],
-								  offset_in_page(last_pos),
-								  PAGE_SIZE);
-				} else if (op->extent.sparse_ext_cnt != 1 ||
-					   ceph_sparse_ext_map_end(op) !=
-						CEPH_FSCRYPT_BLOCK_SIZE) {
-					ret = -EIO;
-					ceph_osdc_put_request(req);
-					ceph_release_page_vector(pages, num_pages);
-					break;
-				}
-
-				if (first && last) {
-					op = &req->r_ops[1];
-					if (op->extent.sparse_ext_cnt == 0) {
-						zero_user_segment(pages[num_pages - 1],
-								  offset_in_page(last_pos),
-								  PAGE_SIZE);
-					} else if (op->extent.sparse_ext_cnt != 1 ||
-						   ceph_sparse_ext_map_end(op) !=
-							CEPH_FSCRYPT_BLOCK_SIZE) {
-						ret = -EIO;
-						ceph_osdc_put_request(req);
-						ceph_release_page_vector(pages, num_pages);
-						break;
-					}
-				}
-
 				/* Grab assert version. It must be non-zero. */
 				assert_ver = req->r_version;
 				WARN_ON_ONCE(ret > 0 && assert_ver == 0);
 
-				ceph_osdc_put_request(req);
+				op = &req->r_ops[0];
 				if (first) {
-					ret = ceph_fscrypt_decrypt_block_inplace(inode,
-							pages[0], CEPH_FSCRYPT_BLOCK_SIZE,
-							offset_in_page(first_pos),
-							first_pos >> CEPH_FSCRYPT_BLOCK_SHIFT);
-					if (ret < 0) {
-						ceph_release_page_vector(pages, num_pages);
-						break;
-					}
+					ret = ceph_fscrypt_rmw_block(inode, op, pages[0],
+								     first_pos);
+					op++;
 				}
-				if (last) {
-					ret = ceph_fscrypt_decrypt_block_inplace(inode,
-							pages[num_pages - 1],
-							CEPH_FSCRYPT_BLOCK_SIZE,
-							offset_in_page(last_pos),
-							last_pos >> CEPH_FSCRYPT_BLOCK_SHIFT);
-					if (ret < 0) {
-						ceph_release_page_vector(pages, num_pages);
-						break;
-					}
+				if (ret >= 0 && last)
+					ret = ceph_fscrypt_rmw_block(inode, op,
+								     pages[num_pages - 1],
+								     last_pos);
+				if (ret < 0) {
+					ceph_osdc_put_request(req);
+					ceph_release_page_vector(pages, num_pages);
+					break;
 				}
+				ceph_osdc_put_request(req);
 			}
 		}
 

---
base-commit: 5f079b892c317c89c2dbc0d0135e55b33d11a9dc
change-id: 20270102-ceph-fscrypt-rmw-hole-2375b8cb464b

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

