From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 11 Dec 2026 07:49:48 +0100
Subject: [PATCH v4 1/6] ceph: drop the folios cached without Fc before
 using the page cache
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-ceph-append-excl-v4-1-33158ce731d2@clyso.com>
References: <20261211-ceph-append-excl-v4-0-33158ce731d2@clyso.com>
In-Reply-To: <20261211-ceph-append-excl-v4-0-33158ce731d2@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Anthony D'Atri <anthony.datri@gmail.com>, Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796971794; l=11345;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=e9pr3V1nsLAqbzXMy/g5PqS+higLkgbln5H/a7xei6w=;
 b=OEyJrQO6NMYPPaDusBfQ0Kn1c9ypq5MnxlFbCmVO/CTZVzAAqz4aFlyftQCig2eIlYSg5OsvM
 977rc9P8oE4D5xqfkCz//EqOXsKW5bo+DUDWiDinHPl/IAIazglyuEK
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Folios can enter the page cache while this client holds neither Fc nor
Fx, so other clients may write the file at the same time: an mmap fault
with Fr only (ceph_filemap_fault() lets filemap_fault() read the folio
and the folios around it), or a read_folio() called directly.  Nothing
drops them later: we do not hold Fc, so no revoke of it invalidates
them when another client writes.

Any later user of the page cache trusts them all the same.  A read
under Fc returns their old data, and a buffered write, under Fc or
under Fx|Fw|Fb without Fc (as an O_APPEND writer gets it for its turn),
updates such a folio in place and writes it back whole, with the old
data over what the other client wrote in between.  Seen with an mmap
reader on one client while two clients took turns appending to the
file: records of the other client came back as zeroes.

Count such fills in a generation (i_nofc_gen), bumped by the read
paths whenever they may cache folios without Fc or Fx, and drop the
page cache of the inode once per generation before trusting it: in a
buffered write, in page_mkwrite and in a read or a fault under Fc.
Dirty folios are not dropped; they hold this client's own writes.
page_mkwrite drops them only while the client holds Fc, Fx or LAZYIO:
without them (the filelock in MIX) every fault counts a new generation,
and dropping the folio it just read would fault it in again for ever.
Such a write was not coherent with the other clients before either.

Tested on a vstart cluster, KASAN and lockdep enabled, two mounts each
appending 3000 records of 64 bytes with O_APPEND while a third thread
on one mount maps the file and touches its last page in a loop
(ceph_filemap_fault() with Fr only), interleaved runs:

  +-------------------------------------+------+----------------------+
  | case                                | runs | records zeroed       |
  +-------------------------------------+------+----------------------+
  | only the readahead refused (no Fc)  | 2    | 22, 7                |
  | this patch                          | 2    | 0                    |
  +-------------------------------------+------+----------------------+

Refusing the readahead of such a fault is not enough, the folio of the
fault itself is still cached.  Those runs did not finish within the
30 min limit; the zeroed records are counted in what they wrote.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c  | 89 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++-
 fs/ceph/file.c  |  7 +++++
 fs/ceph/inode.c |  2 ++
 fs/ceph/super.h |  9 ++++++
 4 files changed, 106 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 66aeb41d0a73..0ec0c4e48dc6 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -744,6 +744,7 @@ static int ceph_init_request(struct netfs_io_request *rreq, struct file *file)
 	struct ceph_file_info *fi = file ? file->private_data : NULL;
 	int got = 0, want = CEPH_CAP_FILE_CACHE;
 	struct ceph_netfs_request_data *priv;
+	struct ceph_rw_context *rw_ctx;
 	int ret = 0;
 
 	/* [DEPRECATED] Use PG_private_2 to mark folio being written to the cache. */
@@ -780,7 +781,8 @@ static int ceph_init_request(struct netfs_io_request *rreq, struct file *file)
 		 * ceph_read_iter() and ceph_filemap_fault() hold caps and
 		 * register an rw context before entering the page cache.
 		 */
-		if (ceph_find_rw_context(fi)) {
+		rw_ctx = ceph_find_rw_context(fi);
+		if (rw_ctx) {
 			rreq->netfs_priv = priv;
 			return 0;
 		}
@@ -830,6 +832,9 @@ static int ceph_init_request(struct netfs_io_request *rreq, struct file *file)
 		}
 	}
 
+	/* see ceph_drop_nofc_folios() */
+	ceph_note_nofc_folios(ceph_inode(inode));
+
 	priv->caps = got;
 	rreq->netfs_priv = priv;
 	rreq->io_streams[0].sreq_max_len = fsc->mount_options->rsize;
@@ -2724,6 +2729,64 @@ static bool ceph_pages_retained_for_lazyio(struct inode *inode)
 /*
  * vm ops
  */
+/* do we hold caps that keep the page cache coherent with other clients? */
+static bool __ceph_page_cache_coherent(struct ceph_inode_info *ci)
+{
+	lockdep_assert_held(&ci->i_ceph_lock);
+
+	return __ceph_caps_issued(ci, NULL) &
+	       (CEPH_CAP_FILE_CACHE | CEPH_CAP_FILE_EXCL |
+		CEPH_CAP_FILE_LAZYIO);
+}
+
+/*
+ * Folios can enter the page cache while this client holds neither Fc nor
+ * Fx, so other clients may write the file: an mmap fault (and the VM's
+ * readahead around it) with Fr only, or a read_folio() called directly.
+ * No revoke of Fc drops them, as there is no Fc to revoke, so they stay
+ * cached while other clients write.  Any later user of the page cache
+ * would trust them: a read under Fc returns them, and a buffered write
+ * (under Fc, or under Fx|Fw|Fb without Fc, as an O_APPEND turn gets it)
+ * updates such a folio and writes it back whole, over the other
+ * clients' data (records appended past the old EOF come back as zeroes).
+ *
+ * So whoever may have cached folios that way bumps i_nofc_gen, and every
+ * buffered write, read under Fc and page_mkwrite under Fc or Fx drops
+ * them first.  Folios cached while this client holds Fc, Fx or LAZYIO
+ * are current and are not counted.  Dirty folios cannot be dropped (ceph
+ * has no launder_folio()); they hold this client's own writes.
+ */
+void ceph_note_nofc_folios(struct ceph_inode_info *ci)
+{
+	spin_lock(&ci->i_ceph_lock);
+	if (!__ceph_page_cache_coherent(ci))
+		ci->i_nofc_gen++;
+	spin_unlock(&ci->i_ceph_lock);
+}
+
+void ceph_drop_nofc_folios(struct inode *inode)
+{
+	struct ceph_inode_info *ci = ceph_inode(inode);
+	u32 gen;
+
+	spin_lock(&ci->i_ceph_lock);
+	gen = ci->i_nofc_gen;
+	if (gen == ci->i_nofc_dropped) {
+		spin_unlock(&ci->i_ceph_lock);
+		return;
+	}
+	spin_unlock(&ci->i_ceph_lock);
+
+	doutc(ceph_inode_to_client(inode), "%llx.%llx gen %u\n",
+	      ceph_vinop(inode), gen);
+	invalidate_inode_pages2(inode->i_mapping);
+
+	spin_lock(&ci->i_ceph_lock);
+	if ((s32)(gen - ci->i_nofc_dropped) > 0)
+		ci->i_nofc_dropped = gen;
+	spin_unlock(&ci->i_ceph_lock);
+}
+
 static vm_fault_t ceph_filemap_fault(struct vm_fault *vmf)
 {
 	struct vm_area_struct *vma = vmf->vma;
@@ -2796,9 +2859,16 @@ static vm_fault_t ceph_filemap_fault(struct vm_fault *vmf)
 	if ((got & (CEPH_CAP_FILE_CACHE | CEPH_CAP_FILE_LAZYIO)) ||
 	    !ceph_has_inline_data(ci)) {
 		CEPH_DEFINE_RW_CONTEXT(rw_ctx, got);
+
+		/* see ceph_drop_nofc_folios() */
+		if (got & CEPH_CAP_FILE_CACHE)
+			ceph_drop_nofc_folios(inode);
+		ceph_note_nofc_folios(ci);
 		ceph_add_rw_context(fi, &rw_ctx);
 		ret = filemap_fault(vmf);
 		ceph_del_rw_context(fi, &rw_ctx);
+		/* again, for a page cache user that looked while it read */
+		ceph_note_nofc_folios(ci);
 		doutc(cl, "%llx.%llx %llu drop cap refs %s ret %x\n",
 		      ceph_vinop(inode), off, ceph_cap_string(got), ret);
 	} else
@@ -2890,6 +2960,7 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 	loff_t size = i_size_read(inode);
 	size_t len;
 	int want, got, err;
+	bool coherent;
 	sigset_t oldset;
 	vm_fault_t ret = VM_FAULT_SIGBUS;
 
@@ -2960,6 +3031,22 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 		goto retry_caps;
 	}
 
+	/*
+	 * The folio may have been faulted in while other clients could
+	 * write; then drop it and let the fault read it again rather than
+	 * dirty it whole.  Only while the page cache is coherent: then
+	 * the fault reads a current folio and counts no new generation.
+	 * Without Fc, Fx or LAZYIO (the filelock in MIX) every fault
+	 * counts one, and dropping its folio here would fault it in
+	 * again for ever.  A mapped write then is not coherent with the
+	 * other clients' writes, as it never was.
+	 */
+	spin_lock(&ci->i_ceph_lock);
+	coherent = __ceph_page_cache_coherent(ci);
+	spin_unlock(&ci->i_ceph_lock);
+	if (coherent)
+		ceph_drop_nofc_folios(inode);
+
 	/* Update time before taking folio lock */
 	file_update_time(vma->vm_file);
 	inode_inc_iversion_raw(inode);
diff --git a/fs/ceph/file.c b/fs/ceph/file.c
index b3e6da844762..94b17adc408b 100644
--- a/fs/ceph/file.c
+++ b/fs/ceph/file.c
@@ -2287,6 +2287,8 @@ static ssize_t ceph_read_iter(struct kiocb *iocb, struct iov_iter *to)
 		      inode, ceph_vinop(inode), iocb->ki_pos, (unsigned)len,
 		      ceph_cap_string(got));
 		ceph_note_read_stride(fi, iocb->ki_pos, len);
+		if (got & CEPH_CAP_FILE_CACHE)
+			ceph_drop_nofc_folios(inode);
 		ceph_add_rw_context(fi, &rw_ctx);
 		ceph_stride_readahead(filp, fi, iocb->ki_pos, len);
 		ret = generic_file_read_iter(iocb, to);
@@ -2423,6 +2425,8 @@ static ssize_t ceph_splice_read(struct file *in, loff_t *ppos,
 	dout("splice_read %p %llx.%llx %llu~%zu got cap refs on %s\n",
 	     inode, ceph_vinop(inode), *ppos, len, ceph_cap_string(got));
 
+	if (got & CEPH_CAP_FILE_CACHE)
+		ceph_drop_nofc_folios(inode);
 	rw_ctx.caps = got;
 	ceph_add_rw_context(fi, &rw_ctx);
 	ret = filemap_splice_read(in, ppos, pipe, len, flags);
@@ -2633,7 +2637,10 @@ static ssize_t ceph_write_iter(struct kiocb *iocb, struct iov_iter *from)
 		 * are pending vmtruncate. So write and vmtruncate
 		 * can not run at the same time
 		 */
+		/* see ceph_drop_nofc_folios() */
+		ceph_drop_nofc_folios(inode);
 		written = generic_perform_write(iocb, from);
+		ceph_note_nofc_folios(ci);
 		ceph_end_io_write(inode);
 	}
 
diff --git a/fs/ceph/inode.c b/fs/ceph/inode.c
index 151879b402c4..e26ab19f3083 100644
--- a/fs/ceph/inode.c
+++ b/fs/ceph/inode.c
@@ -711,6 +711,8 @@ struct inode *ceph_alloc_inode(struct super_block *sb)
 	atomic_set(&ci->i_shared_gen, 1);
 	ci->i_rdcache_gen = 0;
 	ci->i_rdcache_revoking = 0;
+	ci->i_nofc_gen = 0;
+	ci->i_nofc_dropped = 0;
 
 	INIT_LIST_HEAD(&ci->i_unsafe_dirops);
 	INIT_LIST_HEAD(&ci->i_unsafe_iops);
diff --git a/fs/ceph/super.h b/fs/ceph/super.h
index ea6f0af6c86b..0986d5a5ef3e 100644
--- a/fs/ceph/super.h
+++ b/fs/ceph/super.h
@@ -524,6 +524,13 @@ struct ceph_inode_info {
 	atomic_t i_shared_gen;       /* increment each time we get FILE_SHARED */
 	u32 i_rdcache_gen;      /* incremented each time we get FILE_CACHE. */
 	u32 i_rdcache_revoking; /* RDCACHE gen to async invalidate, if any */
+	/*
+	 * i_nofc_gen is bumped each time folios may have entered the page
+	 * cache while this client did not hold Fc; i_nofc_dropped is the
+	 * last such generation whose folios were dropped, see
+	 * ceph_drop_nofc_folios().
+	 */
+	u32 i_nofc_gen, i_nofc_dropped;
 
 	struct list_head i_unsafe_dirops; /* uncommitted mds dir ops */
 	struct list_head i_unsafe_iops;   /* uncommitted mds inode ops */
@@ -1466,6 +1473,8 @@ extern void __ceph_touch_fmode(struct ceph_inode_info *ci,
 extern const struct address_space_operations ceph_aops;
 extern const struct netfs_request_ops ceph_netfs_ops;
 int ceph_mmap_prepare(struct vm_area_desc *desc);
+void ceph_note_nofc_folios(struct ceph_inode_info *ci);
+void ceph_drop_nofc_folios(struct inode *inode);
 extern int ceph_pool_perm_check(struct inode *inode, int need);
 extern void ceph_pool_perm_destroy(struct ceph_mds_client* mdsc);
 int ceph_purge_inode_cap(struct inode *inode, struct ceph_cap *cap, bool *invalidate);

-- 
2.53.0

