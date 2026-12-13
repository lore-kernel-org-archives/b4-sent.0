From: Ramon Nogueira <ramon@echophase.com>
Date: Sun, 13 Dec 2026 07:04:04 -0500
Subject: [PATCH v5 1/3] fs/dax: downgrade PMD entry on PTE CoW write fault
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-dax-shared-read-v2-v5-1-07b735608522@echophase.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797163444; l=12178;
 i=ramon@echophase.com; s=20261211; h=from:subject:message-id;
 bh=kiDizaBr2hpBN6TXfqRf7Flzq46fuqY5+fjHSS6wQCQ=;
 b=QfRXAs2EbKSrAa5HDklcNKDl4ldit1oq0MQ28knt0WfPOE+ul2yvHBappgLWMh/vGDHwEqebR
 RNrjRE/QAP9CM0b7n4hD8Zb9IPdv0Gfy9EwfHCjfRthIlEq1i1JpYkj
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
  read faults stop replacing existing entries (later in this series), any
  read of another page in the PMD fails with VM_FAULT_SIGBUS because
  dax_fault_iter() increments the wrong folio's refcount and
  vmf_insert_page_mkwrite() rejects the unreferenced target page.

Note that the shared read-fault variant of the same PMD-to-PTE overwrite,
introduced by commit c6f0b395b211 ("fsdax,xfs: set the shared flag when
file extent is shared"), remains until shared read faults stop replacing
existing entries later in this series.

Add dax_downgrade_pmd_entry() and call it from dax_fault_iter() before
dax_insert_entry() when a PTE CoW write fault encounters a real PMD
entry:

- Hold dax_read_lock() and verify dax_alive(dax_dev) across the
  downgrade's unmap, flush (if marked PAGECACHE_TAG_DIRTY or
  PAGECACHE_TAG_TOWRITE), and dax_disassociate_entry() calls, serializing
  the downgrade itself against concurrent kill_dax() and memunmap_pages().
- Split the locked PMD entry in place down to order-0 using
  xas_try_split() + xas_try_split_min_order(), keeping every split slot
  locked with the original DAX_PMD entry until the shift-0 leaf slot for
  xas->xa_index exists. xas_try_split() is used rather than
  xas_split_alloc()/xas_split() because xas_split_alloc() cannot split
  orders >= 2 * XA_CHUNK_SHIFT (such as arm64 64K-page PMDs of order 13
  when XA_CHUNK_SHIFT is 6) and allocates leaf nodes for all chunks in
  the PMD range rather than only the path to xas->xa_index.
  If GFP_NOWAIT allocation hits -ENOMEM, all indices in the PMD range
  remain locked while xas_nomem() allocates a node; on fatal OOM,
  xas_store() restores the original order-PMD_ORDER locked entry with
  zero allocations.
- Under the final i_pages lock section, disassociate the old PMD folio,
  install a locked order-0 DAX_EMPTY entry at xas->xa_index, clear all
  other split slots in the PMD range, update mapping->nrpages, and wake
  all PMD waiters.

Doing the split in place avoids aborting a live CoW iomap on the normal
or allocation-retry path (fatal OOM or a dead DAX device still fails the
fault like every other dax_fault_iter() error), and avoids dropping
i_pages.xa_lock with the PMD range empty (which would let waiting PMD
faults re-install a PMD and livelock).

Note for stable backports: this patch uses xas_try_split() (introduced
in v6.15) and needs adjustments for <= 6.14.

Fixes: e5d6df73302c ("fsdax: replace mmap entry in case of CoW")
Cc: <stable@vger.kernel.org> # see patch description, needs adjustments for <= 6.14
Reported-by: Alison Schofield <alison.schofield@intel.com>
Closes: https://lore.kernel.org/all/axyBOB8STos-bqxS@aschofie-mobl2.lan/
Signed-off-by: Ramon Nogueira <ramon@echophase.com>
---
Changes in v5:
- No code changes since v4; update patch-ordering references in the
  commit message now that the CoW fault-failure rollback patch sits
  between this patch and the shared read-fault patch.
- Evaluated Sashiko's v4 suggestion to guard unmap_mapping_pages() in
  dax_insert_entry() with !dax_is_empty_entry(entry), but kept it
  unconditional: invalidate_inode_pages2_range() during CoW write(2)
  removes DAX entries before unmapping page tables, so a concurrent
  write fault can observe DAX_EMPTY while a read-only PTE to the old
  shared block is still present. Skipping the unmap causes
  insert_page_into_pte_locked() to hit WARN_ON_ONCE(!is_zero_pfn()) and
  fail with VM_FAULT_SIGBUS.

Changes in v4:
- Replace the v3 cancel-and-restart downgrade with an in-place
  xas_try_split() split under the entry lock, preserving the entry lock
  across -ENOMEM retries and rolling back atomically on fatal OOM.
- Hold dax_read_lock() and check dax_alive(dax_dev) across unmap, flush,
  and dax_disassociate_entry().
---
 fs/dax.c | 152 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++---
 1 file changed, 146 insertions(+), 6 deletions(-)

diff --git a/fs/dax.c b/fs/dax.c
index 9d161d7ef3ef..954828311376 100644
--- a/fs/dax.c
+++ b/fs/dax.c
@@ -675,7 +675,9 @@ void dax_unlock_mapping_entry(struct address_space *mapping, pgoff_t index,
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
@@ -771,6 +773,135 @@ static void *grab_mapping_entry(struct xa_state *xas,
 	return xa_mk_internal(VM_FAULT_FALLBACK);
 }
 
+/*
+ * Downgrade an existing locked real PMD entry to a locked order-0 DAX_EMPTY
+ * entry at xas->xa_index before inserting a PTE CoW entry, so xas_store()
+ * does not overwrite a multi-index PMD entry with an order-0 entry while
+ * leaving sibling slots and mapping->nrpages stale.  grab_mapping_entry(xas,
+ * mapping, 0) already downgrades zero and empty PMD entries, so *@entryp
+ * always refers to a real PFN.
+ *
+ * Split the entry in place with xas_try_split() while keeping all split
+ * slots locked with the original DAX_PMD entry until the shift-0 leaf slot
+ * for xas->xa_index exists.  That way neither an -ENOMEM retry in
+ * xas_nomem() nor fatal OOM ever drops the entry lock while a CoW iomap is
+ * active, and the order-0 DAX_EMPTY entry is installed under the same
+ * i_pages lock section that wakes PMD waiters so concurrent PMD faults hit
+ * dax_is_conflict() instead of livelocking.
+ *
+ * On success, updates *@entryp to the locked order-0 DAX_EMPTY entry and
+ * returns 0.  On failure (-ENOMEM or -ENXIO), leaves *@entryp as the
+ * original locked PMD entry.
+ */
+static int dax_downgrade_pmd_entry(struct xa_state *xas,
+				   struct address_space *mapping,
+				   struct dax_device *dax_dev, void **entryp)
+{
+	void *entry = *entryp;
+	void *locked = xa_mk_value(xa_to_value(entry) | DAX_LOCKED);
+	unsigned long index = xas->xa_index;
+	unsigned long pmd_start = index & ~PG_PMD_COLOUR;
+	unsigned long pmd_end = index | PG_PMD_COLOUR;
+	gfp_t gfp = mapping_gfp_mask(mapping) & ~__GFP_HIGHMEM;
+	XA_STATE(split_xas, &mapping->i_pages, index);
+	XA_STATE(clear_xas, &mapping->i_pages, pmd_start);
+	void *new_entry, *tmp;
+	int id;
+
+	id = dax_read_lock();
+	if (!dax_alive(dax_dev)) {
+		dax_read_unlock(id);
+		return -ENXIO;
+	}
+
+	unmap_mapping_pages(mapping, pmd_start, PG_PMD_NR, false);
+
+	xas_reset(xas);
+	xas_lock_irq(xas);
+	xas_load(xas);	/* Walk the xa_state */
+	if (xas_get_mark(xas, PAGECACHE_TAG_DIRTY) ||
+	    xas_get_mark(xas, PAGECACHE_TAG_TOWRITE)) {
+		xas_unlock_irq(xas);
+		dax_flush(dax_dev,
+			  page_address(pfn_to_page(dax_to_pfn(entry))),
+			  PMD_SIZE);
+		xas_reset(xas);
+		xas_lock_irq(xas);
+		xas_load(xas);	/* Walk the xa_state */
+		xas_clear_mark(xas, PAGECACHE_TAG_DIRTY);
+		xas_clear_mark(xas, PAGECACHE_TAG_TOWRITE);
+	}
+
+	for (;;) {
+		unsigned int cur_order;
+
+		xas_set_order(&split_xas, index, 0);
+		xas_load(&split_xas);
+		cur_order = xas_get_order(&split_xas);
+
+		while (cur_order > 0) {
+			unsigned int split_order =
+				xas_try_split_min_order(cur_order);
+
+			xas_set_order(&split_xas, index, split_order);
+			xas_try_split(&split_xas, locked, cur_order);
+			if (xas_error(&split_xas))
+				break;
+			cur_order = split_order;
+		}
+
+		if (!xas_error(&split_xas))
+			break;
+
+		xas_unlock_irq(xas);
+		if (!xas_nomem(&split_xas, gfp)) {
+			int err = xas_error(&split_xas);
+
+			/*
+			 * Fatal OOM: restore the original locked PMD entry
+			 * (requires no allocations; frees any split subnodes).
+			 */
+			WARN_ON_ONCE(err != -ENOMEM);
+			xas_set_order(&split_xas, pmd_start, PMD_ORDER);
+			xas_lock_irq(xas);
+			xas_store(&split_xas, locked);
+			WARN_ON_ONCE(xas_error(&split_xas));
+			xas_unlock_irq(xas);
+			xas_reset(xas);
+			dax_read_unlock(id);
+			return err;
+		}
+		xas_lock_irq(xas);
+	}
+
+	/*
+	 * index now sits in a shift-0 leaf slot, so installing DAX_EMPTY and
+	 * clearing the remaining split slots in [pmd_start, pmd_end] cannot
+	 * allocate or fail.
+	 */
+	dax_disassociate_entry(entry, mapping, false);
+
+	new_entry = dax_make_entry(0, DAX_EMPTY);
+	xas_reset(xas);
+	dax_lock_entry(xas, new_entry);
+
+	xas_for_each(&clear_xas, tmp, pmd_end) {
+		if (clear_xas.xa_index == index)
+			continue;
+		xas_store(&clear_xas, NULL);
+	}
+
+	mapping->nrpages -= PG_PMD_NR - 1;
+	dax_wake_entry(xas, entry, WAKE_ALL);
+	xas_unlock_irq(xas);
+	xas_destroy(&split_xas);
+	xas_reset(xas);
+	dax_read_unlock(id);
+
+	*entryp = new_entry;
+	return 0;
+}
+
 /**
  * dax_layout_busy_page_range - find first pinned page in @mapping
  * @mapping: address space to scan for a pinned page
@@ -1063,11 +1194,11 @@ static bool dax_fault_is_synchronous(const struct iomap_iter *iter,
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
@@ -1868,6 +1999,15 @@ static vm_fault_t dax_fault_iter(struct vm_fault *vmf,
 	if (err)
 		return pmd ? VM_FAULT_FALLBACK : dax_fault_return(err);
 
+	if (!pmd && write && (iomap->flags & IOMAP_F_SHARED) &&
+	    dax_is_pmd_entry(*entry)) {
+		err = dax_downgrade_pmd_entry(xas,
+					      vmf->vma->vm_file->f_mapping,
+					      iomap->dax_dev, entry);
+		if (err)
+			return dax_fault_return(err);
+	}
+
 	*entry = dax_insert_entry(xas, vmf, iter, *entry, pfn, entry_flags);
 
 	if (write && iomap->flags & IOMAP_F_SHARED) {

-- 
Git-157)

