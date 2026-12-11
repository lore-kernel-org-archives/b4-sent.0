From: "Gregory Price (Meta)" <gourry@gourry.net>
Date: Fri, 11 Dec 2026 02:05:41 -0500
Subject: [PATCH v7 55/65] mm/vmscan: reclaim private nodes for memcg
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-private-numa-nodes-v7-55-1be29f58c80f@gourry.net>
References: <20261211-private-numa-nodes-v7-0-1be29f58c80f@gourry.net>
In-Reply-To: <20261211-private-numa-nodes-v7-0-1be29f58c80f@gourry.net>
To: Yury Norov <yury.norov@gmail.com>, 
 Rasmus Villemoes <linux@rasmusvillemoes.dk>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Oscar Salvador <osalvador@suse.de>, Johannes Weiner <hannes@cmpxchg.org>, 
 Suren Baghdasaryan <surenb@google.com>, 
 Brendan Jackman <brendan.jackman@linux.dev>, Zi Yan <ziy@nvidia.com>, 
 Harry Yoo <harry@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>, Gregory Price <gourry@gourry.net>, 
 Joshua Hahn <joshua.hahnjy@gmail.com>, Rakie Kim <rakie.kim@sk.com>, 
 Ying Huang <ying.huang@linux.alibaba.com>, 
 Matthew Brost <matthew.brost@intel.com>, Byungchul Park <byungchul@sk.com>, 
 Alistair Popple <apopple@nvidia.com>, SJ Park <sj@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Peter Zijlstra <peterz@infradead.org>, 
 Juri Lelli <juri.lelli@redhat.com>, 
 Vincent Guittot <vincent.guittot@linaro.org>, 
 Dietmar Eggemann <dietmar.eggemann@arm.com>, 
 Steven Rostedt <rostedt@goodmis.org>, Ben Segall <bsegall@google.com>, 
 Mel Gorman <mgorman@suse.de>, Valentin Schneider <vschneid@redhat.com>, 
 K Prateek Nayak <kprateek.nayak@amd.com>, Kees Cook <kees@kernel.org>, 
 Michal Hocko <mhocko@kernel.org>, Qi Zheng <qi.zheng@linux.dev>, 
 Shakeel Butt <shakeel.butt@linux.dev>, Kairui Song <kasong@tencent.com>, 
 Barry Song <baohua@kernel.org>, Axel Rasmussen <axelrasmussen@google.com>, 
 Yuanchu Xie <yuanchu@google.com>, Wei Xu <weixugc@google.com>, 
 Baoquan He <baoquan.he@linux.dev>, 
 Baolin Wang <baolin.wang@linux.alibaba.com>, 
 David Rientjes <rientjes@google.com>, Len Brown <lenb@kernel.org>, 
 Pavel Machek <pavel@kernel.org>, Nico Pache <nico.pache@linux.dev>, 
 Ryan Roberts <ryan.roberts@arm.com>, Dev Jain <dev.jain@arm.com>, 
 Lance Yang <lance.yang@linux.dev>, Usama Arif <usama.arif@linux.dev>, 
 Kiryl Shutsemau <kas@kernel.org>, Xu Xin <xu.xin@linux.dev>, 
 Chengming Zhou <chengming.zhou@linux.dev>, Lorenzo Stoakes <ljs@kernel.org>, 
 Pedro Falcato <pfalcato@suse.de>, Jann Horn <jannh@google.com>, 
 Chris Li <chrisl@kernel.org>, Kemeng Shi <shikemeng@huaweicloud.com>, 
 Nhat Pham <nphamcs@gmail.com>, Youngjun Park <youngjun.park@lge.com>, 
 "Matthew Wilcox (Oracle)" <willy@infradead.org>, Jan Kara <jack@suse.cz>, 
 Waiman Long <longman@redhat.com>, Ridong Chen <ridong.chen@linux.dev>, 
 Tejun Heo <tj@kernel.org>, 
 =?utf-8?q?Michal_Koutn=C3=BD?= <mkoutny@suse.com>, 
 Dave Chinner <david@fromorbit.com>, 
 Roman Gushchin <roman.gushchin@linux.dev>, 
 Muchun Song <muchun.song@linux.dev>, Dan Williams <djbw@kernel.org>, 
 Vishal Verma <vishal.l.verma@intel.com>, Dave Jiang <dave.jiang@intel.com>, 
 Alison Schofield <alison.schofield@intel.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-mm@kvack.org, 
 linux-cxl@vger.kernel.org, linux-doc@vger.kernel.org, 
 driver-core@lists.linux.dev, damon@lists.linux.dev, 
 linux-pm@vger.kernel.org, linux-fsdevel@vger.kernel.org, 
 cgroups@vger.kernel.org, nvdimm@lists.linux.dev, 
 linux-kselftest@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972717; l=5796;
 i=gourry@gourry.net; s=20261120; h=from:subject:message-id;
 bh=P78KawiT+lQUWm8Dekm+ZyYc3zHOkd3cSZiVh1rXANQ=;
 b=OD1TnyI/Li6LfDfEWG1jgjfrmEBnBDE+xA2vhBYmm/b5dyauSj14Y7YFLbjS6cD1kNcOSCEhU
 JVMKLFa+wWMBA6s5Lia6QI9iF0zzSY6TJkAiQsJhoCxbCwmSsnHicsM
X-Developer-Key: i=gourry@gourry.net; a=ed25519;
 pk=BZWDlx4htkR5KcvGjGtSDfx1tM0E5dlyBR43FEhjWVc=
X-Endpoint-Received: by B4 Relay for gourry@gourry.net/20261120 with auth_id=1586
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Memcg reclaim walks the fallback zonelist, which omits private nodes
even when those nodes permit reclaim. A cgroup under pressure can
therefore leave reclaimable pages untouched.

Build a reclaim zonelist from N_MEMORY_RECLAIM and use it for memcg
reclaim. When both lists cover the same nodes, copy the fallback list
rather than rebuilding it.

Without NUMA, ZONELIST_RECLAIM names the fallback zonelist.

This costs one additional zonelist per pgdat. In exchange, memcg
reclaim and its refault/congestion cleanup can keep a single walk,
and direct reclaim still uses the requesting allocation's zonelist.

Signed-off-by: Gregory Price (Meta) <gourry@gourry.net>
---
 include/linux/mmzone.h |  6 ++++++
 mm/mm_init.c           |  1 +
 mm/page_alloc.c        | 32 ++++++++++++++++++++++++++++----
 mm/vmscan.c            | 13 +++++++++----
 4 files changed, 44 insertions(+), 8 deletions(-)

diff --git a/include/linux/mmzone.h b/include/linux/mmzone.h
index 3b89227cb821..9f1bd38da2ad 100644
--- a/include/linux/mmzone.h
+++ b/include/linux/mmzone.h
@@ -1467,10 +1467,16 @@ enum {
 	 */
 	ZONELIST_NOFALLBACK,	/* zonelist without fallback (__GFP_THISNODE) */
 	ZONELIST_PRIVATE,	/* local private-node access, no fallback */
+	ZONELIST_RECLAIM,	/* all reclaim-capable nodes */
 #endif
 	MAX_ZONELISTS
 };
 
+#ifndef CONFIG_NUMA
+/* Without NUMA, the fallback zonelist covers all reclaim-capable memory. */
+#define ZONELIST_RECLAIM	ZONELIST_FALLBACK
+#endif
+
 /*
  * This struct contains information about a zone in a zonelist. It is stored
  * here to avoid dereferences into large structures and lookups of tables
diff --git a/mm/mm_init.c b/mm/mm_init.c
index 27e8251de95d..df9fcc214a80 100644
--- a/mm/mm_init.c
+++ b/mm/mm_init.c
@@ -77,6 +77,7 @@ static const char * const zonelist_names[] __initconst = {
 #ifdef CONFIG_NUMA
 	[ZONELIST_NOFALLBACK] = "thisnode",
 	[ZONELIST_PRIVATE] = "private",
+	[ZONELIST_RECLAIM] = "reclaim",
 #endif
 };
 static_assert(ARRAY_SIZE(zonelist_names) == MAX_ZONELISTS);
diff --git a/mm/page_alloc.c b/mm/page_alloc.c
index a092b719bb70..1db222367a41 100644
--- a/mm/page_alloc.c
+++ b/mm/page_alloc.c
@@ -6058,9 +6058,11 @@ static void build_node_zonelist(pg_data_t *pgdat, const nodemask_t *candidates,
 	nodemask_t used_mask = NODE_MASK_NONE;
 	int local_node = pgdat->node_id;
 	int prev_node = local_node;
+	bool fallback = zlidx == ZONELIST_FALLBACK;
 	int node;
 
-	pr_info("Fallback order for Node %d: ", local_node);
+	if (fallback)
+		pr_info("Fallback order for Node %d: ", local_node);
 
 	while ((node = find_next_best_node_in(local_node, &used_mask,
 					      candidates)) >= 0) {
@@ -6069,18 +6071,20 @@ static void build_node_zonelist(pg_data_t *pgdat, const nodemask_t *candidates,
 		 * So adding penalty to the first node in same
 		 * distance group to make it round-robin.
 		 */
-		if (node_distance(local_node, node) !=
+		if (fallback && node_distance(local_node, node) !=
 		    node_distance(local_node, prev_node))
 			node_load[node] += 1;
 
 		zonerefs += build_zonerefs_node(NODE_DATA(node), zonerefs);
-		pr_cont("%d ", node);
+		if (fallback)
+			pr_cont("%d ", node);
 		prev_node = node;
 	}
 
 	zonerefs->zone = NULL;
 	zonerefs->zone_idx = 0;
-	pr_cont("\n");
+	if (fallback)
+		pr_cont("\n");
 }
 
 static void update_policy_zone(pg_data_t *pgdat)
@@ -6093,6 +6097,24 @@ static void update_policy_zone(pg_data_t *pgdat)
 	}
 }
 
+static void build_reclaim_zonelist(pg_data_t *pgdat)
+{
+	struct zonelist *lists = pgdat->node_zonelists;
+
+	/*
+	 * Preserve the exact fallback order when the candidates match: a second
+	 * build reads the node_load penalties the fallback build just added.
+	 */
+	if (nodes_equal(node_states[N_MEMORY_RECLAIM],
+			node_states[N_MEMORY_COMMON])) {
+		lists[ZONELIST_RECLAIM] = lists[ZONELIST_FALLBACK];
+		return;
+	}
+
+	build_node_zonelist(pgdat, &node_states[N_MEMORY_RECLAIM],
+			    ZONELIST_RECLAIM);
+}
+
 static void build_zonelists(pg_data_t *pgdat)
 {
 	int nid = pgdat->node_id;
@@ -6103,6 +6125,8 @@ static void build_zonelists(pg_data_t *pgdat)
 			     node_state(nid, N_MEMORY_COMMON));
 	build_local_zonelist(pgdat, ZONELIST_PRIVATE,
 			     node_state(nid, N_MEMORY_PRIVATE));
+	build_reclaim_zonelist(pgdat);
+
 	if (node_state(nid, N_MEMORY_COMMON))
 		update_policy_zone(pgdat);
 }
diff --git a/mm/vmscan.c b/mm/vmscan.c
index d244e51e4fdd..5b2aa45d00e3 100644
--- a/mm/vmscan.c
+++ b/mm/vmscan.c
@@ -7389,6 +7389,11 @@ unsigned long try_to_free_pages(struct zonelist *zonelist, int order,
 
 #ifdef CONFIG_MEMCG
 
+static struct zonelist *node_reclaim_zonelist(int nid)
+{
+	return &NODE_DATA(nid)->node_zonelists[ZONELIST_RECLAIM];
+}
+
 unsigned long try_to_free_mem_cgroup_pages(struct mem_cgroup *memcg,
 					   unsigned long nr_pages,
 					   gfp_t gfp_mask,
@@ -7411,11 +7416,11 @@ unsigned long try_to_free_mem_cgroup_pages(struct mem_cgroup *memcg,
 		.proactive = !!(reclaim_options & MEMCG_RECLAIM_PROACTIVE),
 	};
 	/*
-	 * Traverse the ZONELIST_FALLBACK zonelist of the current node to put
-	 * equal pressure on all the nodes. This is based on the assumption that
-	 * the reclaim does not bail out early.
+	 * Traverse the ZONELIST_RECLAIM zonelist of the current node to put
+	 * equal pressure on all the reclaim-capable nodes. This is based on
+	 * the assumption that the reclaim does not bail out early.
 	 */
-	struct zonelist *zonelist = node_zonelist(numa_node_id(), sc.gfp_mask);
+	struct zonelist *zonelist = node_reclaim_zonelist(numa_node_id());
 
 	set_task_reclaim_state(current, &sc.reclaim_state);
 	trace_mm_vmscan_memcg_reclaim_begin(&sc, memcg);

-- 
2.56.1

