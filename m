From: Ramon Nogueira <ramon@echophase.com>
Date: Sun, 13 Dec 2026 07:04:05 -0500
Subject: [PATCH v5 2/3] fs/dax: revert CoW entry on fault failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-dax-shared-read-v2-v5-2-07b735608522@echophase.com>
References: <20261213-dax-shared-read-v2-v5-0-07b735608522@echophase.com>
In-Reply-To: <20261213-dax-shared-read-v2-v5-0-07b735608522@echophase.com>
To: Dan Williams <djbw@kernel.org>, Matthew Wilcox <willy@infradead.org>, 
 Jan Kara <jack@suse.cz>, Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>, 
 Alistair Popple <apopple@nvidia.com>, 
 Ritesh Harjani <ritesh.list@gmail.com>, 
 Goldwyn Rodrigues <rgoldwyn@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: Alison Schofield <alison.schofield@intel.com>, 
 Shiyang Ruan <ruansy.fnst@fujitsu.com>, 
 "Darrick J. Wong" <djwong@kernel.org>, Zi Yan <ziy@nvidia.com>, 
 linux-fsdevel@vger.kernel.org, nvdimm@lists.linux.dev, 
 linux-xfs@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Ramon Nogueira <ramon@echophase.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797163444; l=8403;
 i=ramon@echophase.com; s=20261211; h=from:subject:message-id;
 bh=/ZRdgcFAD4wirOAcTUTWqK8JVJ1UyApW/lBANeo9M7Y=;
 b=leJi3MOuC6EIQw0hNBztn+ycbkywRqha4v2XLfnwUNmXP/YIAlHq7hGnotSRVJvtiLAXC+lJ0
 xSBJAFQXhsIA9K3Dv2mri4TyclAe7fIw5Cxq1nXZXdYZMUsvTn/vERe
X-Developer-Key: i=ramon@echophase.com; a=ed25519;
 pk=tmzoYO1G402Qps9rZlcG4vaSDp0y0tqBrj+iSsGq93s=
X-Endpoint-Received: by B4 Relay for ramon@echophase.com/20261211 with auth_id=1837
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In dax_fault_iter(), dax_insert_entry() installs the newly allocated CoW
PFN into mapping->i_pages (associating its folio and marking it
PAGECACHE_TAG_DIRTY / PAGECACHE_TAG_TOWRITE) before
dax_iomap_copy_around(), dax_fault_synchronous_pfnp(), and
vmf_insert_page_mkwrite() / vmf_insert_folio_pmd() run.

If any of those steps fail on a PTE CoW write fault (for example
dax_iomap_copy_around() returning -EIO, or vmf_insert_page_mkwrite() ->
insert_page() -> get_locked_pte() returning NULL, yielding -ENOMEM /
VM_FAULT_OOM), dax_iomap_pte_fault() skips iomap_iter_advance(), so on
the next iomap_iter() call xfs_dax_write_iomap_end() sees written == 0
and calls xfs_reflink_cancel_cow_range(), freeing the CoW block before
dax_iomap_pte_fault() unlocks the stale CoW entry in mapping->i_pages.

Similarly, in dax_iomap_pmd_fault(), advancing the iterator only checked
ret != VM_FAULT_FALLBACK rather than !(ret & VM_FAULT_ERROR). When
dax_iomap_copy_around() fails with -EIO (VM_FAULT_SIGBUS) or
vmf_insert_folio_pmd() returns VM_FAULT_OOM, dax_iomap_pmd_fault() still
called iomap_iter_advance(&iter, PMD_SIZE), causing
xfs_dax_write_iomap_end() to commit an uncopied or failed CoW PMD extent.

Leaving a freed CoW PFN in mapping->i_pages risks corrupting folio
metadata if the filesystem reallocates the block to another file, and
once shared read faults stop replacing existing entries (in the next
patch), subsequent shared read faults on that offset fail persistently
with VM_FAULT_SIGBUS because dax_fault_iter() increments the stale CoW
folio's refcount while passing the data-fork page to
vmf_insert_page_mkwrite().

Add dax_revert_cow_entry() and call it from dax_fault_iter() whenever a
CoW write fault returns VM_FAULT_ERROR after dax_insert_entry(). If the
replaced pre-insert entry was a real entry marked PAGECACHE_TAG_DIRTY or
PAGECACHE_TAG_TOWRITE (for example under cowextsize preallocation or
always_cow), flush it with dax_flush() under dax_read_lock() (if
dax_alive(dax_dev)) before clearing dirty marks so unflushed stores on
the original block (which remains the file's data after CoW
cancellation) are not lost; clean entries are not flushed so an -EIO
from a poisoned source block does not touch an unmapped direct-map page.
Then under the i_pages lock, disassociate the CoW folio (if
dax_alive(dax_dev)), replace the locked entry in place with a locked
DAX_EMPTY entry of the same order (requiring no allocations), and clear
PAGECACHE_TAG_DIRTY and PAGECACHE_TAG_TOWRITE, leaving mapping->nrpages
balanced and letting the caller's dax_unlock_entry() unlock a clean
empty entry.

Also tighten the advance check in dax_iomap_pmd_fault() to
!(ret & VM_FAULT_ERROR) (which already includes VM_FAULT_FALLBACK),
matching dax_iomap_pte_fault(), and change ret in dax_fault_iter() from
int to vm_fault_t to match its return type and callers.

Note for stable backports: this patch touches iomap_iter_advance()
(introduced in v6.15) and needs adjustments for <= 6.14.

Fixes: e5d6df73302c ("fsdax: replace mmap entry in case of CoW")
Cc: <stable@vger.kernel.org> # see patch description, needs adjustments for <= 6.14
Signed-off-by: Ramon Nogueira <ramon@echophase.com>
---
Changes in v5:
- New patch addressing the failed-CoW-fault stale entry bug reported by
  Sashiko review of v4.
---
 fs/dax.c | 88 +++++++++++++++++++++++++++++++++++++++++++++++++++++++++-------
 1 file changed, 79 insertions(+), 9 deletions(-)

diff --git a/fs/dax.c b/fs/dax.c
index 954828311376..a7c4ab097ede 100644
--- a/fs/dax.c
+++ b/fs/dax.c
@@ -1258,6 +1258,55 @@ static void *dax_insert_entry(struct xa_state *xas, struct vm_fault *vmf,
 	return entry;
 }
 
+/*
+ * Roll back a newly inserted locked CoW entry to a locked DAX_EMPTY entry
+ * of the same order when the fault fails before advancing the iomap
+ * iterator.  Because the filesystem's iomap_end callback may cancel and
+ * free the CoW block when written == 0, leaving the CoW PFN in
+ * mapping->i_pages would expose a freed PFN to subsequent faults,
+ * writeback, or eviction.
+ *
+ * If @dirty_entry is non-NULL, it is the real pre-insert entry that carried
+ * PAGECACHE_TAG_DIRTY or PAGECACHE_TAG_TOWRITE; flush its cache lines before
+ * clearing dirty marks so unflushed stores on the original block (which
+ * remains the file's data after CoW cancellation) are not lost.
+ *
+ * The caller holds the DAX entry lock on *@entryp and still holds the
+ * entry lock (now on the replacement DAX_EMPTY entry) on return, so it
+ * must still call dax_unlock_entry().
+ */
+static void dax_revert_cow_entry(struct xa_state *xas,
+				 struct address_space *mapping,
+				 struct dax_device *dax_dev, void **entryp,
+				 void *dirty_entry)
+{
+	void *entry = *entryp;
+	bool pmd = dax_is_pmd_entry(entry);
+	void *empty = dax_make_entry(0, DAX_EMPTY | (pmd ? DAX_PMD : 0));
+	bool alive;
+	void *old;
+	int id;
+
+	id = dax_read_lock();
+	alive = dax_alive(dax_dev);
+	if (alive && dirty_entry)
+		dax_flush(dax_dev,
+			  page_address(pfn_to_page(dax_to_pfn(dirty_entry))),
+			  pmd ? PMD_SIZE : PAGE_SIZE);
+	xas_reset(xas);
+	xas_lock_irq(xas);
+	if (alive)
+		dax_disassociate_entry(entry, mapping, false);
+	old = dax_lock_entry(xas, empty);
+	WARN_ON_ONCE(old != xa_mk_value(xa_to_value(entry) | DAX_LOCKED));
+	xas_clear_mark(xas, PAGECACHE_TAG_DIRTY);
+	xas_clear_mark(xas, PAGECACHE_TAG_TOWRITE);
+	xas_unlock_irq(xas);
+	dax_read_unlock(id);
+
+	*entryp = empty;
+}
+
 static int dax_writeback_one(struct xa_state *xas, struct dax_device *dax_dev,
 		struct address_space *mapping, void *entry)
 {
@@ -1973,10 +2022,13 @@ static vm_fault_t dax_fault_iter(struct vm_fault *vmf,
 	size_t size = pmd ? PMD_SIZE : PAGE_SIZE;
 	loff_t pos = (loff_t)xas->xa_index << PAGE_SHIFT;
 	bool write = iter->flags & IOMAP_WRITE;
+	bool cow = write && (iomap->flags & IOMAP_F_SHARED);
 	unsigned long entry_flags = pmd ? DAX_PMD : 0;
 	struct folio *folio;
-	int ret, err = 0;
+	vm_fault_t ret;
+	int err = 0;
 	unsigned long pfn;
+	void *dirty_entry = NULL;
 	void *kaddr;
 
 	if (!pmd && vmf->cow_page)
@@ -1999,8 +2051,7 @@ static vm_fault_t dax_fault_iter(struct vm_fault *vmf,
 	if (err)
 		return pmd ? VM_FAULT_FALLBACK : dax_fault_return(err);
 
-	if (!pmd && write && (iomap->flags & IOMAP_F_SHARED) &&
-	    dax_is_pmd_entry(*entry)) {
+	if (!pmd && cow && dax_is_pmd_entry(*entry)) {
 		err = dax_downgrade_pmd_entry(xas,
 					      vmf->vma->vm_file->f_mapping,
 					      iomap->dax_dev, entry);
@@ -2008,17 +2059,31 @@ static vm_fault_t dax_fault_iter(struct vm_fault *vmf,
 			return dax_fault_return(err);
 	}
 
+	if (cow && !dax_is_empty_entry(*entry) && !dax_is_zero_entry(*entry)) {
+		xas_reset(xas);
+		xas_lock_irq(xas);
+		xas_load(xas);	/* Walk the xa_state */
+		if (xas_get_mark(xas, PAGECACHE_TAG_DIRTY) ||
+		    xas_get_mark(xas, PAGECACHE_TAG_TOWRITE))
+			dirty_entry = *entry;
+		xas_unlock_irq(xas);
+	}
+
 	*entry = dax_insert_entry(xas, vmf, iter, *entry, pfn, entry_flags);
 
-	if (write && iomap->flags & IOMAP_F_SHARED) {
+	if (cow) {
 		err = dax_iomap_copy_around(pos, size, size, srcmap, kaddr);
-		if (err)
-			return dax_fault_return(err);
+		if (err) {
+			ret = dax_fault_return(err);
+			goto out;
+		}
 	}
 
 	folio = dax_to_folio(*entry);
-	if (dax_fault_is_synchronous(iter, vmf->vma))
-		return dax_fault_synchronous_pfnp(pfnp, pfn);
+	if (dax_fault_is_synchronous(iter, vmf->vma)) {
+		ret = dax_fault_synchronous_pfnp(pfnp, pfn);
+		goto out;
+	}
 
 	folio_ref_inc(folio);
 	if (pmd)
@@ -2027,6 +2092,11 @@ static vm_fault_t dax_fault_iter(struct vm_fault *vmf,
 		ret = vmf_insert_page_mkwrite(vmf, pfn_to_page(pfn), write);
 	folio_put(folio);
 
+out:
+	if (cow && (ret & VM_FAULT_ERROR))
+		dax_revert_cow_entry(xas, vmf->vma->vm_file->f_mapping,
+				     iomap->dax_dev, entry, dirty_entry);
+
 	return ret;
 }
 
@@ -2203,7 +2273,7 @@ static vm_fault_t dax_iomap_pmd_fault(struct vm_fault *vmf, unsigned long *pfnp,
 			continue; /* actually breaks out of the loop */
 
 		ret = dax_fault_iter(vmf, &iter, pfnp, &xas, &entry, true);
-		if (ret != VM_FAULT_FALLBACK)
+		if (!(ret & VM_FAULT_ERROR))
 			iter.status = iomap_iter_advance(&iter, PMD_SIZE);
 	}
 

-- 
Git-157)

