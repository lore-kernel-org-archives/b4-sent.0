From: Kairui Song <kasong@tencent.com>
Date: Wed, 09 Dec 2026 03:25:25 +0800
Subject: [PATCH RFC 8/9] mm/workingset: drop the memcg ID and node ID from
 shadow entries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-objcg-map-v1-8-a896dc7ca970@tencent.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=22817;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=K3HSWX1Gj0W81djsm3I7vWn8Sak1cM6SKzDzj/qT5So=;
 b=chsB4pCgR5tctpqselS89DIgDu47XZ6LnU6R7Psj1/6zVqUB86HNmAO/S75XF3WB7tG7G5nzs
 BG/m3RiiSYyCnuh1lWLnwlescttNxGmLPP2Aq+lgYSMCYXjA2hIA9AM
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The xa_node objcg_map and the cluster owner_map/shadow_map now record the
eviction obj_cgroup, so the packed memcg ID and node ID are redundant.
Resolve the lruvec with obj_cgroup_lruvec() and pass struct
workingset_shadow around instead of a bare value.

Reserve one always-set value bit so a packed shadow can never equal
xa_mk_value(0), which the swap table reserves for an empty placeholder.
Timestamps widen to 61 bits (file) and 56 bits (anon) on 64-bit with
memcg enabled, so bucket_order coarsening goes away; without memcg only
NODES_SHIFT is packed.  A shadow stored directly in xa_head has no node to
hold an owner and stays unattributable for now.

Signed-off-by: Kairui Song <kasong@tencent.com>
---
 include/linux/pagemap.h |   2 +-
 mm/filemap.c            |  44 ++++++++----
 mm/internal.h           |  19 ++++-
 mm/swap_state.c         |   2 +-
 mm/swap_table.h         |  12 +++-
 mm/workingset.c         | 188 +++++++++++++++++++++++-------------------------
 6 files changed, 146 insertions(+), 121 deletions(-)

diff --git a/include/linux/pagemap.h b/include/linux/pagemap.h
index 6d790558cb01..a949cb86b03a 100644
--- a/include/linux/pagemap.h
+++ b/include/linux/pagemap.h
@@ -1355,7 +1355,7 @@ loff_t mapping_seek_hole_data(struct address_space *, loff_t start, loff_t end,
 
 /* Must be non-static for BPF error injection */
 int __filemap_add_folio(struct address_space *mapping, struct folio *folio,
-		pgoff_t index, gfp_t gfp, void **shadowp);
+		pgoff_t index, gfp_t gfp, struct workingset_shadow *shadowp);
 
 bool filemap_range_has_writeback(struct address_space *mapping,
 				 loff_t start_byte, loff_t end_byte);
diff --git a/mm/filemap.c b/mm/filemap.c
index 1e12e8f8064a..5cb0b270e330 100644
--- a/mm/filemap.c
+++ b/mm/filemap.c
@@ -851,7 +851,7 @@ void replace_page_cache_folio(struct folio *old, struct folio *new)
 EXPORT_SYMBOL_GPL(replace_page_cache_folio);
 
 noinline int __filemap_add_folio(struct address_space *mapping,
-		struct folio *folio, pgoff_t index, gfp_t gfp, void **shadowp)
+		struct folio *folio, pgoff_t index, gfp_t gfp, struct workingset_shadow *shadowp)
 {
 	XA_STATE_ORDER(xas, &mapping->i_pages, index, folio_order(folio));
 	bool huge;
@@ -876,10 +876,10 @@ noinline int __filemap_add_folio(struct address_space *mapping,
 	for (;;) {
 		int order = -1;
 		void *entry, *old = NULL;
+		struct obj_cgroup *objcg = NULL;
 
 		xas_lock_irq(&xas);
 		xas_for_each_conflict(&xas, entry) {
-			old = entry;
 			if (!xa_is_value(entry)) {
 				xas_set_err(&xas, -EEXIST);
 				goto unlock;
@@ -888,8 +888,12 @@ noinline int __filemap_add_folio(struct address_space *mapping,
 			 * If a larger entry exists,
 			 * it will be the first and only entry iterated.
 			 */
-			if (order == -1)
+			if (!old) {
+				old = entry;
 				order = xas_get_order(&xas);
+				if (shadowp)
+					objcg = xas_get_objcg(&xas);
+			}
 		}
 
 		if (old) {
@@ -913,13 +917,20 @@ noinline int __filemap_add_folio(struct address_space *mapping,
 				}
 				xas_reset(&xas);
 			}
-			if (shadowp)
-				*shadowp = old;
 		}
 
+		/*
+		 * Pin the shadow's objcg before xas_store() clears its map bit
+		 * and potentially drops the last reference.
+		 */
+		if (shadowp && old)
+			workingset_shadow_init(shadowp, old, objcg);
+
 		xas_store(&xas, folio);
-		if (xas_error(&xas))
+		if (xas_error(&xas)) {
+			workingset_shadow_release(shadowp);
 			goto unlock;
+		}
 
 		mapping->nrpages += nr;
 
@@ -959,7 +970,7 @@ ALLOW_ERROR_INJECTION(__filemap_add_folio, ERRNO);
 int filemap_add_folio(struct address_space *mapping, struct folio *folio,
 				pgoff_t index, gfp_t gfp)
 {
-	void *shadow = NULL;
+	struct workingset_shadow shadow = {};
 	int ret;
 	struct mem_cgroup *tmp;
 	bool kernel_file = test_bit(AS_KERNEL_FILE, &mapping->flags);
@@ -988,14 +999,15 @@ int filemap_add_folio(struct address_space *mapping, struct folio *folio,
 		 * get overwritten with something else, is a waste of memory.
 		 */
 		WARN_ON_ONCE(folio_test_active(folio));
-		if (shadow)
-			workingset_refault(folio, shadow);
+		if (shadow.val)
+			workingset_refault(folio, &shadow);
 		folio_add_lru(folio);
 		if (kernel_file)
 			mod_node_page_state(folio_pgdat(folio),
 					    NR_KERNEL_FILE_PAGES,
 					    folio_nr_pages(folio));
 	}
+	workingset_shadow_release(&shadow);
 	return ret;
 }
 EXPORT_SYMBOL_GPL(filemap_add_folio);
@@ -4733,7 +4745,7 @@ static void filemap_cachestat(struct address_space *mapping,
 
 		if (xa_is_value(folio)) {
 			/* page is evicted */
-			void *shadow = (void *)folio;
+			struct workingset_shadow shadow;
 			bool workingset; /* not used */
 
 			cs->nr_evicted += nr_pages;
@@ -4742,7 +4754,6 @@ static void filemap_cachestat(struct address_space *mapping,
 			if (shmem_mapping(mapping)) {
 				/* shmem file - in swap cache */
 				swp_entry_t swp = radix_to_swp_entry(folio);
-				struct workingset_shadow swp_shadow;
 
 				/* swapin error results in poisoned entry */
 				if (!softleaf_is_swap(swp))
@@ -4758,12 +4769,15 @@ static void filemap_cachestat(struct address_space *mapping,
 				 * invalidation, so there might not be
 				 * a shadow in the swapcache (yet).
 				 */
-				if (!swap_cache_get_shadow(swp, &swp_shadow))
+				if (!swap_cache_get_shadow(swp, &shadow))
 					goto resched;
-				shadow = swp_shadow.val;
-			}
+			} else
 #endif
-			if (workingset_test_recent(shadow, true, &workingset, false))
+			{
+				shadow.val = (void *)folio;
+				shadow.objcg = xas_get_objcg(&xas);
+			}
+			if (workingset_test_recent(&shadow, true, &workingset, false))
 				cs->nr_recently_evicted += nr_pages;
 
 			goto resched;
diff --git a/mm/internal.h b/mm/internal.h
index 375a0b378013..f055b1276ad2 100644
--- a/mm/internal.h
+++ b/mm/internal.h
@@ -50,6 +50,19 @@ static inline struct obj_cgroup *workingset_shadow_objcg(const struct workingset
 	return IS_ENABLED(CONFIG_MEMCG) && shadow ? shadow->objcg : NULL;
 }
 
+/*
+ * Initialize an owned shadow, taking a reference on @objcg. Must be paired
+ * with workingset_shadow_release().
+ */
+static inline void workingset_shadow_init(struct workingset_shadow *shadow,
+					  void *val, struct obj_cgroup *objcg)
+{
+	if (objcg)
+		obj_cgroup_get(objcg);
+	shadow->val = val;
+	shadow->objcg = objcg;
+}
+
 static inline void workingset_shadow_release(struct workingset_shadow *shadow)
 {
 	if (!shadow)
@@ -59,12 +72,12 @@ static inline void workingset_shadow_release(struct workingset_shadow *shadow)
 	shadow->objcg = NULL;
 }
 
-bool workingset_test_recent(void *shadow, bool file, bool *workingset,
-			    bool flush);
+bool workingset_test_recent(const struct workingset_shadow *shadow,
+			    bool file, bool *workingset, bool flush);
 void workingset_age_nonresident(struct lruvec *lruvec, unsigned long nr_pages);
 void workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg,
 			 struct workingset_shadow *shadow);
-void workingset_refault(struct folio *folio, void *shadow);
+void workingset_refault(struct folio *folio, const struct workingset_shadow *shadow);
 void workingset_activation(struct folio *folio);
 
 /* mm/folio.c */
diff --git a/mm/swap_state.c b/mm/swap_state.c
index 50a4412fe2fd..ef938ecc78ad 100644
--- a/mm/swap_state.c
+++ b/mm/swap_state.c
@@ -535,7 +535,7 @@ static struct folio *__swap_cache_alloc(struct swap_cluster_info *ci,
 
 	/* Run before memcg1_swapin() clears ci->owner_map (which pins shadow.objcg). */
 	if (shadow.val)
-		workingset_refault(folio, shadow.val);
+		workingset_refault(folio, &shadow);
 	/* memsw uncharges swap when folio is added to swap cache */
 	memcg1_swapin(folio);
 
diff --git a/mm/swap_table.h b/mm/swap_table.h
index d333a7c2dad0..d6c424386390 100644
--- a/mm/swap_table.h
+++ b/mm/swap_table.h
@@ -143,6 +143,7 @@ static inline unsigned long shadow_to_swp_tb(void *shadow, unsigned char flags)
 	BUILD_BUG_ON((unsigned long)xa_mk_value(0) != SWP_TB_SHADOW_MARK);
 
 	VM_WARN_ON_ONCE(shadow && !xa_is_value(shadow));
+	VM_WARN_ON_ONCE(shadow == (void *)SWP_TB_SHADOW_MARK);
 	VM_WARN_ON_ONCE(shadow && ((unsigned long)shadow & SWP_TB_FLAGS_MASK));
 
 	return (unsigned long)shadow | SWP_TB_SHADOW_MARK | __flags_to_swp_tb(flags);
@@ -193,9 +194,16 @@ static inline struct folio *swp_tb_to_folio(unsigned long swp_tb)
 
 static inline void *swp_tb_to_shadow(unsigned long swp_tb)
 {
+	unsigned long shadow;
+
 	VM_WARN_ON(!swp_tb_is_shadow(swp_tb));
-	/* No shift needed, xa_value is stored as it is in the lower bits. */
-	return (void *)(swp_tb & ~SWP_TB_FLAGS_MASK);
+	/*
+	 * No shift needed, xa_value is stored as it is in the lower bits.
+	 * SWP_TB_SHADOW_MARK alone (xa_mk_value(0)) represents an empty
+	 * placeholder with no shadow recorded.
+	 */
+	shadow = swp_tb & ~SWP_TB_FLAGS_MASK;
+	return shadow == SWP_TB_SHADOW_MARK ? NULL : (void *)shadow;
 }
 
 static inline unsigned char __swp_tb_get_count(unsigned long swp_tb)
diff --git a/mm/workingset.c b/mm/workingset.c
index c6f62c1b1341..cadc97aea670 100644
--- a/mm/workingset.c
+++ b/mm/workingset.c
@@ -181,10 +181,15 @@
  * refault distance will immediately activate the refaulting page.
  */
 
-#define WORKINGSET_SHIFT 1
+/*
+ * Reserve a non-zero valid bit above the xa_value marker so a packed shadow
+ * can never equal xa_mk_value(0), which the swap table reserves for an empty
+ * placeholder slot with no shadow recorded.
+ */
+#define SHADOW_VALID_SHIFT	1
+#define WORKINGSET_SHIFT	1
 #define EVICTION_SHIFT	((BITS_PER_LONG - BITS_PER_XA_VALUE) +	\
-			 WORKINGSET_SHIFT + NODES_SHIFT + \
-			 MEM_CGROUP_ID_SHIFT)
+			 SHADOW_VALID_SHIFT + WORKINGSET_SHIFT)
 #define EVICTION_SHIFT_ANON	(EVICTION_SHIFT + SWAP_COUNT_SHIFT)
 #define EVICTION_MASK	(~0UL >> EVICTION_SHIFT)
 #define EVICTION_MASK_ANON	(~0UL >> EVICTION_SHIFT_ANON)
@@ -196,44 +201,63 @@
 #define LRU_REFS_BITS ((LRU_REFS_WIDTH + 2) - 1)
 
 /*
- * Eviction timestamps need to be able to cover the full range of
- * actionable refaults. However, bits are tight in the xarray
- * entry, and after storing the identifier for the lruvec there might
- * not be enough left to represent every single actionable refault. In
- * that case, we have to sacrifice granularity for distance, and group
- * evictions into coarser buckets by shaving off lower timestamp bits.
+ * When memcg is disabled, no objcg exists so we pack only the NUMA node
+ * ID into the shadow value. And anon shadow reserves some bits for swap
+ * counting.
  */
-static unsigned int bucket_order[ANON_AND_FILE] __read_mostly;
+static inline unsigned long shadow_eviction_mask(bool file)
+{
+	unsigned long mask = file ? EVICTION_MASK : EVICTION_MASK_ANON;
 
-static void *pack_shadow(int memcgid, pg_data_t *pgdat, unsigned long eviction,
+	if (mem_cgroup_disabled())
+		mask >>= NODES_SHIFT;
+	return mask;
+}
+
+static void *pack_shadow(pg_data_t *pgdat, unsigned long eviction,
 			 bool workingset, bool file)
 {
-	eviction &= file ? EVICTION_MASK : EVICTION_MASK_ANON;
-	eviction = (eviction << MEM_CGROUP_ID_SHIFT) | memcgid;
-	eviction = (eviction << NODES_SHIFT) | pgdat->node_id;
+	eviction &= shadow_eviction_mask(file);
+	if (mem_cgroup_disabled())
+		eviction = (eviction << NODES_SHIFT) | pgdat->node_id;
 	eviction = (eviction << WORKINGSET_SHIFT) | workingset;
+	eviction = (eviction << SHADOW_VALID_SHIFT) | 1;
 
 	return xa_mk_value(eviction);
 }
 
-static void unpack_shadow(void *shadow, int *memcgidp, pg_data_t **pgdat,
+static void unpack_shadow(void *shadow, pg_data_t **pgdatp,
 			  unsigned long *evictionp, bool *workingsetp)
 {
 	unsigned long entry = xa_to_value(shadow);
-	int memcgid, nid;
-	bool workingset;
 
-	workingset = entry & ((1UL << WORKINGSET_SHIFT) - 1);
+	entry >>= SHADOW_VALID_SHIFT;
+	*workingsetp = entry & ((1UL << WORKINGSET_SHIFT) - 1);
 	entry >>= WORKINGSET_SHIFT;
-	nid = entry & ((1UL << NODES_SHIFT) - 1);
-	entry >>= NODES_SHIFT;
-	memcgid = entry & ((1UL << MEM_CGROUP_ID_SHIFT) - 1);
-	entry >>= MEM_CGROUP_ID_SHIFT;
+	if (mem_cgroup_disabled()) {
+		int nid = entry & ((1UL << NODES_SHIFT) - 1);
 
-	*memcgidp = memcgid;
-	*pgdat = NODE_DATA(nid);
+		entry >>= NODES_SHIFT;
+		*pgdatp = NODE_DATA(nid);
+	} else {
+		*pgdatp = NULL;
+	}
 	*evictionp = entry;
-	*workingsetp = workingset;
+}
+
+/*
+ * Resolve a shadow to the lruvec whose eviction clock produced it.
+ * Caller must hold rcu_read_lock().
+ */
+static struct lruvec *shadow_lruvec(const struct workingset_shadow *shadow, pg_data_t *pgdat)
+{
+	struct obj_cgroup *objcg = workingset_shadow_objcg(shadow);
+
+	if (objcg)
+		return obj_cgroup_lruvec(objcg);
+	if (mem_cgroup_disabled())
+		return mem_cgroup_lruvec(NULL, pgdat);
+	return NULL;
 }
 
 #ifdef CONFIG_LRU_GEN
@@ -253,9 +277,8 @@ static void lru_gen_eviction(struct folio *folio,
 	struct mem_cgroup *memcg;
 	struct pglist_data *pgdat = folio_pgdat(folio);
 	struct obj_cgroup *objcg;
-	unsigned short memcg_id;
 
-	BUILD_BUG_ON(LRU_GEN_WIDTH + LRU_REFS_BITS >
+	BUILD_BUG_ON(LRU_GEN_WIDTH + LRU_REFS_BITS + NODES_SHIFT >
 		     BITS_PER_LONG - max(EVICTION_SHIFT, EVICTION_SHIFT_ANON));
 
 	rcu_read_lock();
@@ -272,10 +295,9 @@ static void lru_gen_eviction(struct folio *folio,
 
 	hist = lru_hist_from_seq(min_seq);
 	atomic_long_add(delta, &lrugen->evicted[hist][type][tier]);
-	memcg_id = mem_cgroup_private_id(memcg);
 	rcu_read_unlock();
 
-	shadow->val = pack_shadow(memcg_id, pgdat, token, refs & 1, type);
+	shadow->val = pack_shadow(pgdat, token, refs & 1, type);
 	shadow->objcg = objcg;
 }
 
@@ -283,26 +305,25 @@ static void lru_gen_eviction(struct folio *folio,
  * Tests if the shadow entry is for a folio that was recently evicted.
  * Fills in @lruvec, @token, @workingset with the values unpacked from shadow.
  */
-static bool lru_gen_test_recent(void *shadow, struct lruvec **lruvec,
-				unsigned long *token, bool *workingset, bool file)
+static bool lru_gen_test_recent(const struct workingset_shadow *shadow,
+				struct lruvec **lruvec, unsigned long *token,
+				bool *workingset, bool file)
 {
-	int memcg_id;
+	pg_data_t *pgdat;
 	unsigned long max_seq;
-	struct mem_cgroup *memcg;
-	struct pglist_data *pgdat;
-
-	unpack_shadow(shadow, &memcg_id, &pgdat, token, workingset);
 
-	memcg = mem_cgroup_from_private_id(memcg_id);
-	*lruvec = mem_cgroup_lruvec(memcg, pgdat);
+	unpack_shadow(shadow->val, &pgdat, token, workingset);
+	*lruvec = shadow_lruvec(shadow, pgdat);
+	if (!*lruvec)
+		return false;
 
 	max_seq = READ_ONCE((*lruvec)->lrugen.max_seq);
-	max_seq &= (file ? EVICTION_MASK : EVICTION_MASK_ANON) >> LRU_REFS_BITS;
+	max_seq &= shadow_eviction_mask(file) >> LRU_REFS_BITS;
 
 	return abs_diff(max_seq, *token >> LRU_REFS_BITS) < MAX_NR_GENS;
 }
 
-static void lru_gen_refault(struct folio *folio, void *shadow)
+static void lru_gen_refault(struct folio *folio, const struct workingset_shadow *shadow)
 {
 	bool recent;
 	int hist, tier, refs;
@@ -355,13 +376,14 @@ static void lru_gen_refault(struct folio *folio, void *shadow)
 
 static void lru_gen_eviction(struct folio *folio, struct workingset_shadow *shadow) {}
 
-static bool lru_gen_test_recent(void *shadow, struct lruvec **lruvec,
-				unsigned long *token, bool *workingset, bool file)
+static bool lru_gen_test_recent(const struct workingset_shadow *shadow,
+				struct lruvec **lruvec, unsigned long *token,
+				bool *workingset, bool file)
 {
 	return false;
 }
 
-static void lru_gen_refault(struct folio *folio, void *shadow)
+static void lru_gen_refault(struct folio *folio, const struct workingset_shadow *shadow)
 {
 }
 
@@ -409,7 +431,6 @@ void workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg,
 	struct obj_cgroup *objcg;
 	unsigned long eviction;
 	struct lruvec *lruvec;
-	int memcgid;
 
 	/* Folio is fully exclusive and pins folio's memory cgroup pointer */
 	VM_BUG_ON_FOLIO(folio_test_lru(folio), folio);
@@ -425,12 +446,9 @@ void workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg,
 	objcg = lruvec_tryget_objcg(lruvec);
 	if (!mem_cgroup_disabled() && !objcg)
 		return;
-	/* XXX: target_memcg can be NULL, go through lruvec */
-	memcgid = mem_cgroup_private_id(lruvec_memcg(lruvec));
 	eviction = atomic_long_read(&lruvec->nonresident_age);
-	eviction >>= bucket_order[file];
 	workingset_age_nonresident(lruvec, folio_nr_pages(folio));
-	shadow->val = pack_shadow(memcgid, pgdat, eviction,
+	shadow->val = pack_shadow(pgdat, eviction,
 				  folio_test_workingset(folio), file);
 	shadow->objcg = objcg;
 }
@@ -439,7 +457,7 @@ void workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg,
  * workingset_test_recent - tests if the shadow entry is for a folio that was
  * recently evicted. Also fills in @workingset with the value unpacked from
  * shadow.
- * @shadow: the shadow entry to be tested.
+ * @shadow: the shadow entry and its recorded eviction cgroup.
  * @file: whether the corresponding folio is from the file lru.
  * @workingset: where the workingset value unpacked from shadow should
  * be stored.
@@ -447,54 +465,44 @@ void workingset_eviction(struct folio *folio, struct mem_cgroup *target_memcg,
  *
  * Return: true if the shadow is for a recently evicted folio; false otherwise.
  */
-bool workingset_test_recent(void *shadow, bool file, bool *workingset,
-				bool flush)
+bool workingset_test_recent(const struct workingset_shadow *shadow,
+			    bool file, bool *workingset, bool flush)
 {
-	struct mem_cgroup *eviction_memcg;
+	struct mem_cgroup *eviction_memcg = NULL;
 	struct lruvec *eviction_lruvec;
+	pg_data_t *pgdat;
 	unsigned long refault_distance;
 	unsigned long workingset_size;
 	unsigned long refault;
-	int memcgid;
-	struct pglist_data *pgdat;
 	unsigned long eviction;
 
 	if (lru_gen_enabled()) {
 		bool recent;
 
 		rcu_read_lock();
-		recent = lru_gen_test_recent(shadow, &eviction_lruvec, &eviction,
-					     workingset, file);
+		recent = lru_gen_test_recent(shadow, &eviction_lruvec,
+					     &eviction, workingset, file);
 		rcu_read_unlock();
 		return recent;
 	}
 
 	rcu_read_lock();
-	unpack_shadow(shadow, &memcgid, &pgdat, &eviction, workingset);
-	eviction <<= bucket_order[file];
+	unpack_shadow(shadow->val, &pgdat, &eviction, workingset);
 
 	/*
-	 * Look up the memcg associated with the stored ID. It might
-	 * have been deleted since the folio's eviction.
-	 *
-	 * Note that in rare events the ID could have been recycled
-	 * for a new cgroup that refaults a shared folio. This is
-	 * impossible to tell from the available data. However, this
-	 * should be a rare and limited disturbance, and activations
-	 * are always speculative anyway. Ultimately, it's the aging
-	 * algorithm's job to shake out the minimum access frequency
-	 * for the active cache.
-	 *
-	 * XXX: On !CONFIG_MEMCG, this will always return NULL; it
-	 * would be better if the root_mem_cgroup existed in all
-	 * configurations instead.
+	 * The per-node objcg identifies both memcg and node without recycling
+	 * IDs. A NULL objcg means memcg is disabled (node ID is packed in the
+	 * shadow) or the owner was not recorded (treat as not recent).
 	 */
-	eviction_memcg = mem_cgroup_from_private_id(memcgid);
-	if (eviction_memcg && !mem_cgroup_tryget(eviction_memcg))
-		eviction_memcg = NULL;
+	eviction_lruvec = shadow_lruvec(shadow, pgdat);
+	if (eviction_lruvec) {
+		eviction_memcg = lruvec_memcg(eviction_lruvec);
+		if (eviction_memcg && !mem_cgroup_tryget(eviction_memcg))
+			eviction_lruvec = NULL;
+	}
 	rcu_read_unlock();
 
-	if (!mem_cgroup_disabled() && !eviction_memcg)
+	if (!eviction_lruvec)
 		return false;
 	/*
 	 * Flush stats (and potentially sleep) outside the RCU read section.
@@ -509,7 +517,6 @@ bool workingset_test_recent(void *shadow, bool file, bool *workingset,
 	if (flush)
 		mem_cgroup_flush_stats_ratelimited(eviction_memcg);
 
-	eviction_lruvec = mem_cgroup_lruvec(eviction_memcg, pgdat);
 	refault = atomic_long_read(&eviction_lruvec->nonresident_age);
 
 	/*
@@ -528,8 +535,7 @@ bool workingset_test_recent(void *shadow, bool file, bool *workingset,
 	 * longest time, so the occasional inappropriate activation
 	 * leading to pressure on the active list is not a problem.
 	 */
-	refault_distance = ((refault - eviction) &
-			    (file ? EVICTION_MASK : EVICTION_MASK_ANON));
+	refault_distance = (refault - eviction) & shadow_eviction_mask(file);
 
 	/*
 	 * Compare the distance to the existing workingset size. We
@@ -565,7 +571,7 @@ bool workingset_test_recent(void *shadow, bool file, bool *workingset,
  * evicted folio in the context of the node and the memcg whose memory
  * pressure caused the eviction.
  */
-void workingset_refault(struct folio *folio, void *shadow)
+void workingset_refault(struct folio *folio, const struct workingset_shadow *shadow)
 {
 	bool file = folio_is_file_lru(folio);
 	struct mem_cgroup *memcg;
@@ -827,29 +833,13 @@ static struct lock_class_key shadow_nodes_key;
 
 static int __init workingset_init(void)
 {
-	unsigned int timestamp_bits, timestamp_bits_anon;
 	struct shrinker *workingset_shadow_shrinker;
-	unsigned int max_order;
 	int ret = -ENOMEM;
 
 	BUILD_BUG_ON(BITS_PER_LONG < EVICTION_SHIFT);
-	/*
-	 * Calculate the eviction bucket size to cover the longest
-	 * actionable refault distance, which is currently half of
-	 * memory (totalram_pages/2). However, memory hotplug may add
-	 * some more pages at runtime, so keep working with up to
-	 * double the initial memory by using totalram_pages as-is.
-	 */
-	timestamp_bits = BITS_PER_LONG - EVICTION_SHIFT;
-	timestamp_bits_anon = BITS_PER_LONG - EVICTION_SHIFT_ANON;
-	max_order = fls_long(totalram_pages() - 1);
-	if (max_order > (BITS_PER_LONG - EVICTION_SHIFT))
-		bucket_order[WORKINGSET_FILE] = max_order - timestamp_bits;
-	if (max_order > timestamp_bits_anon)
-		bucket_order[WORKINGSET_ANON] = max_order - timestamp_bits_anon;
-	pr_info("workingset: timestamp_bits=%d (anon: %d) max_order=%d bucket_order=%u (anon: %d)\n",
-		timestamp_bits, timestamp_bits_anon, max_order,
-		bucket_order[WORKINGSET_FILE], bucket_order[WORKINGSET_ANON]);
+	pr_info("workingset: timestamp_bits=%u (anon: %u)\n",
+		fls_long(shadow_eviction_mask(true)),
+		fls_long(shadow_eviction_mask(false)));
 
 	workingset_shadow_shrinker = shrinker_alloc(SHRINKER_NUMA_AWARE |
 						    SHRINKER_MEMCG_AWARE,

-- 
2.56.1

