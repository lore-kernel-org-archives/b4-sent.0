From: Ramon Nogueira <ramon@echophase.com>
Date: Sat, 12 Dec 2026 11:57:48 -0500
Subject: [PATCH v3 1/2] fs/dax: downgrade PMD entry on PTE CoW write fault
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-dax-shared-read-v2-v3-1-16e3fcd7d492@echophase.com>
References: <20261212-dax-shared-read-v2-v3-0-16e3fcd7d492@echophase.com>
In-Reply-To: <20261212-dax-shared-read-v2-v3-0-16e3fcd7d492@echophase.com>
To: Dan Williams <djbw@kernel.org>, Matthew Wilcox <willy@infradead.org>, 
 Jan Kara <jack@suse.cz>, Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>, 
 Alistair Popple <apopple@nvidia.com>, 
 Ritesh Harjani <riteshh@linux.ibm.com>, 
 Goldwyn Rodrigues <rgoldwyn@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: Alison Schofield <alison.schofield@intel.com>, 
 Shiyang Ruan <ruansy.fnst@fujitsu.com>, 
 "Darrick J. Wong" <djwong@kernel.org>, linux-fsdevel@vger.kernel.org, 
 nvdimm@lists.linux.dev, linux-xfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ramon Nogueira <ramon@echophase.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797094668; l=11306;
 i=ramon@echophase.com; s=20261211; h=from:subject:message-id;
 bh=uhw8jHa5GvMGSxXrtgkDKQhPWSsAtWktapPWaRWuyN0=;
 b=KB1/hYAD3hARDEYc4y0wiu0uzSpxG+xt27cHV16hc0epcJBj/uesE+uR8Vm+lOK7Vy9XxxIGA
 kqviNi9Db13CrN2ApV6HD1tCC7+olRTKcYEo2e2LuBpFKPDhlZ0yQxH
X-Developer-Key: i=ramon@echophase.com; a=ed25519;
 pk=tmzoYO1G402Qps9rZlcG4vaSDp0y0tqBrj+iSsGq93s=
X-Endpoint-Received: by B4 Relay for ramon@echophase.com/20261211 with auth_id=1837
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit e5d6df73302c ("fsdax: replace mmap entry in case of CoW") taught
dax_insert_entry() to replace an existing XArray entry on a CoW write
fault. However, grab_mapping_entry(&xas, mapping, 0) only downgrades PMD
zero and empty entries; a real PMD entry (multi-index order PMD_ORDER
spanning PG_PMD_NR indices) is returned intact.

When a PTE CoW write fault hits an existing PMD entry (for example after
dax_iomap_pmd_fault() falls back to PTEs, or through a non-PMD-aligned
VMA), dax_insert_entry() calls dax_lock_entry(xas, new_entry) with an
order-0 xas and an order-0 new_entry without first removing the
multi-index PMD entry via xas_store(xas, NULL). In xas_store(), this
overwrites the canonical slot of the multi-index PMD entry while leaving
its sibling slots pointing at it, so all PG_PMD_NR indices in the PMD
range resolve to the order-0 CoW entry:

- mapping->nrpages remains inflated by PG_PMD_NR - 1, triggering
  BUG_ON(inode->i_data.nrpages) in clear_inode() on eviction/unmount.
- Waiters sleeping on the PMD waitqueue hash key are missed when the
  replaced entry (now lacking DAX_PMD) is unlocked at a non-zero offset.
- Subsequent read faults on other pages in the same PMD range load the
  stale CoW entry via its sibling pointer instead of their own PFN.
  Previously, because dax_insert_entry() replaced entries on shared read
  faults too, reading another page triggered WARN_ON_ONCE(folio_ref_count)
  in dax_folio_put() or SIGBUS depending on the CoW offset. Once shared
  read faults stop replacing existing entries (in the next patch), any
  read of another page in the PMD fails with VM_FAULT_SIGBUS because
  dax_fault_iter() increments the wrong folio's refcount and
  vmf_insert_page_mkwrite() rejects the unreferenced target page.

Note that the shared read-fault variant of the same PMD-to-PTE overwrite,
introduced by commit c6f0b395b211 ("fsdax,xfs: set the shared flag when
file extent is shared"), remains until the following patch.

Fix the PTE CoW write path by factoring the PMD removal sequence from
grab_mapping_entry() into dax_delete_pmd_entry() and adding
dax_downgrade_pmd_entry(). In dax_iomap_pte_fault(), if a write fault
gets a shared iomap (IOMAP_F_SHARED) while holding a locked PMD entry,
end the iomap iteration without advancing so the iomap end callback
(e.g. xfs_dax_write_iomap_end()) cancels the CoW reservation under the
still-locked PMD entry, matching how dax_iomap_pmd_fault() cancels a CoW
iomap on fallback. Then call dax_downgrade_pmd_entry() to unmap the PMD
range, flush via dax_flush() if marked PAGECACHE_TAG_DIRTY or
PAGECACHE_TAG_TOWRITE, remove the multi-index entry, wake all PMD
waiters, and re-acquire a locked order-0 entry via grab_mapping_entry()
(looping if another task installs a PMD in between), then restart the
iomap iteration. Ending the iomap before downgrading ensures the entry
lock is never dropped while a CoW iomap reservation is live.

Fixes: e5d6df73302c ("fsdax: replace mmap entry in case of CoW")
Cc: stable@vger.kernel.org # v6.0+
Reported-by: Alison Schofield <alison.schofield@intel.com>
Closes: https://lore.kernel.org/all/axyBOB8STos-bqxS@aschofie-mobl2.lan/
Signed-off-by: Ramon Nogueira <ramon@echophase.com>
---
 fs/dax.c | 128 ++++++++++++++++++++++++++++++++++++++++++++++++++++-----------
 1 file changed, 106 insertions(+), 22 deletions(-)

diff --git a/fs/dax.c b/fs/dax.c
index 9d161d7ef3ef..caac1b238f5b 100644
--- a/fs/dax.c
+++ b/fs/dax.c
@@ -656,6 +656,20 @@ void dax_unlock_mapping_entry(struct address_space *mapping, pgoff_t index,
 	dax_unlock_entry(&xas, (void *)cookie);
 }
 
+/*
+ * Remove a locked PMD entry from i_pages, wake any waiters, and adjust
+ * mapping->nrpages.  Caller must hold the i_pages lock and the entry lock,
+ * with @xas reset or positioned on @entry.
+ */
+static void dax_delete_pmd_entry(struct xa_state *xas,
+				 struct address_space *mapping, void *entry)
+{
+	dax_disassociate_entry(entry, mapping, false);
+	xas_store(xas, NULL);	/* undo the PMD join */
+	dax_wake_entry(xas, entry, WAKE_ALL);
+	mapping->nrpages -= PG_PMD_NR;
+}
+
 /*
  * Find page cache entry at given index. If it is a DAX entry, return it
  * with the entry locked. If the page cache doesn't contain an entry at
@@ -675,7 +689,9 @@ void dax_unlock_mapping_entry(struct address_space *mapping, pgoff_t index,
  *
  * The exception to this downgrade path is for PMD entries that have
  * real storage backing them.  We will leave these real PMD entries in
- * the tree, and PTE writes will simply dirty the entire PMD entry.
+ * the tree for non-CoW faults, and non-CoW PTE writes will simply dirty
+ * the entire PMD entry.  PTE CoW write faults downgrade real PMD entries
+ * via dax_downgrade_pmd_entry().
  *
  * Note: Unlike filemap_fault() we don't honor FAULT_FLAG_RETRY flags. For
  * persistent memory the benefit is doubtful. We can add that later if we can
@@ -735,10 +751,7 @@ static void *grab_mapping_entry(struct xa_state *xas,
 			xas_lock_irq(xas);
 		}
 
-		dax_disassociate_entry(entry, mapping, false);
-		xas_store(xas, NULL);	/* undo the PMD join */
-		dax_wake_entry(xas, entry, WAKE_ALL);
-		mapping->nrpages -= PG_PMD_NR;
+		dax_delete_pmd_entry(xas, mapping, entry);
 		entry = NULL;
 		xas_set(xas, index);
 	}
@@ -771,6 +784,54 @@ static void *grab_mapping_entry(struct xa_state *xas,
 	return xa_mk_internal(VM_FAULT_FALLBACK);
 }
 
+/*
+ * Downgrade an existing locked real PMD entry to a locked order-0 entry at
+ * xas->xa_index before restarting a PTE CoW fault, so xas_store() does not
+ * overwrite a multi-index PMD entry with an order-0 entry while leaving
+ * sibling slots and mapping->nrpages stale.  grab_mapping_entry(xas, mapping,
+ * 0) already downgrades zero and empty PMD entries, so @entry always refers
+ * to a real PFN.
+ *
+ * Must be called with no iomap active, because this drops the entry lock
+ * before calling grab_mapping_entry() to acquire a locked order-0 entry.
+ *
+ * Returns a locked order-0 entry, or an xa_mk_internal(VM_FAULT_*) error
+ * (in which case no entry is left locked).
+ */
+static void *dax_downgrade_pmd_entry(struct xa_state *xas,
+				     struct address_space *mapping,
+				     struct dax_device *dax_dev, void *entry)
+{
+	unsigned long index = xas->xa_index;
+
+	while (dax_is_pmd_entry(entry)) {
+		unmap_mapping_pages(mapping, index & ~PG_PMD_COLOUR,
+				    PG_PMD_NR, false);
+
+		xas_reset(xas);
+		xas_lock_irq(xas);
+		xas_load(xas);	/* Walk the xa_state */
+		if (xas_get_mark(xas, PAGECACHE_TAG_DIRTY) ||
+		    xas_get_mark(xas, PAGECACHE_TAG_TOWRITE)) {
+			xas_unlock_irq(xas);
+			dax_flush(dax_dev,
+				  page_address(pfn_to_page(dax_to_pfn(entry))),
+				  PMD_SIZE);
+			xas_reset(xas);
+			xas_lock_irq(xas);
+		}
+
+		dax_delete_pmd_entry(xas, mapping, entry);
+		xas_set(xas, index);
+		xas_unlock_irq(xas);
+
+		entry = grab_mapping_entry(xas, mapping, 0);
+		if (xa_is_internal(entry))
+			return entry;
+	}
+	return entry;
+}
+
 /**
  * dax_layout_busy_page_range - find first pinned page in @mapping
  * @mapping: address space to scan for a pinned page
@@ -1063,11 +1124,11 @@ static bool dax_fault_is_synchronous(const struct iomap_iter *iter,
 }
 
 /*
- * By this point grab_mapping_entry() has ensured that we have a locked entry
- * of the appropriate size so we don't have to worry about downgrading PMDs to
- * PTEs.  If we happen to be trying to insert a PTE and there is a PMD
- * already in the tree, we will skip the insertion and just dirty the PMD as
- * appropriate.
+ * By this point grab_mapping_entry() (and dax_downgrade_pmd_entry() for PTE
+ * CoW faults) has ensured that we have a locked entry of the appropriate size
+ * so we don't have to worry about downgrading PMDs to PTEs.  If we happen to
+ * be trying to insert a PTE and there is a PMD already in the tree, we will
+ * skip the insertion and just dirty the PMD as appropriate.
  */
 static void *dax_insert_entry(struct xa_state *xas, struct vm_fault *vmf,
 		const struct iomap_iter *iter, void *entry, unsigned long pfn,
@@ -1895,36 +1956,31 @@ static vm_fault_t dax_iomap_pte_fault(struct vm_fault *vmf, unsigned long *pfnp,
 {
 	struct address_space *mapping = vmf->vma->vm_file->f_mapping;
 	XA_STATE(xas, &mapping->i_pages, vmf->pgoff);
-	struct iomap_iter iter = {
-		.inode		= mapping->host,
-		.pos		= (loff_t)vmf->pgoff << PAGE_SHIFT,
-		.len		= PAGE_SIZE,
-		.flags		= IOMAP_DAX | IOMAP_FAULT,
-	};
+	struct iomap_iter iter;
+	struct dax_device *dax_dev;
+	bool downgrade;
 	vm_fault_t ret = 0;
 	void *entry;
 	int error;
 
-	trace_dax_pte_fault(iter.inode, vmf, ret);
+	trace_dax_pte_fault(mapping->host, vmf, ret);
 	/*
 	 * Check whether offset isn't beyond end of file now. Caller is supposed
 	 * to hold locks serializing us with truncate / punch hole so this is
 	 * a reliable test.
 	 */
-	if (iter.pos >= i_size_read(iter.inode)) {
+	if (((loff_t)vmf->pgoff << PAGE_SHIFT) >= i_size_read(mapping->host)) {
 		ret = VM_FAULT_SIGBUS;
 		goto out;
 	}
 
-	if ((vmf->flags & FAULT_FLAG_WRITE) && !vmf->cow_page)
-		iter.flags |= IOMAP_WRITE;
-
 	entry = grab_mapping_entry(&xas, mapping, 0);
 	if (xa_is_internal(entry)) {
 		ret = xa_to_internal(entry);
 		goto out;
 	}
 
+retry:
 	/*
 	 * It is possible, particularly with mixed reads & writes to private
 	 * mappings, that we have raced with a PMD fault that overlaps with
@@ -1936,12 +1992,31 @@ static vm_fault_t dax_iomap_pte_fault(struct vm_fault *vmf, unsigned long *pfnp,
 		goto unlock_entry;
 	}
 
+	iter = (struct iomap_iter){
+		.inode		= mapping->host,
+		.pos		= (loff_t)vmf->pgoff << PAGE_SHIFT,
+		.len		= PAGE_SIZE,
+		.flags		= IOMAP_DAX | IOMAP_FAULT,
+	};
+	if ((vmf->flags & FAULT_FLAG_WRITE) && !vmf->cow_page)
+		iter.flags |= IOMAP_WRITE;
+
+	dax_dev = NULL;
+	downgrade = false;
 	while ((error = iomap_iter(&iter, next)) > 0) {
 		if (WARN_ON_ONCE(iomap_length(&iter) < PAGE_SIZE)) {
 			iter.status = -EIO;	/* fs corruption? */
 			continue;
 		}
 
+		if ((iter.flags & IOMAP_WRITE) &&
+		    (iter.iomap.flags & IOMAP_F_SHARED) &&
+		    dax_is_pmd_entry(entry)) {
+			dax_dev = iter.iomap.dax_dev;
+			downgrade = true;
+			continue;
+		}
+
 		ret = dax_fault_iter(vmf, &iter, pfnp, &xas, &entry, false);
 		if (ret != VM_FAULT_SIGBUS &&
 		    (iter.iomap.flags & IOMAP_F_NEW)) {
@@ -1954,6 +2029,15 @@ static vm_fault_t dax_iomap_pte_fault(struct vm_fault *vmf, unsigned long *pfnp,
 			iter.status = iomap_iter_advance(&iter, PAGE_SIZE);
 	}
 
+	if (downgrade && !error) {
+		entry = dax_downgrade_pmd_entry(&xas, mapping, dax_dev, entry);
+		if (xa_is_internal(entry)) {
+			ret = xa_to_internal(entry);
+			goto out;
+		}
+		goto retry;
+	}
+
 	if (iomap_errp)
 		*iomap_errp = error;
 	if (!ret && error)
@@ -1962,7 +2046,7 @@ static vm_fault_t dax_iomap_pte_fault(struct vm_fault *vmf, unsigned long *pfnp,
 unlock_entry:
 	dax_unlock_entry(&xas, entry);
 out:
-	trace_dax_pte_fault_done(iter.inode, vmf, ret);
+	trace_dax_pte_fault_done(mapping->host, vmf, ret);
 	return ret;
 }
 

-- 
Git-157)

