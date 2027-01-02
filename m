From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 02 Jan 2027 05:35:34 +0100
Subject: [PATCH v2 3/3] ceph: drop a folio read without Fc before a store
 dirties it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ceph-writeback-fixes-v2-3-1563148144b2@clyso.com>
References: <20270102-ceph-writeback-fixes-v2-0-1563148144b2@clyso.com>
In-Reply-To: <20270102-ceph-writeback-fixes-v2-0-1563148144b2@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864551; l=10216;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=cxnIroC5AP9WpoIxgm2aV1xBBYJ0NtEx+vgYOy+2Qps=;
 b=klFMYkWRZ7pMs953djR+YHEIQszXc8Jd+CsVc3WBmUlmpA5ayUUb3XIvAaKwB1nRaJecpziJQ
 mYhQZ2WWWb0D3FK4P9uQllV6eFaxP1eV28MZyg0GYTDf5kYFHZhgLDt
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A shared mapping is faulted in from the page cache also while the
client holds no Fc, the file being in MIX: ceph_filemap_fault() only
falls back to the inline data path if the file has inline data, and
the read for the fault also reads around it.  Nothing drops such folios
when the client gets Fc and Fb later, so they may still hold what the
file had before other clients wrote to it.  A store through the
mapping, or a write() into such a clean folio, then dirties it as a
whole, and its writeback puts the stale bytes over what the other
clients wrote.

Mark every folio of a read issued without Fc (the rw context of the
fault has no Fc or LAZYIO) with PG_checked.  page_mkwrite() and
write_begin() with Fc drop such a folio, writing it back first if it is
dirty, and read it again; the local cache is invalidated as well, as it
may hold the same data.  Without Fc a folio read again would be marked
again, a folio pinned for DMA has to stay, and a folio that cannot be
dropped (its writeback fails) stays too: those are dirtied as they are,
as before.  The pin is checked with the folio locked and unmapped, so it
cannot be pinned between the check and its removal: a new pin needs a
fault, which waits for the folio lock.  Reads through the mapping or
with read() are not made coherent by this.  With fsc, a folio read
without Fc from the local cache is not marked, as netfs does not ask
ceph to read it, so the stale data this caches can still be written back
over other clients' writes.

Tested on a vstart cluster with two kernel clients (testing on a KASAN
kernel, this patch on KASAN and release kernels): B maps the file and
reads page 0 while C holds it open for write; C writes 16 bytes at
1000 into the page B faulted in (a one page file), or into page 5,
which the fault read around (a 16 page file), and closes; B gets Fb
and changes byte 0 of that page, through the mapping or with pwrite():

                   store through the map   pwrite()
  page faulted in
  testing          C's bytes lost          C's bytes lost
  with this patch  C's bytes kept          C's bytes kept
  page read around
  testing          C's bytes lost          C's bytes lost
  with this patch  C's bytes kept          C's bytes kept

With a test-only delay after write_begin() decided to drop a folio
that was dirtied as it was in MIX, a pin taken in the delay through
its writable PTE keeps the folio, and the bytes stored through the pin
reach the OSD.

fsx (mapped reads and writes on) passes with this patch on the release
kernel: 3 x 20000 operations with another client holding the file open
for write (MIX), and 100000 operations on one client.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c  | 114 +++++++++++++++++++++++++++++++++++++++++++++++++++++++-
 fs/ceph/super.h |   3 ++
 2 files changed, 116 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 58f1320f1efa..81e84b5e1a21 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -638,9 +638,27 @@ static int ceph_netfs_prepare_read(struct netfs_io_subrequest *subreq)
 	return 0;
 }
 
+/* see ceph_folio_may_be_stale() */
+static void ceph_mark_read_without_fc(struct address_space *mapping,
+				      loff_t start, size_t len)
+{
+	pgoff_t index = start >> PAGE_SHIFT;
+	pgoff_t end = (start + len - 1) >> PAGE_SHIFT;
+	struct folio_batch fbatch;
+	unsigned int i;
+
+	folio_batch_init(&fbatch);
+	while (filemap_get_folios(mapping, &index, end, &fbatch)) {
+		for (i = 0; i < folio_batch_count(&fbatch); i++)
+			folio_set_checked(fbatch.folios[i]);
+		folio_batch_release(&fbatch);
+	}
+}
+
 static void ceph_netfs_issue_read(struct netfs_io_subrequest *subreq)
 {
 	struct netfs_io_request *rreq = subreq->rreq;
+	struct ceph_netfs_request_data *priv = rreq->netfs_priv;
 	struct inode *inode = rreq->inode;
 	struct ceph_inode_info *ci = ceph_inode(inode);
 	struct ceph_fs_client *fsc = ceph_inode_to_fs_client(inode);
@@ -659,6 +677,11 @@ static void ceph_netfs_issue_read(struct netfs_io_subrequest *subreq)
 		goto out;
 	}
 
+	/* marked while still locked, before anything can dirty them */
+	if (priv && priv->no_fc && subreq->len)
+		ceph_mark_read_without_fc(inode->i_mapping, subreq->start,
+					  subreq->len);
+
 	if (ceph_has_inline_data(ci) && ceph_netfs_issue_op_inline(subreq))
 		return;
 
@@ -771,6 +794,7 @@ static int ceph_init_request(struct netfs_io_request *rreq, struct file *file)
 	struct ceph_file_info *fi = file ? file->private_data : NULL;
 	int got = 0, want = CEPH_CAP_FILE_CACHE;
 	struct ceph_netfs_request_data *priv;
+	struct ceph_rw_context *ctx;
 	int ret = 0;
 
 	/* [DEPRECATED] Use PG_private_2 to mark folio being written to the cache. */
@@ -807,7 +831,10 @@ static int ceph_init_request(struct netfs_io_request *rreq, struct file *file)
 		 * ceph_read_iter() and ceph_filemap_fault() hold caps and
 		 * register an rw context before entering the page cache.
 		 */
-		if (ceph_find_rw_context(fi)) {
+		ctx = ceph_find_rw_context(fi);
+		if (ctx) {
+			priv->no_fc = !(ctx->caps & (CEPH_CAP_FILE_CACHE |
+						     CEPH_CAP_FILE_LAZYIO));
 			rreq->netfs_priv = priv;
 			return 0;
 		}
@@ -858,6 +885,7 @@ static int ceph_init_request(struct netfs_io_request *rreq, struct file *file)
 	}
 
 	priv->caps = got;
+	priv->no_fc = !(got & (CEPH_CAP_FILE_CACHE | CEPH_CAP_FILE_LAZYIO));
 	rreq->netfs_priv = priv;
 	rreq->io_streams[0].sreq_max_len = fsc->mount_options->rsize;
 
@@ -2499,6 +2527,67 @@ static bool ceph_folio_write_leaves_gap(const struct folio *folio,
 	return start + len < dr->start || start > dr->end;
 }
 
+/*
+ * A folio read in while this client held no Fc (the file in MIX: a fault
+ * and its read-around read through the page cache without it) is marked
+ * checked: it may miss what other clients wrote since, as nothing drops
+ * it when Fc comes back.  A write into it, or a store, dirties the whole
+ * folio, and the stale bytes would go out with it.  With Fc it is
+ * dropped first and read again.  Without Fc it would only be marked
+ * again, and a folio pinned for DMA has to stay: those, and one that
+ * cannot be dropped, are dirtied as they are, as before.
+ */
+static bool ceph_folio_may_be_stale(struct inode *inode, struct folio *folio)
+{
+	return folio_test_checked(folio) && !folio_maybe_dma_pinned(folio) &&
+	       (ceph_caps_issued(ceph_inode(inode)) & CEPH_CAP_FILE_CACHE);
+}
+
+/*
+ * Drop such a folio from the page cache, writing it back first if it is
+ * dirty.  It is checked for a pin with the folio locked and unmapped: a
+ * new pin then needs a fault, which waits for the folio lock, so the
+ * folio cannot be pinned before it is removed.  The caller holds a
+ * reference and does not hold the folio lock.  Returns 0 if the folio is
+ * no longer in the page cache.
+ */
+static int ceph_drop_stale_folio(struct inode *inode, struct folio *folio)
+{
+	struct address_space *mapping = inode->i_mapping;
+	bool written = false;
+	int err;
+
+	for (;;) {
+		folio_lock(folio);
+		if (folio->mapping != mapping) {
+			err = 0;
+			break;
+		}
+		unmap_mapping_pages(mapping, folio->index,
+				    folio_nr_pages(folio), false);
+		if (folio_maybe_dma_pinned(folio)) {
+			err = -EBUSY;
+			break;
+		}
+		if (!folio_test_dirty(folio) && !folio_test_writeback(folio)) {
+			/* the local cache may hold the same stale data */
+			ceph_fscache_invalidate(inode, false);
+			err = generic_error_remove_folio(mapping, folio);
+			break;
+		}
+		folio_unlock(folio);
+		if (written)
+			return -EBUSY;
+		written = true;
+		err = filemap_write_and_wait_range(mapping, folio_pos(folio),
+						   folio_next_pos(folio) - 1);
+		if (err)
+			return err;
+	}
+	folio_unlock(folio);
+	return err;
+}
+
 /*
  * We are only allowed to write into/dirty the page if the page is
  * clean, or already dirty within the same snap context.
@@ -2513,6 +2602,7 @@ static int ceph_write_begin(const struct kiocb *iocb,
 	struct ceph_inode_info *ci = ceph_inode(inode);
 	struct ceph_dirty_range *dr = NULL;
 	bool lazy = ceph_file_is_lazy(file), noread = false;
+	bool drop_tried = false;
 	int r;
 
 	*fsdata = NULL;
@@ -2534,6 +2624,18 @@ static int ceph_write_begin(const struct kiocb *iocb,
 		}
 		noread = r > 0;
 		folio = *foliop;
+		if (!noread && !drop_tried &&
+		    ceph_folio_may_be_stale(inode, folio)) {
+			drop_tried = true;
+			doutc(ceph_inode_to_client(inode),
+			      "%llx.%llx %llu dropping folio read without Fc\n",
+			      ceph_vinop(inode), folio_pos(folio));
+			folio_unlock(folio);
+			ceph_drop_stale_folio(inode, folio);
+			folio_put(folio);
+			*foliop = NULL;
+			continue;
+		}
 		if (!lazy || !ceph_folio_write_leaves_gap(folio, pos, len))
 			break;
 
@@ -2984,6 +3086,15 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 		goto retry_caps;
 	}
 
+	/* see ceph_folio_may_be_stale(); one not dropped is dirtied as is */
+	if (ceph_folio_may_be_stale(inode, folio) &&
+	    !ceph_drop_stale_folio(inode, folio)) {
+		doutc(cl, "%llx.%llx %llu~%zd dropped folio read without Fc\n",
+		      ceph_vinop(inode), off, len);
+		ret = VM_FAULT_NOPAGE;
+		goto out_put;
+	}
+
 	/* Update time before taking folio lock */
 	file_update_time(vma->vm_file);
 	inode_inc_iversion_raw(inode);
@@ -3031,6 +3142,7 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 			__mark_inode_dirty(inode, dirty);
 	}
 
+out_put:
 	doutc(cl, "%llx.%llx %llu~%zd dropping cap refs on %s ret %x\n",
 	      ceph_vinop(inode), off, len, ceph_cap_string(got), ret);
 	ceph_put_cap_refs_async(ci, got);
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index a204c5d497f7..7a81ad485b52 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -569,6 +569,9 @@ struct ceph_netfs_request_data {
 
 	/* Set it if the request is a random read miss, not readahead */
 	bool file_ra_random;
+
+	/* Set it if read without Fc: see ceph_folio_may_be_stale() */
+	bool no_fc;
 };
 
 static inline struct ceph_inode_info *

-- 
2.53.0

