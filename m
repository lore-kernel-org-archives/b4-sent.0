From: Ramon Nogueira <ramon@echophase.com>
Date: Sun, 13 Dec 2026 07:04:06 -0500
Subject: [PATCH v5 3/3] fs/dax: do not replace existing shared DAX entry on
 read faults
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-dax-shared-read-v2-v5-3-07b735608522@echophase.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797163444; l=6021;
 i=ramon@echophase.com; s=20261211; h=from:subject:message-id;
 bh=anlWQr8UXX8ePs2/vY473UvHtRLhzNhkpg5ooUwmKP0=;
 b=1Snb4mqSin6ivll5z8S704zNLVW2sRxxmRNJGq4R5zmvxsK46g+qELd6j6tL3je1QMcYKIsaB
 apFMDyXO8evD/z0DmQdGE2pxKifv/mlyUoyeqVyBsLvwmei7NJlIqsD
X-Developer-Key: i=ramon@echophase.com; a=ed25519;
 pk=tmzoYO1G402Qps9rZlcG4vaSDp0y0tqBrj+iSsGq93s=
X-Endpoint-Received: by B4 Relay for ramon@echophase.com/20261211 with auth_id=1837
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit c6f0b395b211 ("fsdax,xfs: set the shared flag when file extent is
shared") replaced the write-only cow check in dax_insert_entry() with
shared = iter->iomap.flags & IOMAP_F_SHARED so that
dax_associate_entry() receives shared=true on read faults of shared
extents as well as CoW write faults.

However, unmap_mapping_pages() and XArray entry replacement were also
switched from cow to shared. As a result, whenever a filesystem sets
IOMAP_F_SHARED on DAX read faults (such as XFS on reflinked extents via
xfs_read_iomap_begin()), every read fault on an already-populated entry
zaps all mappings of this file for that range and replaces the XArray
entry with an identical one.

Two processes (or distinct VMAs) reading the same page of a reflinked
DAX file then ping-pong: each read fault unmaps the other VMA's PTE,
causing repeated page faults, XArray entry lock contention, and TLB
shootdowns. Furthermore, a PTE read fault hitting an existing shared PMD
entry unmaps and overwrites the PMD entry with a PTE-flagged entry.

Keep shared for dax_associate_entry(), and restore cow = write && shared
to gate unmap_mapping_pages(), entry replacement of existing real
entries, and PAGECACHE_TAG_TOWRITE. First read faults on empty or zero
entries still enter the insertion branch and pass shared=true to
dax_associate_entry(), while subsequent read faults leave the existing
PTE or PMD entry and other mappings intact.

Note for stable backports: this patch depends on the two preceding
patches ("fs/dax: downgrade PMD entry on PTE CoW write fault" and
"fs/dax: revert CoW entry on fault failure"), because without them
either a 4K CoW write into a PMD-mapped range or a failed CoW write
fault can leave a stale entry in mapping->i_pages, causing subsequent
shared reads to fail with SIGBUS once read faults stop overwriting
existing entries. Do not backport this patch alone to <= 6.14 without
adapted backports of the preceding patches.

Fixes: c6f0b395b211 ("fsdax,xfs: set the shared flag when file extent is shared")
Cc: <stable@vger.kernel.org> # see patch description, needs adjustments for <= 6.14
Signed-off-by: Ramon Nogueira <ramon@echophase.com>
Reviewed-by: Jan Kara <jack@suse.cz>
---
Changes in v5:
- Update stable backport note to reference both preceding patches; no
  functional changes since v2, Jan Kara's Reviewed-by retained.

Changes in v4:
- Update stable tag to note dependency on Patch 1 for <= 6.14 backports;
  no code changes since v3.

Changes in v3:
- Comment wording only since v2 ("on a read fault" -> "on a non-CoW
  fault", per Sashiko review); Jan Kara's Reviewed-by retained.
- Note dependency on Patch 1 for stable backports.
---
 fs/dax.c | 24 +++++++++++++-----------
 1 file changed, 13 insertions(+), 11 deletions(-)

diff --git a/fs/dax.c b/fs/dax.c
index a7c4ab097ede..b83e838b388a 100644
--- a/fs/dax.c
+++ b/fs/dax.c
@@ -1197,8 +1197,8 @@ static bool dax_fault_is_synchronous(const struct iomap_iter *iter,
  * By this point grab_mapping_entry() (and dax_downgrade_pmd_entry() for PTE
  * CoW faults) has ensured that we have a locked entry of the appropriate size
  * so we don't have to worry about downgrading PMDs to PTEs.  If we happen to
- * be trying to insert a PTE and there is a PMD already in the tree, we will
- * skip the insertion and just dirty the PMD as appropriate.
+ * be trying to insert a PTE on a non-CoW fault and there is a PMD already in
+ * the tree, we will skip the insertion and just dirty the PMD as appropriate.
  */
 static void *dax_insert_entry(struct xa_state *xas, struct vm_fault *vmf,
 		const struct iomap_iter *iter, void *entry, unsigned long pfn,
@@ -1209,11 +1209,12 @@ static void *dax_insert_entry(struct xa_state *xas, struct vm_fault *vmf,
 	bool write = iter->flags & IOMAP_WRITE;
 	bool dirty = write && !dax_fault_is_synchronous(iter, vmf->vma);
 	bool shared = iter->iomap.flags & IOMAP_F_SHARED;
+	bool cow = write && shared;
 
 	if (dirty)
 		__mark_inode_dirty(mapping->host, I_DIRTY_PAGES);
 
-	if (shared || (dax_is_zero_entry(entry) && !(flags & DAX_ZERO_PAGE))) {
+	if (cow || (dax_is_zero_entry(entry) && !(flags & DAX_ZERO_PAGE))) {
 		unsigned long index = xas->xa_index;
 		/* we are replacing a zero page with block mapping */
 		if (dax_is_pmd_entry(entry))
@@ -1225,7 +1226,7 @@ static void *dax_insert_entry(struct xa_state *xas, struct vm_fault *vmf,
 
 	xas_reset(xas);
 	xas_lock_irq(xas);
-	if (shared || dax_is_zero_entry(entry) || dax_is_empty_entry(entry)) {
+	if (cow || dax_is_zero_entry(entry) || dax_is_empty_entry(entry)) {
 		void *old;
 
 		dax_disassociate_entry(entry, mapping, false);
@@ -1233,12 +1234,13 @@ static void *dax_insert_entry(struct xa_state *xas, struct vm_fault *vmf,
 					vmf->address, shared);
 
 		/*
-		 * Only swap our new entry into the page cache if the current
-		 * entry is a zero page or an empty entry.  If a normal PTE or
-		 * PMD entry is already in the cache, we leave it alone.  This
-		 * means that if we are trying to insert a PTE and the
-		 * existing entry is a PMD, we will just leave the PMD in the
-		 * tree and dirty it if necessary.
+		 * Only swap our new entry into the page cache on a CoW write
+		 * fault, or if the current entry is a zero page or an empty
+		 * entry.  If a normal PTE or PMD entry is already in the cache
+		 * on a non-CoW fault, we leave it alone.  This means that if
+		 * we are trying to insert a PTE and the existing entry is a
+		 * PMD, we will just leave the PMD in the tree and dirty it if
+		 * necessary.
 		 */
 		old = dax_lock_entry(xas, new_entry);
 		WARN_ON_ONCE(old != xa_mk_value(xa_to_value(entry) |
@@ -1251,7 +1253,7 @@ static void *dax_insert_entry(struct xa_state *xas, struct vm_fault *vmf,
 	if (dirty)
 		xas_set_mark(xas, PAGECACHE_TAG_DIRTY);
 
-	if (write && shared)
+	if (cow)
 		xas_set_mark(xas, PAGECACHE_TAG_TOWRITE);
 
 	xas_unlock_irq(xas);

-- 
Git-157)

