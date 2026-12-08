From: Kairui Song <kasong@tencent.com>
Date: Wed, 09 Dec 2026 03:25:19 +0800
Subject: [PATCH RFC 2/9] mm/memcontrol: record the NUMA node of each
 obj_cgroup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-objcg-map-v1-2-a896dc7ca970@tencent.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=2719;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=k7qmOJKpy1GKa55Y/dGGez/BPoF8h6O8ZibuzvPgk90=;
 b=KlCIecOGF7Lj/ZxxxKQ+0zDXbhiduWtk/AnBpwBbVstMa+gQdXU8xjrNajqeHjqAcP+5xHPct
 ZClkgtY1LjqADHJriLCorMQu3fzWoyA6kO5tpocrSQ/PvN7YhFHUXzu
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Each obj_cgroup is allocated per (memcg, node), so it can identify both
the memcg and its lruvec directly without a NODE_DATA() lookup.

In preparation for tracking shadow ownership with obj_cgroup instead of
packing memcg and node IDs into shadow entries, store nid alongside
is_root in struct obj_cgroup and add a helper to resolve an objcg straight
to its lruvec.

No behaviour change.

Signed-off-by: Kairui Song <kasong@tencent.com>
---
 include/linux/memcontrol.h | 28 +++++++++++++++++++++++++++-
 mm/memcontrol.c            |  2 ++
 2 files changed, 29 insertions(+), 1 deletion(-)

diff --git a/include/linux/memcontrol.h b/include/linux/memcontrol.h
index 506a8b0174f9..7b5a336f536e 100644
--- a/include/linux/memcontrol.h
+++ b/include/linux/memcontrol.h
@@ -188,11 +188,12 @@ struct obj_cgroup {
 	struct mem_cgroup *memcg;
 	atomic_t nr_charged_bytes;
 	refcount_t private_id_ref;
+	s16 nid;
+	bool is_root;
 	union {
 		struct list_head list; /* protected by objcg_lock */
 		struct rcu_head rcu;
 	};
-	bool is_root;
 };
 
 /*
@@ -410,6 +411,26 @@ static inline struct mem_cgroup *obj_cgroup_memcg(const struct obj_cgroup *objcg
 	return objcg ? READ_ONCE(objcg->memcg) : NULL;
 }
 
+/*
+ * Return the lruvec of @objcg if it is still the active objcg of its memcg
+ * on its node (not reparented to an ancestor after offlining), or NULL.
+ * Caller must hold rcu_read_lock().
+ */
+static inline struct lruvec *obj_cgroup_lruvec(const struct obj_cgroup *objcg)
+{
+	struct mem_cgroup *memcg = obj_cgroup_memcg(objcg);
+	struct mem_cgroup_per_node *pn;
+
+	if (!memcg)
+		return NULL;
+
+	pn = memcg->nodeinfo[objcg->nid];
+	if (rcu_dereference(pn->objcg) != objcg)
+		return NULL;
+
+	return &pn->lruvec;
+}
+
 /*
  * folio_objcg - get the object cgroup associated with a folio.
  * @folio: Pointer to the folio.
@@ -1131,6 +1152,11 @@ static inline bool obj_cgroup_is_root(const struct obj_cgroup *objcg)
 	return true;
 }
 
+static inline struct lruvec *obj_cgroup_lruvec(const struct obj_cgroup *objcg)
+{
+	return NULL;
+}
+
 static inline bool mem_cgroup_disabled(void)
 {
 	return true;
diff --git a/mm/memcontrol.c b/mm/memcontrol.c
index 3d040fea074a..b1fe07513e5e 100644
--- a/mm/memcontrol.c
+++ b/mm/memcontrol.c
@@ -4460,7 +4460,9 @@ static int mem_cgroup_css_online(struct cgroup_subsys_state *css)
 		if (unlikely(mem_cgroup_is_root(memcg)))
 			objcg->is_root = true;
 
+		BUILD_BUG_ON(MAX_NUMNODES > S16_MAX);
 		objcg->memcg = memcg;
+		objcg->nid = nid;
 		rcu_assign_pointer(memcg->nodeinfo[nid]->objcg, objcg);
 		obj_cgroup_get(objcg);
 		memcg->nodeinfo[nid]->orig_objcg = objcg;

-- 
2.56.1

