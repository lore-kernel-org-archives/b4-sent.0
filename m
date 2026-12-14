From: Xiubo Li <xiubo.li@clyso.com>
Date: Mon, 14 Dec 2026 12:15:00 +0100
Subject: [PATCH] ceph: continue a retried netfs read from where it stopped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-ceph-netfs-retry-transferred-v1-1-d254a4a71bbc@clyso.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBAF0KuQWTsJbYAGr2JcYPsrdVHJTDUQw
 t2tunybt5NCEpTOzU6Cd9L0zBXm1JCfp3wHp1BNtrWDsaZjj2XmjBKVBUU2LjJljRBB4C60Yz8
 443o3Ui0WQUzrr79c/9bX7QFfvicdxwfTmUW+gAAAAA==
X-Change-ID: 20261214-ceph-netfs-retry-transferred-4d0956717579
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: David Howells <dhowells@redhat.com>, ceph-devel@vger.kernel.org, 
 netfs@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797246906; l=8358;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=zVQG2/6k5x++MThhPJVC/zwPXH1BUevz11U2mGU5AY4=;
 b=umaAe8/lIHfYg55+/efOQcawwQHQnRe1LZsA7zOCKwCIeSrzpN2w2wU0X5AdEyeSORR1A8FgK
 Toqf/tUf0doCdy4ULOf4jVY63LW+LMm+ayqTYmkd6AIDHbU9pYSW1qe
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When netfslib retries a read subrequest that made partial progress, it
keeps ->start and ->len, sets up ->io_iter for the remaining part only,
and expects the filesystem to read from ->start + ->transferred.  CephFS
ignores ->transferred:

 - ceph_netfs_issue_read() asks the OSD for ->len bytes at ->start.  The
   reply is larger than the iterator, so libceph drops it ("get_reply ...
   data 65536 > preallocated 32768, skipping") and the read never
   completes.

 - ceph_netfs_prepare_read() computes the object boundary from ->start,
   so when netfslib merges several subrequests into one retry, the retry
   can cross an object boundary.  The OSD request is then cut short at the
   boundary and the rest of the range is cleared to zeros.

 - finish_netfs_read() sets ->transferred instead of adding to it, and
   compares the result with ->len instead of what was left to read.

The OSD path itself never asks for a retry, as it always sets
NETFS_SREQ_CLEAR_TAIL.  But a read from the cache that fails is marked
NETFS_SREQ_NEED_RETRY by netfslib and reissued to the server with
->transferred kept, so a cache read that fails after partial progress
reaches these paths.

Use ->start + ->transferred and ->len - ->transferred throughout.
An encrypted read can only continue on an fscrypt block boundary, so
fail it if ->transferred is not block-aligned.

Tested with a test-only module parameter in finish_netfs_read() that
makes the first read of a readahead subrequest return half of its data
without NETFS_SREQ_CLEAR_TAIL, so that netfslib retries the rest
("short"), or that does so only for the last subrequest
of a 4MiB object and makes the first subrequest of the next object
retry without progress, so that netfslib merges both into one retry
across the object boundary ("merge").  7.4.0-rc2 with ceph-client
testing 27102e1331bc, vstart cluster with 3 OSDs, rsize=65536, files of
16MiB+5, 64MiB and 64MiB+4097, 3 rounds (9 reads), each compared with
the written data:

  case          retries   without this patch    with this patch
  short         3888      read hangs (*)        9/9 OK
  merge         60        -                     9/9 OK
  merge, no     60        -                     3/9 OK (**)
   prepare_read
   change
  short, fsc    1296      -                     9/9 OK

  (*)  16 OSD requests stuck, "data 65536 > preallocated 32768"
  (**) 32KiB of zeros at the retried object boundaries (4MiB, 12MiB,
       20MiB, ...) of the two files that are not a multiple of 4MiB

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
CephFS ignores subreq->transferred when netfslib retries a read
subrequest that made partial progress: the OSD read is reissued for the
whole subrequest into an iterator that only covers the rest, libceph
drops the reply and the read hangs.  The object boundary is also
computed from the original start, so a merged retry can cross it and
leave zeros behind.

The OSD path never asks for such a retry by itself, so this was found
and tested with a test-only injection (described in the commit
message).  It can be reached for real when a cache read fails after
partial progress and netfslib retries it from the server.

The patch applies to vfs-7.5.netfs (David's bvecq series) as well.
---
 fs/ceph/addr.c | 43 ++++++++++++++++++++++++++++++-------------
 1 file changed, 30 insertions(+), 13 deletions(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 66aeb41d0a73..67e400134ccc 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -467,6 +467,8 @@ static void finish_netfs_read(struct ceph_osd_request *req)
 	struct ceph_osd_req_op *op = &req->r_ops[0];
 	int err = req->r_result;
 	bool sparse = (op->op == CEPH_OSD_OP_SPARSE_READ);
+	/* A retried subrequest has already got the data up to ->transferred */
+	size_t remain = subreq->len - subreq->transferred;
 
 	ceph_update_read_metrics(&fsc->mdsc->metric, req->r_start_latency,
 				 req->r_end_latency, op->extent.length, err);
@@ -486,17 +488,18 @@ static void finish_netfs_read(struct ceph_osd_request *req)
 	if (err >= 0) {
 		if (sparse && err > 0)
 			err = ceph_sparse_ext_map_end(op);
-		if (err < subreq->len &&
+		if (err < remain &&
 		    subreq->rreq->origin != NETFS_UNBUFFERED_READ &&
 		    subreq->rreq->origin != NETFS_DIO_READ)
 			__set_bit(NETFS_SREQ_CLEAR_TAIL, &subreq->flags);
 		if (IS_ENCRYPTED(inode) && err > 0) {
 			err = ceph_fscrypt_decrypt_extents(inode,
-					osd_data->pages, subreq->start,
+					osd_data->pages,
+					subreq->start + subreq->transferred,
 					op->extent.sparse_ext,
 					op->extent.sparse_ext_cnt);
-			if (err > subreq->len)
-				err = subreq->len;
+			if (err > remain)
+				err = remain;
 		}
 		if (err > 0)
 			__set_bit(NETFS_SREQ_CLEAR_TAIL, &subreq->flags);
@@ -515,7 +518,7 @@ static void finish_netfs_read(struct ceph_osd_request *req)
 						 false, err,
 						 req->r_start_latency,
 						 req->r_end_latency);
-		subreq->transferred = err;
+		subreq->transferred += err;
 		err = 0;
 	}
 	subreq->error = err;
@@ -536,6 +539,7 @@ static bool ceph_netfs_issue_op_inline(struct netfs_io_subrequest *subreq)
 	struct ceph_mds_client *mdsc = ceph_sb_to_mdsc(inode->i_sb);
 	ssize_t err = 0;
 	size_t len;
+	u64 pos;
 	int mode;
 
 	if (rreq->origin != NETFS_UNBUFFERED_READ &&
@@ -543,7 +547,7 @@ static bool ceph_netfs_issue_op_inline(struct netfs_io_subrequest *subreq)
 		__set_bit(NETFS_SREQ_CLEAR_TAIL, &subreq->flags);
 	__clear_bit(NETFS_SREQ_COPY_TO_CACHE, &subreq->flags);
 
-	if (subreq->start >= inode->i_size)
+	if (subreq->start + subreq->transferred >= inode->i_size)
 		goto out;
 
 	/* We need to fetch the inline data. */
@@ -572,14 +576,16 @@ static bool ceph_netfs_issue_op_inline(struct netfs_io_subrequest *subreq)
 		return false;
 	}
 
-	if (subreq->start >= iinfo->inline_len) {
+	pos = subreq->start + subreq->transferred;
+	if (pos >= iinfo->inline_len) {
 		ceph_mdsc_put_request(req);
 		err = -ENODATA;
 		goto out;
 	}
 
-	len = min_t(size_t, iinfo->inline_len - subreq->start, subreq->len);
-	err = copy_to_iter(iinfo->inline_data + subreq->start, len, &subreq->io_iter);
+	len = min_t(size_t, iinfo->inline_len - pos,
+		    subreq->len - subreq->transferred);
+	err = copy_to_iter(iinfo->inline_data + pos, len, &subreq->io_iter);
 	if (err == 0) {
 		err = -EFAULT;
 	} else {
@@ -610,8 +616,13 @@ static int ceph_netfs_prepare_read(struct netfs_io_subrequest *subreq)
 	u64 objno, objoff;
 	u32 xlen;
 
-	/* Truncate the extent at the end of the current block */
-	ceph_calc_file_object_mapping(&ci->i_layout, subreq->start, subreq->len,
+	/*
+	 * Truncate the extent at the end of the current block.  A retry keeps
+	 * ->start and ->len and continues from ->start + ->transferred.
+	 */
+	ceph_calc_file_object_mapping(&ci->i_layout,
+				      subreq->start + subreq->transferred,
+				      subreq->len - subreq->transferred,
 				      &objno, &objoff, &xlen);
 	rreq->io_streams[0].sreq_max_len = umin(xlen, fsc->mount_options->rsize);
 	return 0;
@@ -629,7 +640,8 @@ static void ceph_netfs_issue_read(struct netfs_io_subrequest *subreq)
 	int err = 0;
 	u64 len;
 	bool sparse = IS_ENCRYPTED(inode) || ceph_test_mount_opt(fsc, SPARSEREAD);
-	u64 off = subreq->start;
+	/* A retry continues from where the previous attempt stopped. */
+	u64 off = subreq->start + subreq->transferred;
 	int extent_cnt;
 
 	if (ceph_inode_is_shutdown(inode)) {
@@ -645,7 +657,12 @@ static void ceph_netfs_issue_read(struct netfs_io_subrequest *subreq)
 	// PAGE_SIZE and fscrypt blocks are at most PAGE_SIZE.  What needs to
 	// happen is for the fscrypt driving to be moved into netfslib and the
 	// data in the cache also to be stored encrypted.
-	len = subreq->len;
+	len = subreq->len - subreq->transferred;
+	if (IS_ENCRYPTED(inode) &&
+	    WARN_ON_ONCE(!IS_ALIGNED(subreq->transferred, CEPH_FSCRYPT_BLOCK_SIZE))) {
+		err = -EIO;
+		goto out;
+	}
 	ceph_fscrypt_adjust_off_and_len(inode, &off, &len);
 
 	req = ceph_osdc_new_request(&fsc->client->osdc, &ci->i_layout, vino,

---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261214-ceph-netfs-retry-transferred-4d0956717579

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

