From: "Gregory Price (Meta)" <gourry@gourry.net>
Date: Fri, 11 Dec 2026 02:05:29 -0500
Subject: [PATCH v7 43/65] mm: fail private placement on exhaustion instead
 of OOM killing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-private-numa-nodes-v7-43-1be29f58c80f@gourry.net>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972717; l=4477;
 i=gourry@gourry.net; s=20261120; h=from:subject:message-id;
 bh=F0/B3EEdrnaJJVuqxfqZUnDifFWWead7crUTJFXpsIk=;
 b=1ZhAa/g3FSIhf84aGhVNipkQ4EhSVRahcKxNLkJn9TeFmo/7zeMgEVW/Xa7fPwD5scnc6NLzy
 0awwOR8NjYnAx00UdOJU9gNPtLewtnE2+EPMgnEmf2UX3bxOXf+C4lO
X-Developer-Key: i=gourry@gourry.net; a=ed25519;
 pk=BZWDlx4htkR5KcvGjGtSDfx1tM0E5dlyBR43FEhjWVc=
X-Endpoint-Received: by B4 Relay for gourry@gourry.net/20261120 with auth_id=1586
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Exhausting a private pool does not indicate system-wide pressure. The
faulting task need not own the pages that filled the node, and killing
it need not release any of those pages.

Skip global OOM selection for private allocations and SIGBUS userland
faults that would have otherwise caused an OOM.

Kernel callers, including GUP and unshare, operate normally.

Signed-off-by: Gregory Price (Meta) <gourry@gourry.net>
---
 include/linux/sched.h |  1 +
 mm/internal.h         | 22 ++++++++++++++++++++++
 mm/memory.c           |  6 +++++-
 mm/page_alloc.c       |  7 +++++++
 mm/swap_state.c       |  3 +++
 5 files changed, 38 insertions(+), 1 deletion(-)

diff --git a/include/linux/sched.h b/include/linux/sched.h
index adde12445b41..97f2ef76c454 100644
--- a/include/linux/sched.h
+++ b/include/linux/sched.h
@@ -1387,6 +1387,7 @@ struct task_struct {
 	short				il_prev;
 	u8				il_weight;
 	short				pref_node_fork;
+	bool				private_alloc_failed;
 #endif
 #ifdef CONFIG_NUMA_BALANCING
 	int				numa_scan_seq;
diff --git a/mm/internal.h b/mm/internal.h
index 3113e10f6fc0..ac7bc0873ff4 100644
--- a/mm/internal.h
+++ b/mm/internal.h
@@ -66,6 +66,28 @@ bool madvise_free_try_prepare_folio(struct folio *folio, int nr_mappings);
 void node_set_memory_state(int nid, unsigned long features);
 void node_clear_memory_state(int nid);
 
+#ifdef CONFIG_NUMA
+static inline bool private_alloc_failed(void)
+{
+	return current->private_alloc_failed;
+}
+
+static inline void set_private_alloc_failed(bool failed)
+{
+	if (in_task())
+		current->private_alloc_failed = failed;
+}
+#else
+static inline bool private_alloc_failed(void)
+{
+	return false;
+}
+
+static inline void set_private_alloc_failed(bool failed)
+{
+}
+#endif
+
 /*
  * Common memory is available to generic MM services. ZONE_DEVICE folios do
  * not qualify even when their NUMA node is common.
diff --git a/mm/memory.c b/mm/memory.c
index 124b816b066c..17f41078b652 100644
--- a/mm/memory.c
+++ b/mm/memory.c
@@ -7010,8 +7010,10 @@ vm_fault_t handle_mm_fault(struct vm_area_struct *vma, unsigned long address,
 	 * Enable the memcg OOM handling for faults triggered in user
 	 * space.  Kernel faults are handled more gracefully.
 	 */
-	if (flags & FAULT_FLAG_USER)
+	if (flags & FAULT_FLAG_USER) {
 		mem_cgroup_enter_user_fault();
+		set_private_alloc_failed(false);
+	}
 
 	lru_gen_enter_fault(vma);
 
@@ -7038,6 +7040,8 @@ vm_fault_t handle_mm_fault(struct vm_area_struct *vma, unsigned long address,
 
 	if (flags & FAULT_FLAG_USER) {
 		mem_cgroup_exit_user_fault();
+		if (unlikely(ret & VM_FAULT_OOM) && private_alloc_failed())
+			ret = (ret & ~VM_FAULT_OOM) | VM_FAULT_SIGBUS;
 		/*
 		 * The task may have entered a memcg OOM situation but
 		 * if the allocation error was handled gracefully (no
diff --git a/mm/page_alloc.c b/mm/page_alloc.c
index 49fef3a6acfe..927059cdcffc 100644
--- a/mm/page_alloc.c
+++ b/mm/page_alloc.c
@@ -4147,6 +4147,10 @@ __alloc_pages_may_oom(gfp_t gfp_mask, unsigned int order,
 	 * failures more gracefully we should just bail out here.
 	 */
 
+	/* Exhausting a private pool is not a system OOM. */
+	if (unlikely(ac->alloc_flags & ALLOC_ZONELIST_PRIVATE))
+		goto out;
+
 	/* Exhausted what can be done so it's blame time */
 	if (out_of_memory(&oc) ||
 	    WARN_ON_ONCE_GFP(gfp_mask & __GFP_NOFAIL, gfp_mask)) {
@@ -5190,6 +5194,9 @@ __alloc_pages_slowpath(gfp_t gfp_mask, unsigned int order,
 fail:
 	warn_alloc(gfp_mask, ac->nodemask,
 			"page allocation failure: order:%u", order);
+	/* Larger fault allocations can fall back to order 0. */
+	if (!order && (ac->alloc_flags & ALLOC_ZONELIST_PRIVATE))
+		set_private_alloc_failed(true);
 got_pg:
 	/* A rebuild during the walk may have handed out an ineligible zone. */
 	if (page && check_retry_zonelist(zonelist_iter_cookie)) {
diff --git a/mm/swap_state.c b/mm/swap_state.c
index 886b58bea86b..0ef795df4418 100644
--- a/mm/swap_state.c
+++ b/mm/swap_state.c
@@ -802,6 +802,9 @@ static struct folio *swap_cache_read_folio_sync(swp_entry_t entry, gfp_t gfp,
 	struct swap_io_ctx ctx = {};
 	struct folio *folio;
 
+	/* A failure reading a neighbor must not decide the fault. */
+	if (unlikely(private_alloc_failed()))
+		set_private_alloc_failed(false);
 	folio = swap_cache_read_folio(&ctx, entry, gfp, mpol, ilx, false);
 	swap_read_submit(&ctx);
 	return folio;

-- 
2.56.1

