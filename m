From: Kairui Song <kasong@tencent.com>
Date: Wed, 09 Dec 2026 03:25:21 +0800
Subject: [PATCH RFC 4/9] mm/swap: replace the per-cluster memcg id table
 with objcg_map
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-objcg-map-v1-4-a896dc7ca970@tencent.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=21356;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=fRdp8vbOpZnvv23fvS2qPSu9K2gHdebX7qgwa2MhpUo=;
 b=ZhPfN8qociaqrgD79Dwd9aAUwze8NqtZ+gLqSJ7mCP/04FbFBpBpW3dP59EEpPzTB65eTWu3n
 a9N82ewCB+BC6y3wU6HZnUjmSqo5AssinZUO+Xf0W7/1WxsZLKCHyXf
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each swap cluster currently allocates a 1 KiB array of 16-bit private
memcg IDs alongside its swap table, taking a private-ID reference per
charged slot to allow uncharging after offlining.

Replace it with struct objcg_map owner_map embedded in ci: one 96-byte
chain node per owning cgroup, promoting on a best-effort basis to a
flat pointer array if many cgroups share a cluster. The chain node's objcg
reference keeps the cgroup chargeable after offlining.

Holding an objcg reference instead of a recycled ID means slots of an
offlined cgroup now uncharge and charge swapin to the reparented ancestor.
Shadow entries still carry memcg and node IDs until the following patches.

This does change the OOM / split behavior a little bit, but should be very
unlikely to trigger.

Signed-off-by: Kairui Song <kasong@tencent.com>
---
 include/linux/memcontrol.h |  4 +--
 include/linux/swap.h       |  8 +++---
 mm/memcontrol-v1.c         | 28 +++++++++-----------
 mm/memcontrol.c            | 32 ++++++++++++-----------
 mm/swap.h                  |  6 ++---
 mm/swap_state.c            | 28 +++++++++++---------
 mm/swap_table.h            | 65 +++++++---------------------------------------
 mm/swapfile.c              | 49 ++++++++++++----------------------
 8 files changed, 78 insertions(+), 142 deletions(-)

diff --git a/include/linux/memcontrol.h b/include/linux/memcontrol.h
index 7b5a336f536e..65e7a49b24f6 100644
--- a/include/linux/memcontrol.h
+++ b/include/linux/memcontrol.h
@@ -711,7 +711,7 @@ static inline int mem_cgroup_charge(struct folio *folio, struct mm_struct *mm,
 int mem_cgroup_charge_hugetlb(struct folio *folio, struct mm_struct *mm,
 			      gfp_t gfp);
 
-int mem_cgroup_swapin_charge_folio(struct folio *folio, unsigned short id,
+int mem_cgroup_swapin_charge_folio(struct folio *folio, struct obj_cgroup *objcg,
 				   struct mm_struct *mm, gfp_t gfp);
 
 void __mem_cgroup_uncharge(struct folio *folio);
@@ -1216,7 +1216,7 @@ static inline int mem_cgroup_charge_hugetlb(struct folio *folio,
 }
 
 static inline int mem_cgroup_swapin_charge_folio(struct folio *folio,
-		 unsigned short id, struct mm_struct *mm, gfp_t gfp)
+		 struct obj_cgroup *objcg, struct mm_struct *mm, gfp_t gfp)
 {
 	return 0;
 }
diff --git a/include/linux/swap.h b/include/linux/swap.h
index a3a98dc474c3..1eb893354284 100644
--- a/include/linux/swap.h
+++ b/include/linux/swap.h
@@ -527,12 +527,12 @@ static inline int mem_cgroup_try_charge_swap(struct folio *folio)
 	return __mem_cgroup_try_charge_swap(folio);
 }
 
-extern void __mem_cgroup_uncharge_swap(unsigned short id, unsigned int nr_pages);
-static inline void mem_cgroup_uncharge_swap(unsigned short id, unsigned int nr_pages)
+extern void __mem_cgroup_uncharge_swap(struct obj_cgroup *objcg, unsigned int nr_pages);
+static inline void mem_cgroup_uncharge_swap(struct obj_cgroup *objcg, unsigned int nr_pages)
 {
 	if (mem_cgroup_disabled())
 		return;
-	__mem_cgroup_uncharge_swap(id, nr_pages);
+	__mem_cgroup_uncharge_swap(objcg, nr_pages);
 }
 
 long mem_cgroup_get_folio_swap_margin(const struct folio *folio);
@@ -544,7 +544,7 @@ static inline int mem_cgroup_try_charge_swap(struct folio *folio)
 	return 0;
 }
 
-static inline void mem_cgroup_uncharge_swap(unsigned short id,
+static inline void mem_cgroup_uncharge_swap(struct obj_cgroup *objcg,
 					    unsigned int nr_pages)
 {
 }
diff --git a/mm/memcontrol-v1.c b/mm/memcontrol-v1.c
index b7f286888507..b8c2f01207c6 100644
--- a/mm/memcontrol-v1.c
+++ b/mm/memcontrol-v1.c
@@ -271,7 +271,7 @@ void __memcg1_swapout(struct folio *folio, struct swap_cluster_info *ci)
 	struct mem_cgroup *memcg;
 	struct obj_cgroup *objcg;
 	unsigned int nr_entries;
-	unsigned short private_id;
+	int err;
 
 	VM_WARN_ON_ONCE_FOLIO(!folio_test_swapcache(folio), folio);
 	VM_WARN_ON_ONCE_FOLIO(!folio_test_locked(folio), folio);
@@ -291,27 +291,21 @@ void __memcg1_swapout(struct folio *folio, struct swap_cluster_info *ci)
 
 	rcu_read_lock();
 	memcg = obj_cgroup_memcg(objcg);
-	/*
-	 * In case the memcg owning these pages has been offlined and doesn't
-	 * have an ID allocated to it anymore, charge the closest online
-	 * ancestor for the swap instead and cancel the memory+swap charge
-	 * if the ID refers to the root memcg.
-	 */
 	nr_entries = folio_nr_pages(folio);
-	private_id = mem_cgroup_private_id_get(memcg, nr_entries);
-	mod_memcg_state(memcg, MEMCG_SWAP, nr_entries);
 
-	__swap_cgroup_set(ci, swp_cluster_offset(folio->swap), nr_entries, private_id);
+	err = __swap_cgroup_set(ci, swp_cluster_offset(folio->swap), nr_entries, objcg);
 
 	folio_unqueue_deferred_split(folio);
 	folio->memcg_data = 0;
 
 	if (!obj_cgroup_is_root(objcg)) {
 		page_counter_uncharge(&memcg->memory, nr_entries);
-
-		if (mem_cgroup_private_id_is_root(private_id))
+		/* Drop memsw now if the slot has no cgroup record to uncharge later. */
+		if (unlikely(err))
 			page_counter_uncharge(&memcg->memsw, nr_entries);
 	}
+	if (likely(!err))
+		mod_memcg_state(memcg, MEMCG_SWAP, nr_entries);
 
 	/*
 	 * The caller must hold the swap cluster lock with IRQ off. It is
@@ -340,8 +334,8 @@ void __memcg1_swapout(struct folio *folio, struct swap_cluster_info *ci)
 void memcg1_swapin(struct folio *folio)
 {
 	struct swap_cluster_info *ci;
+	struct obj_cgroup *objcg;
 	unsigned long nr_pages;
-	unsigned short id;
 
 	VM_WARN_ON_ONCE_FOLIO(!folio_test_swapcache(folio), folio);
 	VM_WARN_ON_ONCE_FOLIO(!folio_test_locked(folio), folio);
@@ -367,11 +361,13 @@ void memcg1_swapin(struct folio *folio)
 	 * memory+swap charge, drop the swap entry duplicate.
 	 */
 	nr_pages = folio_nr_pages(folio);
+	rcu_read_lock();
 	ci = swap_cluster_get_and_lock(folio);
-	id = __swap_cgroup_clear(ci, swp_cluster_offset(folio->swap),
-				 nr_pages);
+	objcg = __swap_cgroup_clear(ci, swp_cluster_offset(folio->swap), nr_pages);
 	swap_cluster_unlock(ci);
-	mem_cgroup_uncharge_swap(id, nr_pages);
+	if (objcg)
+		mem_cgroup_uncharge_swap(objcg, nr_pages);
+	rcu_read_unlock();
 }
 #endif
 
diff --git a/mm/memcontrol.c b/mm/memcontrol.c
index b1fe07513e5e..402d8161455c 100644
--- a/mm/memcontrol.c
+++ b/mm/memcontrol.c
@@ -5497,7 +5497,7 @@ int mem_cgroup_charge_hugetlb(struct folio *folio, struct mm_struct *mm,
 /**
  * mem_cgroup_swapin_charge_folio - Charge a newly allocated folio for swapin.
  * @folio: the folio to charge
- * @id: memory cgroup id
+ * @objcg: object cgroup previously charged for the swap slot, or NULL
  * @mm: mm context of the victim
  * @gfp: reclaim mode
  *
@@ -5506,7 +5506,7 @@ int mem_cgroup_charge_hugetlb(struct folio *folio, struct mm_struct *mm,
  *
  * Returns 0 on success. Otherwise, an error code is returned.
  */
-int mem_cgroup_swapin_charge_folio(struct folio *folio, unsigned short id,
+int mem_cgroup_swapin_charge_folio(struct folio *folio, struct obj_cgroup *objcg,
 				   struct mm_struct *mm, gfp_t gfp)
 {
 	struct mem_cgroup *memcg;
@@ -5516,7 +5516,7 @@ int mem_cgroup_swapin_charge_folio(struct folio *folio, unsigned short id,
 		return 0;
 
 	rcu_read_lock();
-	memcg = mem_cgroup_from_private_id(id);
+	memcg = obj_cgroup_memcg(objcg);
 	if (!memcg || !css_tryget_online(&memcg->css))
 		memcg = get_mem_cgroup_from_mm(mm);
 	rcu_read_unlock();
@@ -6070,7 +6070,7 @@ int __mem_cgroup_try_charge_swap(struct folio *folio)
 	struct page_counter *counter;
 	struct mem_cgroup *memcg;
 	struct obj_cgroup *objcg;
-	unsigned short private_id;
+	int err;
 
 	if (do_memsw_account())
 		return 0;
@@ -6087,47 +6087,49 @@ int __mem_cgroup_try_charge_swap(struct folio *folio)
 			return 0;
 		}
 
-		private_id = mem_cgroup_private_id_get(memcg, nr_pages);
-
-		if (!mem_cgroup_private_id_is_root(private_id) &&
+		if (!obj_cgroup_is_root(objcg) &&
 		    !page_counter_try_charge(&memcg->swap, nr_pages, &counter)) {
 			memcg_memory_event(memcg, MEMCG_SWAP_MAX);
 			memcg_memory_event(memcg, MEMCG_SWAP_FAIL);
-			mem_cgroup_private_id_put(private_id, nr_pages);
 			return -ENOMEM;
 		}
 		mod_memcg_state(memcg, MEMCG_SWAP, nr_pages);
 	}
 
 	ci = swap_cluster_get_and_lock(folio);
-	__swap_cgroup_set(ci, swp_cluster_offset(folio->swap), nr_pages, private_id);
+	err = __swap_cgroup_set(ci, swp_cluster_offset(folio->swap), nr_pages, objcg);
 	swap_cluster_unlock(ci);
+	if (unlikely(err)) {
+		/* The slot has no cgroup record, undo the charge now. */
+		mem_cgroup_uncharge_swap(objcg, nr_pages);
+		return -ENOMEM;
+	}
 
 	return 0;
 }
 
 /**
  * __mem_cgroup_uncharge_swap - uncharge swap space
- * @id: cgroup id to uncharge
+ * @objcg: the cgroup the swap slots were charged to
  * @nr_pages: the amount of swap space to uncharge
+ *
+ * The caller must either hold a reference on @objcg or be in an RCU read-side
+ * critical section (obj_cgroup itself is freed via kfree_rcu()).
  */
-void __mem_cgroup_uncharge_swap(unsigned short id, unsigned int nr_pages)
+void __mem_cgroup_uncharge_swap(struct obj_cgroup *objcg, unsigned int nr_pages)
 {
-	struct obj_cgroup *objcg;
 	struct mem_cgroup *memcg;
 
 	rcu_read_lock();
-	objcg = obj_cgroup_from_private_id(id);
 	memcg = obj_cgroup_memcg(objcg);
 	if (memcg) {
-		if (!mem_cgroup_private_id_is_root(id)) {
+		if (!obj_cgroup_is_root(objcg)) {
 			if (do_memsw_account())
 				page_counter_uncharge(&memcg->memsw, nr_pages);
 			else
 				page_counter_uncharge(&memcg->swap, nr_pages);
 		}
 		mod_memcg_state(memcg, MEMCG_SWAP, -nr_pages);
-		__mem_cgroup_private_id_put(objcg, id, nr_pages);
 	}
 	rcu_read_unlock();
 }
diff --git a/mm/swap.h b/mm/swap.h
index d488a69c2809..fe290efd78d4 100644
--- a/mm/swap.h
+++ b/mm/swap.h
@@ -5,11 +5,11 @@
 #include <linux/atomic.h> /* for atomic_long_t */
 #include <linux/mm.h> /* for PAGE_SHIFT */
 #include <linux/memcontrol.h> /* for mem_cgroup_swappiness() */
+#include <linux/objcg_map.h>
 #include <linux/swap.h> /* for MAX_SWAPFILES_SHIFT, struct swap_info_struct */
 
 struct mempolicy;
 struct swap_iocb;
-struct swap_memcg_table;
 struct swap_io_ctx;
 
 #if defined(MAX_POSSIBLE_PHYSMEM_BITS)
@@ -58,9 +58,7 @@ struct swap_cluster_info {
 	u8 order;
 	atomic_long_t __rcu *table;	/* Swap table entries, see mm/swap_table.h */
 	unsigned int *extend_table;	/* For large swap count, protected by ci->lock */
-#ifdef CONFIG_MEMCG
-	struct swap_memcg_table *memcg_table;	/* Swap table entries' cgroup record */
-#endif
+	struct objcg_map owner_map;	/* Swap table entries' cgroup record */
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	unsigned long *zero_bitmap;
 #endif
diff --git a/mm/swap_state.c b/mm/swap_state.c
index da65d75ceead..2175edf6873f 100644
--- a/mm/swap_state.c
+++ b/mm/swap_state.c
@@ -159,12 +159,12 @@ void *swap_cache_get_shadow(swp_entry_t entry)
  * @targ_entry: The target swap entry to check, will be rounded down by @nr
  * @nr: Number of slots to check, must be a power of 2
  * @shadowp: Returns the shadow value if one exists in the range
- * @memcg_id: Returns the memory cgroup id, NULL to ignore cgroup check
+ * @objcgp: Returns the charged cgroup, NULL to ignore cgroup check
  *
  * Check if all slots covered by given range have a swap count >= 1.
- * Retrieves the shadow if there is one. If @memcg_id is not NULL, also
- * checks if all slots belong to the same cgroup and return the cgroup
- * private id.
+ * Retrieves the shadow if there is one. If @objcgp is not NULL, also
+ * checks if all slots belong to the same cgroup and returns that objcg
+ * (kept alive by ci->owner_map once the caller installs the locked folio).
  *
  * Context: Caller must lock the cluster.
  * Return: 0 if success, error code if failed.
@@ -172,9 +172,10 @@ void *swap_cache_get_shadow(swp_entry_t entry)
 static int __swap_cache_add_check(struct swap_cluster_info *ci,
 				  swp_entry_t targ_entry,
 				  unsigned long nr, void **shadowp,
-				  unsigned short *memcg_id)
+				  struct obj_cgroup **objcgp)
 {
 	unsigned int ci_off, ci_end;
+	struct obj_cgroup *objcg = NULL;
 	unsigned long old_tb;
 	bool is_zero;
 
@@ -200,11 +201,11 @@ static int __swap_cache_add_check(struct swap_cluster_info *ci,
 		return -ENOENT;
 	if (shadowp)
 		*shadowp = swp_tb_to_shadow(old_tb);
-	if (memcg_id)
-		*memcg_id = __swap_cgroup_get(ci, ci_off);
+	if (objcgp)
+		objcg = objcg_map_get(&ci->owner_map, ci_off);
 
 	if (nr == 1)
-		return 0;
+		goto out;
 
 	is_zero = __swap_table_test_zero(ci, ci_off);
 	ci_off = round_down(ci_off, nr);
@@ -214,10 +215,13 @@ static int __swap_cache_add_check(struct swap_cluster_info *ci,
 		if (unlikely(!swp_tb_is_shadow(old_tb) ||
 			     !__swp_tb_get_count(old_tb) ||
 			     is_zero != __swap_table_test_zero(ci, ci_off) ||
-			     (memcg_id && *memcg_id != __swap_cgroup_get(ci, ci_off))))
+			     (objcgp && objcg != objcg_map_get(&ci->owner_map, ci_off))))
 			return -EBUSY;
 	} while (++ci_off < ci_end);
 
+out:
+	if (objcgp)
+		*objcgp = objcg;
 	return 0;
 }
 
@@ -438,7 +442,7 @@ static struct folio *__swap_cache_alloc(struct swap_cluster_info *ci,
 	swp_entry_t entry;
 	struct folio *folio;
 	void *shadow = NULL;
-	unsigned short memcg_id;
+	struct obj_cgroup *objcg = NULL;
 	unsigned long address, nr_pages = 1UL << order;
 	struct vm_area_struct *vma = vmf ? vmf->vma : NULL;
 
@@ -470,7 +474,7 @@ static struct folio *__swap_cache_alloc(struct swap_cluster_info *ci,
 
 	/* Double check the range is still not in conflict */
 	spin_lock(&ci->lock);
-	err = __swap_cache_add_check(ci, targ_entry, nr_pages, &shadow, &memcg_id);
+	err = __swap_cache_add_check(ci, targ_entry, nr_pages, &shadow, &objcg);
 	if (unlikely(err)) {
 		spin_unlock(&ci->lock);
 		folio_put(folio);
@@ -482,7 +486,7 @@ static struct folio *__swap_cache_alloc(struct swap_cluster_info *ci,
 	__swap_cache_do_add_folio(ci, folio, entry);
 	spin_unlock(&ci->lock);
 
-	if (mem_cgroup_swapin_charge_folio(folio, memcg_id,
+	if (mem_cgroup_swapin_charge_folio(folio, objcg,
 					   vmf ? vmf->vma->vm_mm : NULL, gfp)) {
 		spin_lock(&ci->lock);
 		__swap_cache_do_del_folio(ci, folio, entry, shadow);
diff --git a/mm/swap_table.h b/mm/swap_table.h
index 072625d60d54..76fd7f30d1f5 100644
--- a/mm/swap_table.h
+++ b/mm/swap_table.h
@@ -11,11 +11,6 @@ struct swap_table {
 	atomic_long_t entries[SWAPFILE_CLUSTER];
 };
 
-/* For storing memcg private id */
-struct swap_memcg_table {
-	unsigned short id[SWAPFILE_CLUSTER];
-};
-
 #define SWP_TABLE_USE_PAGE (sizeof(struct swap_table) == PAGE_SIZE)
 
 /*
@@ -45,7 +40,7 @@ struct swap_memcg_table {
  *   part might be all 0 if the working shadow info is absent. In such a case,
  *   we still want to keep the shadow format as a placeholder.
  *
- *   Memcg ID is embedded in SHADOW_VAL.
+ *   The slot's charged owner is recorded in the cluster's owner_map.
  *
  * - PFN: Swap slot is in use, and cached. Memcg info is recorded on the page
  *   struct.
@@ -322,62 +317,20 @@ static inline void __swap_table_clear_zero(struct swap_cluster_info *ci,
 #endif
 }
 
-#ifdef CONFIG_MEMCG
-static inline void __swap_cgroup_set(struct swap_cluster_info *ci,
-		unsigned int ci_off, unsigned long nr, unsigned short id)
+static inline int __swap_cgroup_set(struct swap_cluster_info *ci,
+		unsigned int ci_off, unsigned long nr, struct obj_cgroup *objcg)
 {
 	lockdep_assert_held(&ci->lock);
-	VM_WARN_ON_ONCE(ci_off >= SWAPFILE_CLUSTER);
-	if (WARN_ON_ONCE(!ci->memcg_table))
-		return;
-	do {
-		ci->memcg_table->id[ci_off++] = id;
-	} while (--nr);
+	return objcg_map_set(&ci->owner_map, ci_off, nr, objcg,
+			     SWAPFILE_CLUSTER, GFP_ATOMIC);
 }
 
-static inline unsigned short __swap_cgroup_get(struct swap_cluster_info *ci,
-					       unsigned int ci_off)
+static inline struct obj_cgroup *__swap_cgroup_clear(struct swap_cluster_info *ci,
+						     unsigned int ci_off,
+						     unsigned long nr)
 {
 	lockdep_assert_held(&ci->lock);
-	VM_WARN_ON_ONCE(ci_off >= SWAPFILE_CLUSTER);
-	if (unlikely(!ci->memcg_table))
-		return 0;
-	return ci->memcg_table->id[ci_off];
-}
-
-static inline unsigned short __swap_cgroup_clear(struct swap_cluster_info *ci,
-						 unsigned int ci_off,
-						 unsigned long nr)
-{
-	unsigned short old = __swap_cgroup_get(ci, ci_off);
-
-	if (!old)
-		return 0;
-	do {
-		VM_WARN_ON_ONCE(ci->memcg_table->id[ci_off] != old);
-		ci->memcg_table->id[ci_off++] = 0;
-	} while (--nr);
-
-	return old;
-}
-#else
-static inline void __swap_cgroup_set(struct swap_cluster_info *ci,
-		unsigned int ci_off, unsigned long nr, unsigned short id)
-{
+	return objcg_map_clear(&ci->owner_map, ci_off, nr, SWAPFILE_CLUSTER);
 }
 
-static inline unsigned short __swap_cgroup_get(struct swap_cluster_info *ci,
-					       unsigned int ci_off)
-{
-	return 0;
-}
-
-static inline unsigned short __swap_cgroup_clear(struct swap_cluster_info *ci,
-						 unsigned int ci_off,
-						 unsigned long nr)
-{
-	return 0;
-}
-#endif
-
 #endif
diff --git a/mm/swapfile.c b/mm/swapfile.c
index bad1e45878cc..456a7111c536 100644
--- a/mm/swapfile.c
+++ b/mm/swapfile.c
@@ -431,10 +431,7 @@ static void swap_cluster_free_table(struct swap_cluster_info *ci)
 {
 	struct swap_table *table;
 
-#ifdef CONFIG_MEMCG
-	kfree(ci->memcg_table);
-	ci->memcg_table = NULL;
-#endif
+	objcg_map_destroy(&ci->owner_map, SWAPFILE_CLUSTER);
 
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	kfree(ci->zero_bitmap);
@@ -458,9 +455,6 @@ static int swap_cluster_alloc_table(struct swap_info_struct *si,
 				    gfp_t gfp, bool locked)
 {
 	struct swap_table *table = NULL;
-#ifdef CONFIG_MEMCG
-	struct swap_memcg_table *memcg_table = NULL;
-#endif
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	unsigned long *zero_bitmap = NULL;
 #endif
@@ -477,14 +471,6 @@ static int swap_cluster_alloc_table(struct swap_info_struct *si,
 	if (!table)
 		goto lock;
 
-#ifdef CONFIG_MEMCG
-	if (!mem_cgroup_disabled()) {
-		memcg_table = kzalloc_obj(*ci->memcg_table, gfp);
-		if (!memcg_table)
-			goto lock;
-	}
-#endif
-
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	zero_bitmap = bitmap_zalloc(SWAPFILE_CLUSTER, gfp);
 	if (!zero_bitmap)
@@ -511,10 +497,7 @@ static int swap_cluster_alloc_table(struct swap_info_struct *si,
 
 	/* The cluster must be empty and not on any list during allocation. */
 	VM_WARN_ON_ONCE(!cluster_is_empty(ci));
-#ifdef CONFIG_MEMCG
-	VM_WARN_ON_ONCE(ci->memcg_table);
-	ci->memcg_table = memcg_table;
-#endif
+	VM_WARN_ON_ONCE(!objcg_map_empty(&ci->owner_map));
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	VM_WARN_ON_ONCE(ci->zero_bitmap);
 	ci->zero_bitmap = zero_bitmap;
@@ -528,9 +511,6 @@ static int swap_cluster_alloc_table(struct swap_info_struct *si,
 	return 0;
 
 free:
-#ifdef CONFIG_MEMCG
-	kfree(memcg_table);
-#endif
 #if !SWAP_TABLE_HAS_ZEROFLAG
 	bitmap_free(zero_bitmap);
 #endif
@@ -561,11 +541,12 @@ static void swap_cluster_assert_empty(struct swap_cluster_info *ci,
 			bad_slots++;
 		else
 			WARN_ON_ONCE(!swp_tb_is_null(swp_tb));
-		WARN_ON_ONCE(__swap_cgroup_get(ci, ci_off));
+		WARN_ON_ONCE(objcg_map_get(&ci->owner_map, ci_off));
 	} while (++ci_off < ci_end);
 
 	WARN_ON_ONCE(bad_slots != (swapoff ? ci->count : 0));
 	WARN_ON_ONCE(nr == SWAPFILE_CLUSTER && ci->extend_table);
+	WARN_ON_ONCE(nr == SWAPFILE_CLUSTER && !objcg_map_empty(&ci->owner_map));
 }
 
 /*
@@ -1998,7 +1979,7 @@ void __swap_cluster_free_entries(struct swap_info_struct *si,
 				 unsigned int ci_start, unsigned int nr_pages)
 {
 	unsigned long old_tb;
-	unsigned short batch_id = 0, id_cur;
+	struct obj_cgroup *batch_objcg = NULL, *objcg_cur;
 	unsigned int ci_off = ci_start, ci_end = ci_start + nr_pages;
 	unsigned long ci_head = cluster_offset(si, ci);
 	unsigned int batch_off = ci_off;
@@ -2006,6 +1987,7 @@ void __swap_cluster_free_entries(struct swap_info_struct *si,
 	VM_WARN_ON(ci->count < nr_pages);
 
 	ci->count -= nr_pages;
+	rcu_read_lock();
 	do {
 		old_tb = __swap_table_get(ci, ci_off);
 		/*
@@ -2022,20 +2004,21 @@ void __swap_cluster_free_entries(struct swap_info_struct *si,
 			__swap_table_clear_zero(ci, ci_off);
 
 		/*
-		 * Uncharge swap slots by memcg in batches. Consecutive
-		 * slots with the same cgroup id are uncharged together.
+		 * Uncharge swap slots by memcg in batches. Consecutive slots
+		 * with the same cgroup are uncharged together.
 		 */
-		id_cur = __swap_cgroup_clear(ci, ci_off, 1);
-		if (batch_id != id_cur) {
-			if (batch_id)
-				mem_cgroup_uncharge_swap(batch_id, ci_off - batch_off);
-			batch_id = id_cur;
+		objcg_cur = __swap_cgroup_clear(ci, ci_off, 1);
+		if (batch_objcg != objcg_cur) {
+			if (batch_objcg)
+				mem_cgroup_uncharge_swap(batch_objcg, ci_off - batch_off);
+			batch_objcg = objcg_cur;
 			batch_off = ci_off;
 		}
 	} while (++ci_off < ci_end);
 
-	if (batch_id)
-		mem_cgroup_uncharge_swap(batch_id, ci_off - batch_off);
+	if (batch_objcg)
+		mem_cgroup_uncharge_swap(batch_objcg, ci_off - batch_off);
+	rcu_read_unlock();
 
 	swap_range_free(si, ci_head + ci_start, nr_pages);
 	swap_cluster_assert_empty(ci, ci_start, nr_pages, false);

-- 
2.56.1

