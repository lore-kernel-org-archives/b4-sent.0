From: Kairui Song <kasong@tencent.com>
Date: Wed, 09 Dec 2026 03:25:22 +0800
Subject: [PATCH RFC 5/9] mm/workingset: hand the eviction objcg to the
 shadow container
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-objcg-map-v1-5-a896dc7ca970@tencent.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=12990;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=1zmBRlNoORq0tbORT3i909UdlTKuY3gQiZPCNp2JN1w=;
 b=lgSa/14aBC9+Bbl7Rqqz5Q7DBFKzABjaBIbtk4fRKhn5XqsEyo/2+QWHqQ4Nva+qh6BI0jNdY
 fouSbZeLtiEDzBsHNz82pwzkTP80047zWnWaK/dsxJyvcSFsFGSGAVC
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In preparation for dropping memcg and node IDs from shadow entries, wrap
the shadow value and its eviction obj_cgroup in struct workingset_shadow.

workingset_eviction() fills the caller's struct workingset_shadow with
the shadow value and a pinned objcg from lruvec_tryget_objcg() (the
reclaiming target_memcg's lruvec on classic LRU, or the folio's own
lruvec on MGLRU). If pinning fails while memcg is enabled (dying cgroup),
it leaves the shadow empty rather than planting an unattributable one.

page_cache_delete() records the eviction objcg right after xas_store()
via xas_set_objcg() using the parked cursor (which installs an inline
default owner when this is the node's sole value entry, reverting the
slot to NULL on -ENOMEM). workingset_update_node() clears the node's map
via xa_node_clear_objcg() once nr_values drops to 0. Swap shadows are
wired in the next patch.

Shadow values still pack the memcg ID and node ID until a later patch.

Signed-off-by: Kairui Song <kasong@tencent.com>
---
 include/linux/memcontrol.h | 22 +++++++++++++++++++++
 include/linux/pagemap.h    |  4 +++-
 mm/filemap.c               | 21 +++++++++++---------
 mm/internal.h              | 34 ++++++++++++++++++++++++++++++--
 mm/vmscan.c                | 11 ++++++-----
 mm/workingset.c            | 48 +++++++++++++++++++++++++++++++---------------
 6 files changed, 108 insertions(+), 32 deletions(-)

diff --git a/include/linux/memcontrol.h b/include/linux/memcontrol.h
index 65e7a49b24f6..6e5ea678c55e 100644
--- a/include/linux/memcontrol.h
+++ b/include/linux/memcontrol.h
@@ -905,6 +905,23 @@ static inline struct mem_cgroup *lruvec_memcg(const struct lruvec *lruvec)
 	return mz->memcg;
 }
 
+static inline struct obj_cgroup *lruvec_tryget_objcg(const struct lruvec *lruvec)
+{
+	const struct mem_cgroup_per_node *mz;
+	struct obj_cgroup *objcg;
+
+	if (mem_cgroup_disabled())
+		return NULL;
+
+	mz = container_of_const(lruvec, struct mem_cgroup_per_node, lruvec);
+	rcu_read_lock();
+	objcg = rcu_dereference(mz->objcg);
+	if (objcg && !obj_cgroup_tryget(objcg))
+		objcg = NULL;
+	rcu_read_unlock();
+	return objcg;
+}
+
 /**
  * parent_mem_cgroup - find the accounting parent of a memcg
  * @memcg: memcg whose parent to find
@@ -1382,6 +1399,11 @@ static inline struct mem_cgroup *lruvec_memcg(const struct lruvec *lruvec)
 	return NULL;
 }
 
+static inline struct obj_cgroup *lruvec_tryget_objcg(const struct lruvec *lruvec)
+{
+	return NULL;
+}
+
 static inline bool mem_cgroup_online(struct mem_cgroup *memcg)
 {
 	return true;
diff --git a/include/linux/pagemap.h b/include/linux/pagemap.h
index 0363ce1b1e5a..6d790558cb01 100644
--- a/include/linux/pagemap.h
+++ b/include/linux/pagemap.h
@@ -1338,12 +1338,14 @@ size_t fault_in_subpage_writeable(char __user *uaddr, size_t size);
 size_t fault_in_safe_writeable(const char __user *uaddr, size_t size);
 size_t fault_in_readable(const char __user *uaddr, size_t size);
 
+struct workingset_shadow;
+
 int add_to_page_cache_lru(struct page *page, struct address_space *mapping,
 		pgoff_t index, gfp_t gfp);
 int filemap_add_folio(struct address_space *mapping, struct folio *folio,
 		pgoff_t index, gfp_t gfp);
 void filemap_remove_folio(struct folio *folio);
-void __filemap_remove_folio(struct folio *folio, void *shadow);
+void __filemap_remove_folio(struct folio *folio, const struct workingset_shadow *shadow);
 void replace_page_cache_folio(struct folio *old, struct folio *new);
 void delete_from_page_cache_batch(struct address_space *mapping,
 				  struct folio_batch *fbatch);
diff --git a/mm/filemap.c b/mm/filemap.c
index b529d7511cbd..1112b505fe97 100644
--- a/mm/filemap.c
+++ b/mm/filemap.c
@@ -128,22 +128,25 @@
  */
 
 static void page_cache_delete(struct address_space *mapping,
-				   struct folio *folio, void *shadow)
+				   struct folio *folio,
+				   const struct workingset_shadow *shadow)
 {
 	XA_STATE(xas, &mapping->i_pages, folio->index);
-	long nr = 1;
+	void *shadow_val = workingset_shadow_val(shadow);
+	struct obj_cgroup *objcg = workingset_shadow_objcg(shadow);
+	long nr = folio_nr_pages(folio);
 
 	mapping_set_update(&xas, mapping);
-
 	xas_set_order(&xas, folio->index, folio_order(folio));
-	nr = folio_nr_pages(folio);
-
 	VM_BUG_ON_FOLIO(!folio_test_locked(folio), folio);
 
-	xas_store(&xas, shadow);
-	/* If xas_store() didn't clear marks, do it now */
-	if (shadow)
+	xas_store(&xas, shadow_val);
+	if (shadow_val) {
+		/* If xas_store() didn't clear marks, do it now */
 		xas_init_marks(&xas);
+		if (objcg && xas_set_objcg(&xas, objcg, GFP_NOWAIT))
+			xas_store(&xas, NULL);
+	}
 
 	folio->mapping = NULL;
 	/* Leave folio->index set: truncation lookup relies upon it */
@@ -221,7 +224,7 @@ static void filemap_unaccount_folio(struct address_space *mapping,
  * sure the page is locked and that nobody else uses it - or that usage
  * is safe.  The caller must hold the i_pages lock.
  */
-void __filemap_remove_folio(struct folio *folio, void *shadow)
+void __filemap_remove_folio(struct folio *folio, const struct workingset_shadow *shadow)
 {
 	struct address_space *mapping = folio->mapping;
 
diff --git a/mm/internal.h b/mm/internal.h
index 8942e57744a9..375a0b378013 100644
--- a/mm/internal.h
+++ b/mm/internal.h
@@ -29,11 +29,41 @@ int __copy_remote_mm_str(struct mm_struct *mm, unsigned long addr,
 		void *buf, int len, unsigned int gup_flags);
 
 /* mm/workingset.c */
+/*
+ * Shadow value paired with its eviction objcg. workingset_eviction() and
+ * __filemap_add_folio() return a pinned @objcg for workingset_shadow_release(),
+ * while RCU lookups such as swap_cache_get_shadow() borrow @objcg until
+ * rcu_read_unlock().
+ */
+struct workingset_shadow {
+	void *val;
+	struct obj_cgroup *objcg;
+};
+
+static inline void *workingset_shadow_val(const struct workingset_shadow *shadow)
+{
+	return shadow ? shadow->val : NULL;
+}
+
+static inline struct obj_cgroup *workingset_shadow_objcg(const struct workingset_shadow *shadow)
+{
+	return IS_ENABLED(CONFIG_MEMCG) && shadow ? shadow->objcg : NULL;
+}
+
+static inline void workingset_shadow_release(struct workingset_shadow *shadow)
+{
+	if (!shadow)
+		return;
+	obj_cgroup_put(workingset_shadow_objcg(shadow));
+	shadow->val = NULL;
+	shadow->objcg = NULL;
+}
+
 bool workingset_test_recent(void *shadow, bool file, bool *workingset,
 			    bool flush);
 void workingset_age_nonresident(struct lruvec *lruvec, unsigned long nr_pages);
-void *workingset_eviction(struct folio *folio,
-			  struct mem_cgroup *target_memcg);
+void workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg,
+			 struct workingset_shadow *shadow);
 void workingset_refault(struct folio *folio, void *shadow);
 void workingset_activation(struct folio *folio);
 
diff --git a/mm/vmscan.c b/mm/vmscan.c
index 3db55735b862..b72c1f7e3947 100644
--- a/mm/vmscan.c
+++ b/mm/vmscan.c
@@ -642,7 +642,7 @@ static int __remove_mapping(struct address_space *mapping, struct folio *folio,
 			    bool reclaimed, struct mem_cgroup *target_memcg)
 {
 	int refcount;
-	void *shadow = NULL;
+	struct workingset_shadow shadow = {};
 	struct swap_cluster_info *ci;
 
 	BUG_ON(!folio_test_locked(folio));
@@ -693,8 +693,8 @@ static int __remove_mapping(struct address_space *mapping, struct folio *folio,
 		swp_entry_t swap = folio->swap;
 
 		if (reclaimed && !mapping_exiting(mapping))
-			shadow = workingset_eviction(folio, target_memcg);
-		__swap_cache_del_folio(ci, folio, swap, shadow, true);
+			workingset_eviction(folio, target_memcg, &shadow);
+		__swap_cache_del_folio(ci, folio, swap, shadow.val, true);
 		swap_cluster_unlock_irq(ci);
 	} else {
 		void (*free_folio)(struct folio *);
@@ -718,8 +718,8 @@ static int __remove_mapping(struct address_space *mapping, struct folio *folio,
 		 */
 		if (reclaimed && folio_is_file_lru(folio) &&
 		    !mapping_exiting(mapping) && !dax_mapping(mapping))
-			shadow = workingset_eviction(folio, target_memcg);
-		__filemap_remove_folio(folio, shadow);
+			workingset_eviction(folio, target_memcg, &shadow);
+		__filemap_remove_folio(folio, &shadow);
 		xa_unlock_irq(&mapping->i_pages);
 		if (mapping_shrinkable(mapping))
 			inode_lru_list_add(mapping->host);
@@ -729,6 +729,7 @@ static int __remove_mapping(struct address_space *mapping, struct folio *folio,
 			free_folio(folio);
 	}
 
+	workingset_shadow_release(&shadow);
 	return 1;
 
 cannot_free:
diff --git a/mm/workingset.c b/mm/workingset.c
index 79cfaefad772..c6f62c1b1341 100644
--- a/mm/workingset.c
+++ b/mm/workingset.c
@@ -238,7 +238,8 @@ static void unpack_shadow(void *shadow, int *memcgidp, pg_data_t **pgdat,
 
 #ifdef CONFIG_LRU_GEN
 
-static void *lru_gen_eviction(struct folio *folio)
+static void lru_gen_eviction(struct folio *folio,
+			     struct workingset_shadow *shadow)
 {
 	int hist;
 	unsigned long token;
@@ -251,6 +252,7 @@ static void *lru_gen_eviction(struct folio *folio)
 	int tier = lru_tier_from_refs(refs);
 	struct mem_cgroup *memcg;
 	struct pglist_data *pgdat = folio_pgdat(folio);
+	struct obj_cgroup *objcg;
 	unsigned short memcg_id;
 
 	BUILD_BUG_ON(LRU_GEN_WIDTH + LRU_REFS_BITS >
@@ -259,6 +261,11 @@ static void *lru_gen_eviction(struct folio *folio)
 	rcu_read_lock();
 	memcg = folio_memcg(folio);
 	lruvec = mem_cgroup_lruvec(memcg, pgdat);
+	objcg = lruvec_tryget_objcg(lruvec);
+	if (!mem_cgroup_disabled() && !objcg) {
+		rcu_read_unlock();
+		return;
+	}
 	lrugen = &lruvec->lrugen;
 	min_seq = READ_ONCE(lrugen->min_seq[type]);
 	token = (min_seq << LRU_REFS_BITS) | refs >> 1;
@@ -268,7 +275,8 @@ static void *lru_gen_eviction(struct folio *folio)
 	memcg_id = mem_cgroup_private_id(memcg);
 	rcu_read_unlock();
 
-	return pack_shadow(memcg_id, pgdat, token, refs & 1, type);
+	shadow->val = pack_shadow(memcg_id, pgdat, token, refs & 1, type);
+	shadow->objcg = objcg;
 }
 
 /*
@@ -345,10 +353,7 @@ static void lru_gen_refault(struct folio *folio, void *shadow)
 
 #else /* !CONFIG_LRU_GEN */
 
-static void *lru_gen_eviction(struct folio *folio)
-{
-	return NULL;
-}
+static void lru_gen_eviction(struct folio *folio, struct workingset_shadow *shadow) {}
 
 static bool lru_gen_test_recent(void *shadow, struct lruvec **lruvec,
 				unsigned long *token, bool *workingset, bool file)
@@ -392,16 +397,16 @@ void workingset_age_nonresident(struct lruvec *lruvec, unsigned long nr_pages)
 
 /**
  * workingset_eviction - note the eviction of a folio from memory
- * @target_memcg: the cgroup that is causing the reclaim
  * @folio: the folio being evicted
- *
- * Return: a shadow entry to be stored in @folio->mapping->i_pages in place
- * of the evicted @folio so that a later refault can be detected.
+ * @target_memcg: the cgroup that is causing the reclaim
+ * @shadow: zero-initialized output for the shadow entry and pinned objcg
  */
-void *workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg)
+void workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg,
+			 struct workingset_shadow *shadow)
 {
 	struct pglist_data *pgdat = folio_pgdat(folio);
 	int file = folio_is_file_lru(folio);
+	struct obj_cgroup *objcg;
 	unsigned long eviction;
 	struct lruvec *lruvec;
 	int memcgid;
@@ -411,17 +416,23 @@ void *workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg)
 	VM_BUG_ON_FOLIO(folio_ref_count(folio), folio);
 	VM_BUG_ON_FOLIO(!folio_test_locked(folio), folio);
 
-	if (lru_gen_enabled())
-		return lru_gen_eviction(folio);
+	if (lru_gen_enabled()) {
+		lru_gen_eviction(folio, shadow);
+		return;
+	}
 
 	lruvec = mem_cgroup_lruvec(target_memcg, pgdat);
+	objcg = lruvec_tryget_objcg(lruvec);
+	if (!mem_cgroup_disabled() && !objcg)
+		return;
 	/* XXX: target_memcg can be NULL, go through lruvec */
 	memcgid = mem_cgroup_private_id(lruvec_memcg(lruvec));
 	eviction = atomic_long_read(&lruvec->nonresident_age);
 	eviction >>= bucket_order[file];
 	workingset_age_nonresident(lruvec, folio_nr_pages(folio));
-	return pack_shadow(memcgid, pgdat, eviction,
-			   folio_test_workingset(folio), file);
+	shadow->val = pack_shadow(memcgid, pgdat, eviction,
+				  folio_test_workingset(folio), file);
+	shadow->objcg = objcg;
 }
 
 /**
@@ -644,6 +655,13 @@ void workingset_update_node(struct xa_node *node)
 	 */
 	lockdep_assert_held(&node->array->xa_lock);
 
+	/*
+	 * A node-wide default owner covers unset slots and is not dropped by
+	 * per-slot clears, so tear down the map once no shadows remain.
+	 */
+	if (!node->nr_values)
+		xa_node_clear_objcg(node);
+
 	if (node->count && node->count == node->nr_values) {
 		if (list_empty(&node->private_list)) {
 			list_lru_add_obj(&shadow_nodes, &node->private_list);

-- 
2.56.1

