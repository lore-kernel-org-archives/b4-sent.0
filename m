From: Kairui Song <kasong@tencent.com>
Date: Wed, 09 Dec 2026 03:25:23 +0800
Subject: [PATCH RFC 6/9] mm/swap: keep an exception objcg_map for shadow
 eviction cgroups
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-objcg-map-v1-6-a896dc7ca970@tencent.com>
References: <20261209-b4-objcg-map-v1-0-a896dc7ca970@tencent.com>
In-Reply-To: <20261209-b4-objcg-map-v1-0-a896dc7ca970@tencent.com>
To: Johannes Weiner <hannes@cmpxchg.org>, Michal Hocko <mhocko@kernel.org>, 
 Roman Gushchin <roman.gushchin@linux.dev>, 
 Shakeel Butt <shakeel.butt@linux.dev>, Muchun Song <muchun.song@linux.dev>, 
 Harry Yoo <harry@kernel.org>, Andrew Morton <akpm@linux-foundation.org>, 
 Matthew Wilcox <willy@infradead.org>, Chris Li <chrisl@kernel.org>, 
 Kairui Song <kasong@tencent.com>, Kemeng Shi <shikemeng@huaweicloud.com>, 
 Nhat Pham <nphamcs@gmail.com>, Baoquan He <baoquan.he@linux.dev>, 
 Barry Song <baohua@kernel.org>, Youngjun Park <youngjun.park@lge.com>, 
 Jan Kara <jack@suse.cz>, David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Qi Zheng <qi.zheng@linux.dev>, 
 Axel Rasmussen <axelrasmussen@google.com>, Yuanchu Xie <yuanchu@google.com>, 
 Wei Xu <weixugc@google.com>, Baolin Wang <baolin.wang@linux.alibaba.com>
Cc: linux-kernel@vger.kernel.org, cgroups@vger.kernel.org, 
 linux-mm@kvack.org, linux-fsdevel@vger.kernel.org, 
 Michal Hocko <mhocko@suse.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=17282;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=5xW65eQ2Iq/kX8jSKrP7NgrV+6bA9hr0UZ4/8wrtfaw=;
 b=avWUUIHljSjNPaHOH1D7N4J8khAKQRGs5/eFS8vUygMJvcXnd5icmNxS10xDpvegJgUcLa9Vb
 s+/zYhZLY5AB+gd33UG0npPlK307JXOxLA03v3QP/vMdwXYrAqKO26g
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A swap shadow's eviction objcg can differ from the slot's charged owner in
ci->owner_map (e.g. hierarchical reclaim against a parent target_memcg,
or eviction on a different NUMA node).

Add ci->shadow_map (struct objcg_map) to swap_cluster_info to store only
eviction-objcg overrides that differ from ci->owner_map. In the common
case (MGLRU or same-node leaf/root reclaim), shadow_map stays empty at
zero allocation cost.

On allocation failure, the shadow is dropped to an empty placeholder to
avoid misattribution. Consumers start reading shadow.objcg once the IDs
are removed from shadow entries in a later patch.

Signed-off-by: Kairui Song <kasong@tencent.com>
---
 mm/filemap.c    |   5 ++-
 mm/swap.h       |  16 ++++---
 mm/swap_state.c | 128 ++++++++++++++++++++++++++++++++++++--------------------
 mm/swap_table.h |   3 +-
 mm/swapfile.c   |   5 +++
 mm/vmscan.c     |   2 +-
 6 files changed, 104 insertions(+), 55 deletions(-)

diff --git a/mm/filemap.c b/mm/filemap.c
index 1112b505fe97..7c2d4ea1e10f 100644
--- a/mm/filemap.c
+++ b/mm/filemap.c
@@ -4741,6 +4741,7 @@ static void filemap_cachestat(struct address_space *mapping,
 			if (shmem_mapping(mapping)) {
 				/* shmem file - in swap cache */
 				swp_entry_t swp = radix_to_swp_entry(folio);
+				struct workingset_shadow swp_shadow;
 
 				/* swapin error results in poisoned entry */
 				if (!softleaf_is_swap(swp))
@@ -4756,9 +4757,9 @@ static void filemap_cachestat(struct address_space *mapping,
 				 * invalidation, so there might not be
 				 * a shadow in the swapcache (yet).
 				 */
-				shadow = swap_cache_get_shadow(swp);
-				if (!shadow)
+				if (!swap_cache_get_shadow(swp, &swp_shadow))
 					goto resched;
+				shadow = swp_shadow.val;
 			}
 #endif
 			if (workingset_test_recent(shadow, true, &workingset, false))
diff --git a/mm/swap.h b/mm/swap.h
index fe290efd78d4..9c4b91f963c8 100644
--- a/mm/swap.h
+++ b/mm/swap.h
@@ -7,6 +7,7 @@
 #include <linux/memcontrol.h> /* for mem_cgroup_swappiness() */
 #include <linux/objcg_map.h>
 #include <linux/swap.h> /* for MAX_SWAPFILES_SHIFT, struct swap_info_struct */
+#include "internal.h" /* for struct workingset_shadow */
 
 struct mempolicy;
 struct swap_iocb;
@@ -59,6 +60,7 @@ struct swap_cluster_info {
 	atomic_long_t __rcu *table;	/* Swap table entries, see mm/swap_table.h */
 	unsigned int *extend_table;	/* For large swap count, protected by ci->lock */
 	struct objcg_map owner_map;	/* Swap table entries' cgroup record */
+	struct objcg_map shadow_map;	/* Eviction cgroup overrides for shadows */
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	unsigned long *zero_bitmap;
 #endif
@@ -309,7 +311,7 @@ static inline bool folio_matches_swap_entry(const struct folio *folio,
  */
 bool swap_cache_has_folio(swp_entry_t entry);
 struct folio *swap_cache_get_folio(swp_entry_t entry);
-void *swap_cache_get_shadow(swp_entry_t entry);
+bool swap_cache_get_shadow(swp_entry_t entry, struct workingset_shadow *shadow);
 void swap_cache_del_folio(struct folio *folio);
 struct folio *__swap_cache_alloc_folio(swp_entry_t target_entry, gfp_t gfp_mask,
 				       unsigned long orders, struct vm_fault *vmf,
@@ -318,7 +320,8 @@ struct folio *__swap_cache_alloc_folio(swp_entry_t target_entry, gfp_t gfp_mask,
 void __swap_cache_add_folio(struct swap_cluster_info *ci,
 			    struct folio *folio, swp_entry_t entry);
 void __swap_cache_del_folio(struct swap_cluster_info *ci,
-			    struct folio *folio, swp_entry_t entry, void *shadow,
+			    struct folio *folio, swp_entry_t entry,
+			    const struct workingset_shadow *shadow,
 			    bool swapout);
 void __swap_cache_replace_folio(struct swap_cluster_info *ci,
 				struct folio *old, struct folio *new);
@@ -466,9 +469,10 @@ static inline struct folio *swap_cache_get_folio(swp_entry_t entry)
 	return NULL;
 }
 
-static inline void *swap_cache_get_shadow(swp_entry_t entry)
+static inline bool swap_cache_get_shadow(swp_entry_t entry,
+					 struct workingset_shadow *shadow)
 {
-	return NULL;
+	return false;
 }
 
 static inline void swap_cache_del_folio(struct folio *folio)
@@ -476,8 +480,8 @@ static inline void swap_cache_del_folio(struct folio *folio)
 }
 
 static inline void __swap_cache_del_folio(struct swap_cluster_info *ci,
-		struct folio *folio, swp_entry_t entry, void *shadow,
-		bool swapout)
+		struct folio *folio, swp_entry_t entry,
+		const struct workingset_shadow *shadow, bool swapout)
 {
 }
 
diff --git a/mm/swap_state.c b/mm/swap_state.c
index 2175edf6873f..50a4412fe2fd 100644
--- a/mm/swap_state.c
+++ b/mm/swap_state.c
@@ -137,20 +137,31 @@ bool swap_cache_has_folio(swp_entry_t entry)
 /**
  * swap_cache_get_shadow - Looks up a shadow in the swap cache.
  * @entry: swap entry used for the lookup.
+ * @shadow: output filled with the shadow value and borrowed eviction objcg.
  *
- * Context: Caller must ensure @entry is valid and protect the swap device
- * with reference count or locks.
- * Return: Returns either NULL or an XA_VALUE (shadow).
+ * Context: Caller must ensure @entry is valid, protect the swap device
+ * with reference count or locks, and hold rcu_read_lock() (which keeps
+ * the returned shadow's eviction cgroup alive).
+ * Return: true if a shadow was found, false otherwise.
  */
-void *swap_cache_get_shadow(swp_entry_t entry)
+bool swap_cache_get_shadow(swp_entry_t entry, struct workingset_shadow *shadow)
 {
+	struct swap_cluster_info *ci = __swap_entry_to_cluster(entry);
+	unsigned int ci_off = swp_cluster_offset(entry);
 	unsigned long swp_tb;
-
-	swp_tb = swap_table_get(__swap_entry_to_cluster(entry),
-				swp_cluster_offset(entry));
-	if (swp_tb_is_shadow(swp_tb))
-		return swp_tb_to_shadow(swp_tb);
-	return NULL;
+	void *shadow_val;
+
+	RCU_LOCKDEP_WARN(!rcu_read_lock_held(), "swap shadow owner read outside RCU");
+	swp_tb = swap_table_get(ci, ci_off);
+	if (!swp_tb_is_shadow(swp_tb))
+		return false;
+	shadow_val = swp_tb_to_shadow(swp_tb);
+	if (!shadow_val)
+		return false;
+	shadow->val = shadow_val;
+	shadow->objcg = objcg_map_get(&ci->shadow_map, ci_off) ?:
+			objcg_map_get(&ci->owner_map, ci_off);
+	return true;
 }
 
 /**
@@ -158,28 +169,34 @@ void *swap_cache_get_shadow(swp_entry_t entry)
  * @ci: The locked swap cluster
  * @targ_entry: The target swap entry to check, will be rounded down by @nr
  * @nr: Number of slots to check, must be a power of 2
- * @shadowp: Returns the shadow value if one exists in the range
- * @objcgp: Returns the charged cgroup, NULL to ignore cgroup check
+ * @shadowp: Returns the shadow (pinning its eviction cgroup if distinct
+ *           from @objcgp), or NULL
+ * @objcgp: Returns the charged owner, NULL to ignore the check
  *
  * Check if all slots covered by given range have a swap count >= 1.
- * Retrieves the shadow if there is one. If @objcgp is not NULL, also
- * checks if all slots belong to the same cgroup and returns that objcg
- * (kept alive by ci->owner_map once the caller installs the locked folio).
+ * Retrieves the shadow (and its eviction cgroup, if any) from @targ_entry.
+ * If @objcgp is non-NULL, checks that all slots belong to the same charged
+ * cgroup and returns it (kept alive by ci->owner_map once the caller
+ * installs the locked folio). Only a distinct ci->shadow_map override
+ * (cleared in __swap_cache_do_add_folio()) takes an extra objcg reference.
  *
  * Context: Caller must lock the cluster.
  * Return: 0 if success, error code if failed.
  */
 static int __swap_cache_add_check(struct swap_cluster_info *ci,
 				  swp_entry_t targ_entry,
-				  unsigned long nr, void **shadowp,
+				  unsigned long nr,
+				  struct workingset_shadow *shadowp,
 				  struct obj_cgroup **objcgp)
 {
 	unsigned int ci_off, ci_end;
 	struct obj_cgroup *objcg = NULL;
 	unsigned long old_tb;
+	void *shadow_val;
 	bool is_zero;
 
 	lockdep_assert_held(&ci->lock);
+	VM_WARN_ON_ONCE(shadowp && !objcgp);
 
 	/*
 	 * If the target slot is not swapped out or already cached, return
@@ -199,8 +216,7 @@ static int __swap_cache_add_check(struct swap_cluster_info *ci,
 	 */
 	if (!swp_tb_is_shadow(old_tb) || !__swp_tb_get_count(old_tb))
 		return -ENOENT;
-	if (shadowp)
-		*shadowp = swp_tb_to_shadow(old_tb);
+	shadow_val = swp_tb_to_shadow(old_tb);
 	if (objcgp)
 		objcg = objcg_map_get(&ci->owner_map, ci_off);
 
@@ -222,6 +238,16 @@ static int __swap_cache_add_check(struct swap_cluster_info *ci,
 out:
 	if (objcgp)
 		*objcgp = objcg;
+	if (shadowp && shadow_val) {
+		struct obj_cgroup *shadow_objcg;
+
+		shadow_objcg = objcg_map_get(&ci->shadow_map,
+					     swp_cluster_offset(targ_entry));
+		if (shadow_objcg && shadow_objcg != objcg)
+			obj_cgroup_get(shadow_objcg);
+		shadowp->val = shadow_val;
+		shadowp->objcg = shadow_objcg ?: objcg;
+	}
 	return 0;
 }
 
@@ -242,6 +268,7 @@ static void __swap_cache_do_add_folio(struct swap_cluster_info *ci,
 		old_tb = __swap_table_get(ci, ci_off);
 		VM_WARN_ON_ONCE(swp_tb_is_folio(old_tb));
 		__swap_table_set(ci, ci_off, pfn_to_swp_tb(pfn, __swp_tb_get_flags(old_tb)));
+		objcg_map_clear(&ci->shadow_map, ci_off, 1, SWAPFILE_CLUSTER);
 	} while (++ci_off < ci_end);
 
 	folio_ref_add(folio, nr_pages);
@@ -273,15 +300,16 @@ void __swap_cache_add_folio(struct swap_cluster_info *ci,
 	lruvec_stat_mod_folio(folio, NR_SWAPCACHE, nr_pages);
 }
 
-static void __swap_cache_do_del_folio(struct swap_cluster_info *ci,
-				      struct folio *folio,
-				      swp_entry_t entry, void *shadow)
+static void __swap_cache_do_del_folio(struct swap_cluster_info *ci, struct folio *folio,
+				      swp_entry_t entry, const struct workingset_shadow *shadow)
 {
 	unsigned long old_tb;
 	struct swap_info_struct *si;
 	unsigned int ci_start, ci_off, ci_end;
 	bool folio_swapped = false, need_free = false;
 	unsigned long nr_pages = folio_nr_pages(folio);
+	void *shadow_val = workingset_shadow_val(shadow);
+	struct obj_cgroup *objcg = workingset_shadow_objcg(shadow);
 
 	VM_WARN_ON_ONCE(__swap_entry_to_cluster(entry) != ci);
 	VM_WARN_ON_ONCE_FOLIO(!folio_test_locked(folio), folio);
@@ -291,6 +319,14 @@ static void __swap_cache_do_del_folio(struct swap_cluster_info *ci,
 	si = __swap_entry_to_info(entry);
 	ci_start = swp_cluster_offset(entry);
 	ci_end = ci_start + nr_pages;
+
+	/* Record eviction override only when it differs from owner_map. */
+	VM_WARN_ON_ONCE(shadow_val && !objcg && !mem_cgroup_disabled());
+	if (shadow_val && objcg && objcg != objcg_map_get(&ci->owner_map, ci_start) &&
+	    objcg_map_set(&ci->shadow_map, ci_start, nr_pages, objcg,
+			  SWAPFILE_CLUSTER, GFP_ATOMIC))
+		shadow_val = NULL;
+
 	ci_off = ci_start;
 	do {
 		old_tb = __swap_table_get(ci, ci_off);
@@ -300,8 +336,8 @@ static void __swap_cache_do_del_folio(struct swap_cluster_info *ci,
 			folio_swapped = true;
 		else
 			need_free = true;
-		/* If shadow is NULL, we set an empty shadow. */
-		__swap_table_set(ci, ci_off, shadow_to_swp_tb(shadow,
+		/* If shadow_val is NULL, we set an empty shadow. */
+		__swap_table_set(ci, ci_off, shadow_to_swp_tb(shadow_val,
 				 __swp_tb_get_flags(old_tb)));
 	} while (++ci_off < ci_end);
 
@@ -324,7 +360,7 @@ static void __swap_cache_do_del_folio(struct swap_cluster_info *ci,
  * @ci: The locked swap cluster.
  * @folio: The folio.
  * @entry: The first swap entry that the folio corresponds to.
- * @shadow: shadow value to be filled in the swap cache.
+ * @shadow: shadow to be filled in the swap cache, or NULL.
  * @swapout: whether this folio is being reclaimed after swapout.
  *
  * Removes a folio from the swap cache and fills a shadow in place.
@@ -336,7 +372,9 @@ static void __swap_cache_do_del_folio(struct swap_cluster_info *ci,
  * should be disabled.
  */
 void __swap_cache_del_folio(struct swap_cluster_info *ci, struct folio *folio,
-			    swp_entry_t entry, void *shadow, bool swapout)
+			    swp_entry_t entry,
+			    const struct workingset_shadow *shadow,
+			    bool swapout)
 {
 	unsigned long nr_pages = folio_nr_pages(folio);
 
@@ -441,7 +479,7 @@ static struct folio *__swap_cache_alloc(struct swap_cluster_info *ci,
 	int err;
 	swp_entry_t entry;
 	struct folio *folio;
-	void *shadow = NULL;
+	struct workingset_shadow shadow = {};
 	struct obj_cgroup *objcg = NULL;
 	unsigned long address, nr_pages = 1UL << order;
 	struct vm_area_struct *vma = vmf ? vmf->vma : NULL;
@@ -488,35 +526,35 @@ static struct folio *__swap_cache_alloc(struct swap_cluster_info *ci,
 
 	if (mem_cgroup_swapin_charge_folio(folio, objcg,
 					   vmf ? vmf->vma->vm_mm : NULL, gfp)) {
-		spin_lock(&ci->lock);
-		__swap_cache_do_del_folio(ci, folio, entry, shadow);
-		spin_unlock(&ci->lock);
-		folio_unlock(folio);
-		/* nr_pages refs from swap cache, 1 from allocation */
-		folio_put_refs(folio, nr_pages + 1);
 		count_mthp_stat(order, MTHP_STAT_SWPIN_FALLBACK_CHARGE);
-		return ERR_PTR(-ENOMEM);
+		goto err_del;
 	}
 
-	if (order > 1 && folio_memcg_alloc_deferred(folio)) {
-		spin_lock(&ci->lock);
-		__swap_cache_do_del_folio(ci, folio, entry, shadow);
-		spin_unlock(&ci->lock);
-		folio_unlock(folio);
-		/* nr_pages refs from swap cache, 1 from allocation */
-		folio_put_refs(folio, nr_pages + 1);
-		return ERR_PTR(-ENOMEM);
-	}
+	if (order > 1 && folio_memcg_alloc_deferred(folio))
+		goto err_del;
 
+	/* Run before memcg1_swapin() clears ci->owner_map (which pins shadow.objcg). */
+	if (shadow.val)
+		workingset_refault(folio, shadow.val);
 	/* memsw uncharges swap when folio is added to swap cache */
 	memcg1_swapin(folio);
-	if (shadow)
-		workingset_refault(folio, shadow);
 
 	node_stat_mod_folio(folio, NR_FILE_PAGES, nr_pages);
 	lruvec_stat_mod_folio(folio, NR_SWAPCACHE, nr_pages);
-
+out:
+	if (shadow.objcg && shadow.objcg != objcg)
+		obj_cgroup_put(shadow.objcg);
 	return folio;
+
+err_del:
+	spin_lock(&ci->lock);
+	__swap_cache_do_del_folio(ci, folio, entry, &shadow);
+	spin_unlock(&ci->lock);
+	folio_unlock(folio);
+	/* nr_pages refs from swap cache, 1 from allocation */
+	folio_put_refs(folio, nr_pages + 1);
+	folio = ERR_PTR(-ENOMEM);
+	goto out;
 }
 
 /**
diff --git a/mm/swap_table.h b/mm/swap_table.h
index 76fd7f30d1f5..d333a7c2dad0 100644
--- a/mm/swap_table.h
+++ b/mm/swap_table.h
@@ -40,7 +40,8 @@ struct swap_table {
  *   part might be all 0 if the working shadow info is absent. In such a case,
  *   we still want to keep the shadow format as a placeholder.
  *
- *   The slot's charged owner is recorded in the cluster's owner_map.
+ *   The slot's charged owner and the shadow's eviction cgroup are recorded
+ *   in the cluster's owner_map and shadow_map.
  *
  * - PFN: Swap slot is in use, and cached. Memcg info is recorded on the page
  *   struct.
diff --git a/mm/swapfile.c b/mm/swapfile.c
index 456a7111c536..43cee26ecffb 100644
--- a/mm/swapfile.c
+++ b/mm/swapfile.c
@@ -432,6 +432,7 @@ static void swap_cluster_free_table(struct swap_cluster_info *ci)
 	struct swap_table *table;
 
 	objcg_map_destroy(&ci->owner_map, SWAPFILE_CLUSTER);
+	objcg_map_destroy(&ci->shadow_map, SWAPFILE_CLUSTER);
 
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	kfree(ci->zero_bitmap);
@@ -498,6 +499,7 @@ static int swap_cluster_alloc_table(struct swap_info_struct *si,
 	/* The cluster must be empty and not on any list during allocation. */
 	VM_WARN_ON_ONCE(!cluster_is_empty(ci));
 	VM_WARN_ON_ONCE(!objcg_map_empty(&ci->owner_map));
+	VM_WARN_ON_ONCE(!objcg_map_empty(&ci->shadow_map));
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	VM_WARN_ON_ONCE(ci->zero_bitmap);
 	ci->zero_bitmap = zero_bitmap;
@@ -542,11 +544,13 @@ static void swap_cluster_assert_empty(struct swap_cluster_info *ci,
 		else
 			WARN_ON_ONCE(!swp_tb_is_null(swp_tb));
 		WARN_ON_ONCE(objcg_map_get(&ci->owner_map, ci_off));
+		WARN_ON_ONCE(objcg_map_get(&ci->shadow_map, ci_off));
 	} while (++ci_off < ci_end);
 
 	WARN_ON_ONCE(bad_slots != (swapoff ? ci->count : 0));
 	WARN_ON_ONCE(nr == SWAPFILE_CLUSTER && ci->extend_table);
 	WARN_ON_ONCE(nr == SWAPFILE_CLUSTER && !objcg_map_empty(&ci->owner_map));
+	WARN_ON_ONCE(nr == SWAPFILE_CLUSTER && !objcg_map_empty(&ci->shadow_map));
 }
 
 /*
@@ -2002,6 +2006,7 @@ void __swap_cluster_free_entries(struct swap_info_struct *si,
 		__swap_table_set(ci, ci_off, null_to_swp_tb());
 		if (!SWAP_TABLE_HAS_ZEROFLAG)
 			__swap_table_clear_zero(ci, ci_off);
+		objcg_map_clear(&ci->shadow_map, ci_off, 1, SWAPFILE_CLUSTER);
 
 		/*
 		 * Uncharge swap slots by memcg in batches. Consecutive slots
diff --git a/mm/vmscan.c b/mm/vmscan.c
index b72c1f7e3947..85a7ce7c41e8 100644
--- a/mm/vmscan.c
+++ b/mm/vmscan.c
@@ -694,7 +694,7 @@ static int __remove_mapping(struct address_space *mapping, struct folio *folio,
 
 		if (reclaimed && !mapping_exiting(mapping))
 			workingset_eviction(folio, target_memcg, &shadow);
-		__swap_cache_del_folio(ci, folio, swap, shadow.val, true);
+		__swap_cache_del_folio(ci, folio, swap, &shadow, true);
 		swap_cluster_unlock_irq(ci);
 	} else {
 		void (*free_folio)(struct folio *);

-- 
2.56.1

