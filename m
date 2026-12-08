From: Kairui Song <kasong@tencent.com>
Date: Wed, 09 Dec 2026 03:25:20 +0800
Subject: [PATCH RFC 3/9] lib/xarray: track per-slot objcg owners
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-b4-objcg-map-v1-3-a896dc7ca970@tencent.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=9321;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=zGX9DGUInmGpJDVrEFdnFXlwaczq7MS+o2exeRibcBs=;
 b=a8z8buU+oW0HCZNdvj1jyCYdY574CIbD+afa1P4Qb7CZsPxXC/oHZDidbIinA+Em4N0ClwcMf
 BVS7eOIKkrwBWs8CAfD+5rRdLjsG6sfQFDjZrrkP02H0L37KcfNkLi9
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In preparation for dropping memcg and node IDs from page cache shadow
entries, embed struct objcg_map in struct xa_node (576 to 584 bytes under
CONFIG_MEMCG), with the following routines:

- xas_set_objcg() sets or clears the owner across the cursor range
  (using caller-supplied gfp flags and returning -ENOMEM on allocation
  failure so callers decide how to handle OOM), and xas_get_objcg() reads
  the owner under xa_lock or RCU. Root entries without an xa_node
  currently always stay unowned.
- xa_node_clear_objcg() clears the node's objcg map (needed to drop an
  inline default owner once a node no longer holds value entries, e.g.
  mapping->i_pages via xa_update).
- xas_store() clears overwritten non-node slots after publishing the new
  entry, xas_split()/xas_try_split() propagate owners to child nodes and
  clear replaced parent ranges, xas_shrink() retains a node whose lone
  slot 0 entry still has a non-empty objcg_map, and xa_node_free()
  destroys the map on teardown.

Tools headers are also adjusted due to build dependencies.

No behaviour change yet. Users are converted in the following patches.

Signed-off-by: Kairui Song <kasong@tencent.com>
---
 MAINTAINERS                            |  1 +
 include/linux/xarray.h                 | 66 ++++++++++++++++++++++++++++++++++
 lib/xarray.c                           | 31 ++++++++++++++++
 tools/testing/shared/linux/objcg_map.h |  2 ++
 tools/testing/shared/shared.mk         |  1 +
 5 files changed, 101 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index 9bdd35494ada..2f68046b7a98 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -6887,6 +6887,7 @@ F:	tools/testing/selftests/cgroup/memcg_protection.m
 F:	tools/testing/selftests/cgroup/test_hugetlb_memcg.c
 F:	tools/testing/selftests/cgroup/test_kmem.c
 F:	tools/testing/selftests/cgroup/test_memcontrol.c
+F:	tools/testing/shared/linux/objcg_map.h
 
 COREBOOT CFR FIRMWARE ATTRIBUTES DRIVER
 M:	Sean Rhodes <sean@starlabs.systems>
diff --git a/include/linux/xarray.h b/include/linux/xarray.h
index be850174e802..96800c128afa 100644
--- a/include/linux/xarray.h
+++ b/include/linux/xarray.h
@@ -17,6 +17,7 @@
 #include <linux/kconfig.h>
 #include <linux/limits.h>
 #include <linux/lockdep.h>
+#include <linux/objcg_map.h>
 #include <linux/rcupdate.h>
 #include <linux/sched/mm.h>
 #include <linux/spinlock.h>
@@ -1181,6 +1182,7 @@ struct xa_node {
 		unsigned long	tags[XA_MAX_MARKS][XA_MARK_LONGS];
 		unsigned long	marks[XA_MAX_MARKS][XA_MARK_LONGS];
 	};
+	struct objcg_map	objcg_map;	/* Slot owners */
 };
 
 void xa_dump(const struct xarray *);
@@ -1541,6 +1543,70 @@ static inline bool xas_retry(struct xa_state *xas, const void *entry)
 
 void *xas_load(struct xa_state *);
 void *xas_store(struct xa_state *, void *entry);
+
+/**
+ * xas_set_objcg() - Set the objcg owning the slot at @xas.
+ * @xas: XArray operation state (positioned at the target slot).
+ * @objcg: Owning object cgroup, or NULL to clear.
+ * @gfp: Allocation flags if a chain node must be allocated.
+ *
+ * May store @objcg as an inline node-wide default, which callers tracking
+ * value entries clear via xa_node_clear_objcg() once nr_values hits zero.
+ * A root entry without an xa_node stays unowned.
+ *
+ * Context: Caller must hold the xa_lock.
+ * Return: 0 on success, or -ENOMEM on allocation failure.
+ */
+static inline int xas_set_objcg(const struct xa_state *xas,
+				struct obj_cgroup *objcg, gfp_t gfp)
+{
+	struct xa_node *node = xas->xa_node;
+	struct objcg_map *map;
+	unsigned int nr;
+
+	if (!IS_ENABLED(CONFIG_MEMCG) || !xas_is_node(xas))
+		return 0;
+
+	map = &node->objcg_map;
+	nr = xas->xa_sibs + 1;
+	if (objcg && objcg_map_empty(map) && node->nr_values == nr &&
+	    xa_is_value(xa_entry_locked(xas->xa, node, xas->xa_offset))) {
+		objcg_map_set_default(map, objcg);
+		return 0;
+	}
+	objcg_map_clear(map, xas->xa_offset, nr, XA_CHUNK_SIZE);
+	if (!objcg)
+		return 0;
+	return objcg_map_set(map, xas->xa_offset, nr, objcg, XA_CHUNK_SIZE, gfp);
+}
+
+/**
+ * xa_node_clear_objcg() - Destroy the objcg map on an xa_node.
+ * @node: XArray node.
+ *
+ * Context: Caller must hold the xa_lock.
+ */
+static inline void xa_node_clear_objcg(struct xa_node *node)
+{
+	objcg_map_destroy(&node->objcg_map, XA_CHUNK_SIZE);
+}
+
+/**
+ * xas_get_objcg() - Get the cgroup owning the slot at the current cursor.
+ * @xas: XArray operation state.
+ *
+ * Context: Any context. The caller must hold xa_lock or rcu_read_lock(),
+ * and the returned pointer is valid only while that lock is held.
+ * Return: The owning object cgroup, or NULL if none is recorded. If a
+ * default owner is set on the node, unset slots return that default.
+ */
+static inline struct obj_cgroup *xas_get_objcg(const struct xa_state *xas)
+{
+	if (IS_ENABLED(CONFIG_MEMCG) && xas_is_node(xas))
+		return objcg_map_get(&xas->xa_node->objcg_map, xas->xa_offset);
+	return NULL;
+}
+
 void *xas_find(struct xa_state *, unsigned long max);
 void *xas_find_conflict(struct xa_state *);
 
diff --git a/lib/xarray.c b/lib/xarray.c
index 8c09f6c6cd8f..58a1a4d32b89 100644
--- a/lib/xarray.c
+++ b/lib/xarray.c
@@ -253,9 +253,20 @@ EXPORT_SYMBOL_GPL(xas_load);
 
 #define XA_RCU_FREE	((struct xarray *)1)
 
+/* Populate a split child node's objcg_map with the parent slot's owner. */
+static inline void node_copy_objcg(struct xa_node *node, unsigned int offset,
+				   struct xa_node *child)
+{
+	struct obj_cgroup *objcg = objcg_map_get(&node->objcg_map, offset);
+
+	if (objcg)
+		objcg_map_set_default(&child->objcg_map, objcg);
+}
+
 static void xa_node_free(struct xa_node *node)
 {
 	XA_NODE_BUG_ON(node, !list_empty(&node->private_list));
+	objcg_map_destroy(&node->objcg_map, XA_CHUNK_SIZE);
 	node->array = XA_RCU_FREE;
 	call_rcu(&node->rcu_head, radix_tree_node_rcu_free);
 }
@@ -460,6 +471,9 @@ static void xas_shrink(struct xa_state *xas)
 			break;
 		if (!xa_is_node(entry) && node->shift)
 			break;
+		/* Keep the node so slot 0 does not lose its owner. */
+		if (!xa_is_node(entry) && !objcg_map_empty(&node->objcg_map))
+			break;
 		if (xa_zero_busy(xa))
 			entry = xa_zero_to_null(entry);
 		xas->xa_node = XAS_BOUNDS;
@@ -835,6 +849,9 @@ void *xas_store(struct xa_state *xas, void *entry)
 			xas_free_nodes(xas, xa_to_node(next));
 		if (!node)
 			break;
+		/* Clear ownership of replaced entry and its siblings. */
+		if (first && !xa_is_node(first))
+			objcg_map_clear(&node->objcg_map, offset, 1, XA_CHUNK_SIZE);
 		count += !next - !entry;
 		values += !xa_is_value(first) - !value;
 		if (entry) {
@@ -1120,6 +1137,9 @@ void xas_split(struct xa_state *xas, void *entry, unsigned int order)
 			RCU_INIT_POINTER(child->parent, node);
 			node_set_marks(node, offset, child, xas->xa_sibs,
 					marks);
+			/* Inherit parent owner before publishing child. */
+			if (curr && entry)
+				node_copy_objcg(node, offset, child);
 			rcu_assign_pointer(node->slots[offset],
 					xa_mk_node(child));
 			if (xa_is_value(curr))
@@ -1139,6 +1159,10 @@ void xas_split(struct xa_state *xas, void *entry, unsigned int order)
 	} while (offset-- > xas->xa_offset);
 
 	node->nr_values += values;
+	/* Drop parent owners moved to child nodes or cleared to NULL. */
+	if (curr && (xas->xa_shift < node->shift || !entry))
+		objcg_map_clear(&node->objcg_map, xas->xa_offset, sibs + 1,
+				XA_CHUNK_SIZE);
 	xas_update(xas, node);
 }
 EXPORT_SYMBOL_GPL(xas_split);
@@ -1240,6 +1264,9 @@ void xas_try_split(struct xa_state *xas, void *entry, unsigned int order)
 		RCU_INIT_POINTER(child->parent, node);
 		node_set_marks(node, offset, child, xas->xa_sibs,
 				marks);
+		/* Inherit parent owner before publishing child. */
+		if (curr && entry)
+			node_copy_objcg(node, offset, child);
 		rcu_assign_pointer(node->slots[offset],
 				xa_mk_node(child));
 		if (xa_is_value(curr))
@@ -1261,6 +1288,10 @@ void xas_try_split(struct xa_state *xas, void *entry, unsigned int order)
 	}
 
 	node->nr_values += values;
+	/* Drop parent owners moved to child nodes or cleared to NULL. */
+	if (curr && (xas->xa_shift < node->shift || !entry))
+		objcg_map_clear(&node->objcg_map, xas->xa_offset, sibs + 1,
+				XA_CHUNK_SIZE);
 	xas_update(xas, node);
 }
 EXPORT_SYMBOL_GPL(xas_try_split);
diff --git a/tools/testing/shared/linux/objcg_map.h b/tools/testing/shared/linux/objcg_map.h
new file mode 100644
index 000000000000..9c3c9c8d7451
--- /dev/null
+++ b/tools/testing/shared/linux/objcg_map.h
@@ -0,0 +1,2 @@
+/* SPDX-License-Identifier: GPL-2.0 */
+#include "../../../../include/linux/objcg_map.h"
diff --git a/tools/testing/shared/shared.mk b/tools/testing/shared/shared.mk
index 5bcdf26c8a9d..9f76d9bbc217 100644
--- a/tools/testing/shared/shared.mk
+++ b/tools/testing/shared/shared.mk
@@ -15,6 +15,7 @@ SHARED_DEPS = Makefile ../shared/shared.mk ../shared/*.h generated/map-shift.h \
 	../../include/linux/*.h \
 	../../include/asm/*.h \
 	../../arch/$(SRCARCH)/include/asm/*.h \
+	../../../include/linux/objcg_map.h \
 	../../../include/linux/xarray.h \
 	../../../include/linux/maple_tree.h \
 	../../../include/linux/radix-tree.h \

-- 
2.56.1

