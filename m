From: Xiubo Li <xiubo.li@clyso.com>
Date: Sat, 02 Jan 2027 05:35:32 +0100
Subject: [PATCH v2 1/3] ceph: don't pass a NULL wbc to
 folio_redirty_for_writepage()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-ceph-writeback-fixes-v2-1-1563148144b2@clyso.com>
References: <20270102-ceph-writeback-fixes-v2-0-1563148144b2@clyso.com>
In-Reply-To: <20270102-ceph-writeback-fixes-v2-0-1563148144b2@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864551; l=5415;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=sNep0Wd0n4jpw9lIU5BUG6Aw5Sp+QeabpEMYYYzUiCs=;
 b=dk7CA4zOPu5QATBkMZHutglkz4dlZxzLWflzpJ4C1wJANVINcMvOTfMUqxwsPIxx6en6IEiEU
 l7H+6l2UM5WCVR6WwSwKxhwpPez00pvQYjY+bUDF/Nr6AQaHnwYOkgc
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_find_incompatible() writes a folio dirty in an older snap context
with write_folio_nounlock(folio, NULL).  If allocating the OSD request
fails, or encrypting the folio into a bounce page does, the folio is
redirtied with folio_redirty_for_writepage(wbc, folio), which adds to
wbc->pages_skipped: a NULL pointer dereference in write_begin or
page_mkwrite, with the folio locked.  Only the error path after the
request had been sent used a local writeback_control instead, and that
one was not initialised.

ceph_find_incompatible() is the only caller left, so drop the wbc
argument and use a zeroed local writeback_control for the whole
function.  The error then reaches page_mkwrite(), which fails
an -ENOMEM with VM_FAULT_OOM now, not SIGBUS, so that the fault is
retried after the OOM handling, as with vmf_error() elsewhere.

Tested on a vstart cluster (testing on a KASAN kernel, this patch on
KASAN and release kernels), with a test-only hook that fails the
request allocation once and one that keeps the new cap snap from
queuing the writeback of its dirty folio: dirty a folio, take a
snapshot, pwrite() into the same folio:

  testing          KASAN null-ptr-deref in folio_redirty_for_writepage(),
                   the writer killed with SIGSEGV
  with this patch  pwrite() fails with -ENOMEM, the retry succeeds, the
                   snapshot and the head hold what was written into each

Fixes: 3459bd0c55ed ("ceph: redirty the page for writepage on failure")
Fixes: d55207717ded ("ceph: add encryption support to writepage and writepages")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c | 21 +++++++++------------
 1 file changed, 9 insertions(+), 12 deletions(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index 7ded6c7d5bc8..58f1320f1efa 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -1081,8 +1081,7 @@ static u64 get_writepages_data_length(struct inode *inode,
  * If we get a write error, mark the mapping for error, but still adjust the
  * dirty page accounting (i.e., folio is no longer dirty).
  */
-static int write_folio_nounlock(struct folio *folio,
-		struct writeback_control *wbc)
+static int write_folio_nounlock(struct folio *folio)
 {
 	struct page *page;
 	struct inode *inode = folio->mapping->host;
@@ -1101,6 +1100,8 @@ static int write_folio_nounlock(struct folio *folio,
 	bool caching = ceph_is_cache_enabled(inode);
 	struct page *bounce_page = NULL;
 	u32 alloc_hint_flags = READ_ONCE(fsc->mount_options->alloc_hint_flags);
+	/* the caller has no wbc, which a redirty needs */
+	struct writeback_control wbc = {};
 
 	doutc(cl, "%llx.%llx folio %p idx %lu\n", ceph_vinop(inode), folio,
 	      folio->index);
@@ -1122,7 +1123,7 @@ static int write_folio_nounlock(struct folio *folio,
 		/* we should only noop if called by kswapd */
 		WARN_ON(!(current->flags & PF_MEMALLOC));
 		ceph_put_snap_context(oldest);
-		folio_redirty_for_writepage(wbc, folio);
+		folio_redirty_for_writepage(&wbc, folio);
 		return 0;
 	}
 	ceph_put_snap_context(oldest);
@@ -1169,7 +1170,7 @@ static int write_folio_nounlock(struct folio *folio,
 				    ceph_wbc.truncate_seq,
 				    ceph_wbc.truncate_size, true);
 	if (IS_ERR(req)) {
-		folio_redirty_for_writepage(wbc, folio);
+		folio_redirty_for_writepage(&wbc, folio);
 		if (atomic_long_dec_return(&fsc->writeback_count) <
 				CONGESTION_OFF_THRESH(fsc->mount_options->congestion_kb))
 			fsc->write_congested = false;
@@ -1192,7 +1193,7 @@ static int write_folio_nounlock(struct folio *folio,
 						    CEPH_FSCRYPT_BLOCK_SIZE, 0,
 						    GFP_NOFS);
 		if (IS_ERR(bounce_page)) {
-			folio_redirty_for_writepage(wbc, folio);
+			folio_redirty_for_writepage(&wbc, folio);
 			folio_end_writeback(folio);
 			ceph_osdc_put_request(req);
 			if (atomic_long_dec_return(&fsc->writeback_count) <
@@ -1227,14 +1228,11 @@ static int write_folio_nounlock(struct folio *folio,
 		err = len;
 
 	if (err < 0) {
-		struct writeback_control tmp_wbc;
-		if (!wbc)
-			wbc = &tmp_wbc;
 		if (err == -ERESTARTSYS) {
 			/* killed by SIGKILL */
 			doutc(cl, "%llx.%llx interrupted page %p\n",
 			      ceph_vinop(inode), folio);
-			folio_redirty_for_writepage(wbc, folio);
+			folio_redirty_for_writepage(&wbc, folio);
 			folio_end_writeback(folio);
 			if (atomic_long_dec_return(&fsc->writeback_count) <
 					CONGESTION_OFF_THRESH(fsc->mount_options->congestion_kb))
@@ -1246,7 +1244,6 @@ static int write_folio_nounlock(struct folio *folio,
 		doutc(cl, "%llx.%llx setting mapping error %d %p\n",
 		      ceph_vinop(inode), err, folio);
 		mapping_set_error(&inode->i_data, err);
-		wbc->pages_skipped++;
 	} else {
 		doutc(cl, "%llx.%llx cleaned page %p\n",
 		      ceph_vinop(inode), folio);
@@ -2348,7 +2345,7 @@ ceph_find_incompatible(struct folio *folio)
 		doutc(cl, " %llx.%llx folio %p snapc %p not current, but oldest\n",
 		      ceph_vinop(inode), folio, snapc);
 		if (folio_clear_dirty_for_io(folio)) {
-			int r = write_folio_nounlock(folio, NULL);
+			int r = write_folio_nounlock(folio);
 			if (r < 0)
 				return ERR_PTR(r);
 		}
@@ -3014,7 +3011,7 @@ static vm_fault_t ceph_page_mkwrite(struct vm_fault *vmf)
 		folio_unlock(folio);
 
 		if (IS_ERR(snapc)) {
-			ret = VM_FAULT_SIGBUS;
+			ret = vmf_error(PTR_ERR(snapc));
 			break;
 		}
 

-- 
2.53.0

