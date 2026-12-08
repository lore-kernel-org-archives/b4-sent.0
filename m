From: Kairui Song <kasong@tencent.com>
Date: Wed, 09 Dec 2026 03:25:26 +0800
Subject: [PATCH RFC 9/9] mm/memcontrol: remove the private memcg ID space
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-objcg-map-v1-9-a896dc7ca970@tencent.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=10831;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=yTIn5OeYxbXFhjyogddDecvGQ5cKgXu7zd004Ouw1LY=;
 b=xsH73eWG9qd8iws7XdwWeeLW1/EKvV11kIiUGiXmMFgGBvRkD4+SYepx5YY/pNvxczGOvQ9nz
 kDKs487Am57DqsatTotsLqxHYCV1b/19dsQbdHdyUai9kt+dw9wOLxS
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With swap cgroup tracking and workingset shadows moved to objcg_map,
nothing uses the private 16-bit memcg ID space anymore: list_lru already
keys lru->xa on the memory CSS ID and resolves the owner with
css_from_id(). So remove it.

Signed-off-by: Kairui Song <kasong@tencent.com>
---
 include/linux/memcontrol.h |  32 ---------
 mm/memcontrol-v1.h         |   7 --
 mm/memcontrol.c            | 165 +--------------------------------------------
 3 files changed, 1 insertion(+), 203 deletions(-)

diff --git a/include/linux/memcontrol.h b/include/linux/memcontrol.h
index 6e5ea678c55e..e879cd536f18 100644
--- a/include/linux/memcontrol.h
+++ b/include/linux/memcontrol.h
@@ -65,8 +65,6 @@ struct mem_cgroup_reclaim_cookie {
 
 #ifdef CONFIG_MEMCG
 
-#define MEM_CGROUP_ID_SHIFT	16
-
 struct memcg_vmstats_percpu;
 struct memcg1_events_percpu;
 struct memcg_vmstats;
@@ -187,7 +185,6 @@ struct obj_cgroup {
 	struct percpu_ref refcnt;
 	struct mem_cgroup *memcg;
 	atomic_t nr_charged_bytes;
-	refcount_t private_id_ref;
 	s16 nid;
 	bool is_root;
 	union {
@@ -332,12 +329,6 @@ struct mem_cgroup {
 	unsigned long zswap_max;
 #endif
 
-	/* The objcg holding private memcg ID. */
-	struct obj_cgroup *private_id_objcg;
-
-	/* Private memcg ID. Used to ID objects that outlive the cgroup */
-	int private_id;
-
 	/*
 	 * Should the OOM killer kill all belonging tasks, had it kill one?
 	 */
@@ -873,15 +864,6 @@ void mem_cgroup_iter_break(struct mem_cgroup *, struct mem_cgroup *);
 void mem_cgroup_scan_tasks(struct mem_cgroup *memcg,
 			   int (*)(struct task_struct *, void *), void *arg);
 
-static inline unsigned short mem_cgroup_private_id(const struct mem_cgroup *memcg)
-{
-	if (mem_cgroup_disabled())
-		return 0;
-
-	return memcg->private_id;
-}
-struct mem_cgroup *mem_cgroup_from_private_id(unsigned short id);
-
 static inline u64 mem_cgroup_id(const struct mem_cgroup *memcg)
 {
 	return memcg ? cgroup_id(memcg->css.cgroup) : 0;
@@ -1120,8 +1102,6 @@ static inline struct mem_cgroup *obj_cgroup_memcg(const struct obj_cgroup *objcg
 	return NULL;
 }
 
-#define MEM_CGROUP_ID_SHIFT	0
-
 #define root_mem_cgroup		(NULL)
 
 static inline struct mem_cgroup *folio_memcg(const struct folio *folio)
@@ -1367,18 +1347,6 @@ static inline void mem_cgroup_scan_tasks(struct mem_cgroup *memcg,
 {
 }
 
-static inline unsigned short mem_cgroup_private_id(const struct mem_cgroup *memcg)
-{
-	return 0;
-}
-
-static inline struct mem_cgroup *mem_cgroup_from_private_id(unsigned short id)
-{
-	WARN_ON_ONCE(id);
-	/* XXX: This should always return root_mem_cgroup */
-	return NULL;
-}
-
 static inline u64 mem_cgroup_id(const struct mem_cgroup *memcg)
 {
 	return 0;
diff --git a/mm/memcontrol-v1.h b/mm/memcontrol-v1.h
index 820139657184..62ce9a677870 100644
--- a/mm/memcontrol-v1.h
+++ b/mm/memcontrol-v1.h
@@ -22,13 +22,6 @@ void drain_all_stock(struct mem_cgroup *root_memcg);
 
 int memory_stat_show(struct seq_file *m, void *v);
 
-static inline bool mem_cgroup_private_id_is_root(unsigned short id)
-{
-	return id == mem_cgroup_private_id(root_mem_cgroup);
-}
-
-unsigned short mem_cgroup_private_id_get(struct mem_cgroup *memcg, unsigned int n);
-
 void reparent_memcg_lruvec_state_local(struct mem_cgroup *memcg,
 				       struct mem_cgroup *parent, int idx);
 
diff --git a/mm/memcontrol.c b/mm/memcontrol.c
index 402d8161455c..6e265f4d9ab3 100644
--- a/mm/memcontrol.c
+++ b/mm/memcontrol.c
@@ -4102,127 +4102,6 @@ static void memcg_wb_domain_size_changed(struct mem_cgroup *memcg)
 
 #endif	/* CONFIG_CGROUP_WRITEBACK */
 
-/*
- * Private memory cgroup IDR
- *
- * Swap-out records and page cache shadow entries need to store memcg
- * references in constrained space, so we maintain an ID space that is
- * limited to 16 bit (MEM_CGROUP_ID_MAX), limiting the total number of
- * memory-controlled cgroups to 64k.
- *
- * However, there usually are many references to the offline CSS after
- * the cgroup has been destroyed, such as page cache or reclaimable
- * slab objects, that don't need to hang on to the ID. We want to keep
- * those dead CSS from occupying IDs, or we might quickly exhaust the
- * relatively small ID space and prevent the creation of new cgroups
- * even when there are much fewer than 64k cgroups - possibly none.
- *
- * Maintain a private 16-bit ID space for memcg, and allow the ID to
- * be freed and recycled when it's no longer needed, which is usually
- * when the CSS is offlined.
- *
- * The only exception to that are records of swapped out tmpfs/shmem
- * pages that need to be attributed to live ancestors on swapin. But
- * those references are manageable from userspace.
- */
-
-#define MEM_CGROUP_ID_MAX	((1UL << MEM_CGROUP_ID_SHIFT) - 1)
-static DEFINE_XARRAY_ALLOC1(mem_cgroup_private_ids);
-
-static inline struct obj_cgroup *obj_cgroup_from_private_id(unsigned short id)
-{
-	lockdep_assert_once(rcu_read_lock_held());
-
-	return xa_load(&mem_cgroup_private_ids, id);
-}
-
-static void mem_cgroup_private_id_remove(struct mem_cgroup *memcg)
-{
-	if (memcg->private_id > 0) {
-		xa_erase(&mem_cgroup_private_ids, memcg->private_id);
-		memcg->private_id = 0;
-	}
-}
-
-static void __mem_cgroup_private_id_put(struct obj_cgroup *objcg,
-		unsigned short id, unsigned int n)
-{
-	struct obj_cgroup *objcg_free;
-
-	if (refcount_sub_and_test(n, &objcg->private_id_ref)) {
-		objcg_free = xa_erase(&mem_cgroup_private_ids, id);
-		VM_WARN_ON(objcg_free != objcg);
-
-		/* Memcg ID pins the objcg */
-		obj_cgroup_put(objcg);
-	}
-}
-
-static inline void mem_cgroup_private_id_put(unsigned short id, unsigned int n)
-{
-	struct obj_cgroup *objcg;
-
-	lockdep_assert_in_rcu_read_lock();
-
-	objcg = obj_cgroup_from_private_id(id);
-	__mem_cgroup_private_id_put(objcg, id, n);
-}
-
-static void mem_cgroup_private_id_kill(struct mem_cgroup *memcg)
-{
-	__mem_cgroup_private_id_put(memcg->private_id_objcg, memcg->private_id, 1);
-}
-
-unsigned short mem_cgroup_private_id_get(struct mem_cgroup *memcg, unsigned int n)
-{
-	struct obj_cgroup *objcg;
-
-	lockdep_assert_once(rcu_read_lock_held());
-
-	objcg = memcg->private_id_objcg;
-
-	while (!refcount_add_not_zero(n, &objcg->private_id_ref)) {
-		/*
-		 * The root cgroup cannot be destroyed, so it's refcount must
-		 * always be >= 1.
-		 */
-		if (WARN_ON_ONCE(mem_cgroup_is_root(memcg))) {
-			VM_BUG_ON(1);
-			break;
-		}
-		memcg = parent_mem_cgroup(memcg);
-		objcg = memcg->private_id_objcg;
-	}
-
-	return mem_cgroup_private_id(memcg);
-}
-
-/**
- * mem_cgroup_from_private_id - look up a memcg from a memcg id
- * @id: the memcg id to look up
- *
- * Caller must hold rcu_read_lock().
- *
- * @return: the memcg, or NULL if the memcg referred to is already dead.
- */
-struct mem_cgroup *mem_cgroup_from_private_id(unsigned short id)
-{
-	struct obj_cgroup *objcg;
-	struct mem_cgroup *memcg;
-
-	WARN_ON_ONCE(!rcu_read_lock_held());
-
-	objcg = obj_cgroup_from_private_id(id);
-	if (!objcg)
-		return NULL;
-
-	memcg = obj_cgroup_memcg(objcg);
-	if (mem_cgroup_private_id(memcg) != id)
-		return NULL;
-
-	return memcg;
-}
-
 struct mem_cgroup *mem_cgroup_get_from_id(u64 id)
 {
 	struct cgroup *cgrp;
@@ -4315,22 +4194,11 @@ static struct mem_cgroup *mem_cgroup_alloc(struct mem_cgroup *parent)
 	struct mem_cgroup *memcg;
 	int node, cpu;
 	int __maybe_unused i;
-	long error;
 
 	memcg = kmem_cache_zalloc(memcg_cachep, GFP_KERNEL);
 	if (!memcg)
 		return ERR_PTR(-ENOMEM);
 
-	error = xa_alloc(&mem_cgroup_private_ids, &memcg->private_id, NULL,
-			 XA_LIMIT(1, MEM_CGROUP_ID_MAX), GFP_KERNEL);
-	if (error) {
-		if (error == -EBUSY)
-			pr_warn_ratelimited("memcg: all %lu memory cgroup IDs are in use, cannot create a new memory cgroup\n",
-					    MEM_CGROUP_ID_MAX);
-		goto fail;
-	}
-	error = -ENOMEM;
-
 	memcg->vmstats = kzalloc_obj(struct memcg_vmstats, GFP_KERNEL_ACCOUNT);
 	if (!memcg->vmstats)
 		goto fail;
@@ -4377,9 +4245,8 @@ static struct mem_cgroup *mem_cgroup_alloc(struct mem_cgroup *parent)
 	lru_gen_init_memcg(memcg);
 	return memcg;
 fail:
-	mem_cgroup_private_id_remove(memcg);
 	__mem_cgroup_free(memcg);
-	return ERR_PTR(error);
+	return ERR_PTR(-ENOMEM);
 }
 
 static struct cgroup_subsys_state * __ref
@@ -4473,23 +4340,6 @@ static int mem_cgroup_css_online(struct cgroup_subsys_state *css)
 				   FLUSH_TIME);
 	lru_gen_online_memcg(memcg);
 
-	/* CSS pins memcg ID, memcg ID pins obj cgroup */
-	memcg->private_id_objcg = objcg;
-	refcount_set(&memcg->private_id_objcg->private_id_ref, 1);
-	obj_cgroup_get(memcg->private_id_objcg);
-
-	/*
-	 * Ensure mem_cgroup_from_private_id() works once we're fully online.
-	 *
-	 * We could do this earlier and require callers to filter with
-	 * css_tryget_online(). But right now there are no users that
-	 * need earlier access, and the workingset code relies on the
-	 * cgroup tree linkage (mem_cgroup_get_nr_swap_pages()). So
-	 * publish it here at the end of onlining. This matches the
-	 * regular ID destruction during offlining.
-	 */
-	xa_store(&mem_cgroup_private_ids, memcg->private_id, memcg->private_id_objcg, GFP_KERNEL);
-
 	return 0;
 free_objcg:
 	for_each_node(nid) {
@@ -4512,7 +4362,6 @@ static int mem_cgroup_css_online(struct cgroup_subsys_state *css)
 	free_shrinker_info(memcg);
 reparent_lrus:
 	memcg_reparent_list_lrus(memcg, parent_mem_cgroup(memcg));
-	mem_cgroup_private_id_remove(memcg);
 	return -ENOMEM;
 }
 
@@ -4540,8 +4389,6 @@ static void mem_cgroup_css_offline(struct cgroup_subsys_state *css)
 	wb_memcg_offline(memcg);
 
 	drain_all_stock(memcg);
-
-	mem_cgroup_private_id_kill(memcg);
 }
 
 static void mem_cgroup_css_released(struct cgroup_subsys_state *css)
@@ -4575,12 +4422,6 @@ static void mem_cgroup_css_free(struct cgroup_subsys_state *css)
 	cancel_work_sync(&memcg->high_work);
 	free_shrinker_info(memcg);
 
-	/*
-	 * The css_create() error path bypasses normal CSS release, leaving
-	 * CSS_RELEASED clear. Drop any private ID that is still reserved.
-	 */
-	if (!css_is_released(css))
-		mem_cgroup_private_id_remove(memcg);
 	mem_cgroup_free(memcg);
 }
 
@@ -5976,10 +5817,6 @@ static void __init memcg_struct_check(void)
 	CACHELINE_ASSERT_GROUP_MEMBER(struct mem_cgroup, memcg_read_mostly,
 				      zswap_writeback);
 #endif
-	CACHELINE_ASSERT_GROUP_MEMBER(struct mem_cgroup, memcg_read_mostly,
-				      private_id_objcg);
-	CACHELINE_ASSERT_GROUP_MEMBER(struct mem_cgroup, memcg_read_mostly,
-				      private_id);
 	CACHELINE_ASSERT_GROUP_MEMBER(struct mem_cgroup, memcg_read_mostly,
 				      oom_group);
 

-- 
2.56.1

