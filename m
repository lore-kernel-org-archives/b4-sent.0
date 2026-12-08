From: Kairui Song <kasong@tencent.com>
Subject: [PATCH RFC 0/9] mm: introduce objcg map to lift the 64K memcg
 limit and shrink swap metadata
Date: Wed, 09 Dec 2026 03:25:17 +0800
Message-Id: <20261209-b4-objcg-map-v1-0-a896dc7ca970@tencent.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwMT3SQT3fykrOR03dzEAl1LMzMzy0QDUwszQzMloJaCotS0zAqwcdF
 KQW7OSrEQweLSpKzU5BKQQUq1tQC73oJYdQAAAA==
X-Change-ID: 20261204-b4-objcg-map-96669a058616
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796757933; l=9136;
 i=kasong@tencent.com; s=kasong-sign-tencent; h=from:subject:message-id;
 bh=vEvoNXbKQgVN+eWyb0+hmtglSjKo/J5z3YYDoeBlIB4=;
 b=eLd5I9mRddX3D9WiidFlLA02j4TwAcswEnIY37ofx8zq+edDjd9X0696N9Rj29Ffn+wm2hsEf
 iQ/jodjBzZxAnE84B+v0FNy53vYkHw7QyVjol1PlJ2zJc9XRdPotXpK
X-Developer-Key: i=kasong@tencent.com; a=ed25519;
 pk=kCdoBuwrYph+KrkJnrr7Sm1pwwhGDdZKcKrqiK8Y1mI=
X-Endpoint-Received: by B4 Relay for kasong@tencent.com/kasong-sign-tencent with auth_id=562
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series introduces a per-container objcg ownership map (objcg_map),
killing several birds with one stone.

1. Shrinks swap metadata from 10 bytes to ~8.20 bytes/slot in the common
   case (96 B per 512-slot cluster vs the 1 KiB swap_memcg_table),
   cutting swap slab SUnreclaim by 55.5%.

2. Lifts the 64K memcg-per-machine limit and fixes memcg creation
   failures when swapped-out shmem or anon pages pin dying 16-bit memcg
   IDs until the ID space runs dry, no more -EBUSY, we can have >64K
   memcg now.

   Verified with 67,000 swap-pinned memcgs, whereas baseline fails with
   -EBUSY at 65,496.

3. Frees up to 26 hard-coded bits wasted in every workingset shadow
   (16-bit memcg ID + up to 10-bit node ID), giving 61-bit file / 56-bit
   anon timestamps on 64-bit and removing bucket_order coarsening.

4. Deletes the private memcg ID space.

5. Memory usage is lower in optimal cases, keeps end-to-end throughput
   neutral or slightly better (kbuild -1.2% real time, Valkey +0.8%
   plain GET / +1.4% BGSAVE GET RPS), while speeding up 8-cgroup swap
   (-2.3% in / -5.4% out real time), and 1,000-cgroup churn (-5.8% real
   time) by avoiding private-ID XArray lookups and per-page ID refcounts.

Unlike my previous attempt [1], eviction memcg and owner memcg are
kept completely separate, preserving existing refault and cgroup semantics
(aside from the single-page root edge case noted below). This also kills
the 64K memcg limitation and improves performance, so it is generic
infrastructure.

This also enables the combination of refault distance with MGLRU's gen
number, as now we have enough bits in shadow to store many more info
now, which is also the planned next step [2].

The main tradeoff is if a xa_node or swap cluster is shared by many
cgroups, the memory usage will be higher. And xa_node is a little bit
larger by default. It should be under control, and could be shrinked
later, see the sections below.

Design overview (See patch 1 for more detail)
---------------------------------------------

Page cache shadow entries and swap slots both need to track a memory
cgroup reference (for refault evaluation and swap ownership). Today
that requires a dedicated 16-bit private memcg ID table per swap cluster
plus up to 26 bits packed into every shadow entry (memcg ID and node
ID), causing all the limitations above. Replacing that swap table
naively with an array of memcg pointers would cost 8 bytes per slot.

Instead of storing this info per slot, each fixed-size container embeds
a single 8-byte tagged __rcu pointer (map->head in struct objcg_map) that
chains a set of nodes (each node also holds a pointer to the next) in
one of four states:

- Empty (NULL): zero allocation, can be the head or end of the chain.
  When set as the head, the container has no objcg owner.
- Inline default node (__OBJCG_MAP_DEFAULT): a struct obj_cgroup pointer
  tagged and stored inline, can be the head or end of the chain. When
  set as the head, the container is owned solely by this objcg. When
  set as the end of the chain, any slot without an owner in a preceding
  node falls back to this objcg.
- Bitmap node (struct objcg_map_node): an objcg pointer and a flexible
  bitmap. Each set bit indicates that the corresponding slot in the
  container is owned by that objcg.
- Flat pointer array (__OBJCG_MAP_ARRAY, struct objcg_map_array):
  best-effort O(1) fallback promoted once a chain reaches a certain
  length (max(8, nbits / 32)), since an overly long chain wastes memory
  and lookup efficiency compared to a plain array.

Depending on the tail terminator, objcg_map supports sparse mode (NULL
tail, used by swap clusters needing per-slot presence) and default-owner
mode (seeded via objcg_map_set_default(), used by xa_nodes with external
occupancy tracking and teardown on nr_values == 0).

Performance and memory results
------------------------------

Measured on aarch64 (12 vCPU, 2 GiB RAM, 8 GiB zram) using alternating
fresh-boot A/B pairs (5 pairs for microbenchmarks, 2 pairs ABBA for
Valkey and kbuild), average result:

- Memory (4 GiB swap, 2,048 clusters):
  - kmalloc-1k (swap_memcg_table): +2,048 kB -> 0 kB (-100.0%, 5/5)
  - kmalloc-96 (objcg_map_node):   0 kB      -> +196 kB
  - Net SUnreclaim delta:          +3,265 kB -> +1,454 kB (-55.5%, 5/5)
  - Struct sizes: struct obj_cgroup shrinks to 48 B, and struct
    mem_cgroup drops private_id and private_id_objcg.

- Microbenchmarks (swap & shadow, measuring real time):
  - 8-cgroup swap:        in -2.3%, out -5.4%
  - 1,000-cgroup churn:   224.7 -> 211.7 us/cg (-5.8%)

- Valkey (2.4 GB dataset in 2 GB RAM + 8 GB zram):
  - Plain GET (median):  583.3k -> 587.7k RPS (+0.8%)
  - BGSAVE GET (median): 415.3k -> 421.1k RPS (+1.4%, p99 3.68 -> 3.18ms)
  - 2.4 GB RDB load:     3.33s  -> 3.75s (one 4.18s outlier vs 3.32s)

- Build kernel (-j12 tinyconfig in a 512M memcg, 5 builds average):
  Before: 44.43s
  After:  43.91s (-1.2%)

Performance stays neutral to slightly better, while cutting swap slab
memory usage significantly.

Potential side effects and todo (and why they are under control)
----------------------------------------------------------------

- While shrinking struct obj_cgroup to 48 bytes, struct xa_node grows by
  8 bytes (576 -> 584 B under CONFIG_MEMCG). This can likely be reclaimed
  in follow-up work by unioning fields not needed together, avoiding the
  extra space for non-page-cache XArrays, or removing deprecated fields.
- Heavily shared containers: if many cgroups interleave slots in one
  xa_node or swap cluster, a chain would degrade linearly in both time
  and space. Promoting to __OBJCG_MAP_ARRAY caps lookup latency at O(1)
  and worst-case memory at 544 B per xa_node (kmalloc-1k) / 4,128 B per
  swap cluster (kmalloc-8k), which seems a reasonable ceiling when many
  cgroups actively share a single container.
- Allocation failure (-ENOMEM): __swap_cgroup_set() rolls back cleanly
  and returns -ENOMEM so swap charging can undo the slot. Array
  promotion uses GFP_NOWAIT | __GFP_NORETRY | __GFP_NOMEMALLOC and falls
  back to prepending a small chain node (40 B for xa_node, 96 B for
  swap) on failure. Only if that also fails is a shadow dropped to NULL
  or an empty placeholder rather than misattributed.
- Single-page root entries: a lone order-0 page-cache shadow at index 0
  stored directly in xa_head (no xa_node) is kept without an owner.
  This can be handled in a follow-up version without growing struct
  inode/xarray by reusing mapping->host's existing slab obj_cgroup (or
  something else?) when it matches the eviction objcg, flagged by a
  shadow bit or falling back to a height-1 xa_node on mismatch.
- The SHADOW_VALID_SHIFT part may also be dropped later by tweaking
  swap table a bit.

Link: https://lore.kernel.org/linux-mm/20260220-swap-table-p4-v1-0-104795d19815@tencent.com/ [1]
Link: https://lore.kernel.org/all/CAMgjq7Deg+VT8SuGArC-BFF43E2_tKbrvsf=pbdaJBR3RAqp8Q@mail.gmail.com/ [2]
---
Kairui Song (9):
      mm/memcontrol: introduce objcg map
      mm/memcontrol: record the NUMA node of each obj_cgroup
      lib/xarray: track per-slot objcg owners
      mm/swap: replace the per-cluster memcg id table with objcg_map
      mm/workingset: hand the eviction objcg to the shadow container
      mm/swap: keep an exception objcg_map for shadow eviction cgroups
      mm/filemap: skip retrieving shadow when __GFP_WRITE is set
      mm/workingset: drop the memcg ID and node ID from shadow entries
      mm/memcontrol: remove the private memcg ID space

 MAINTAINERS                            |   3 +
 include/linux/memcontrol.h             |  96 +++++----
 include/linux/objcg_map.h              | 238 ++++++++++++++++++++++
 include/linux/pagemap.h                |   6 +-
 include/linux/swap.h                   |   8 +-
 include/linux/xarray.h                 |  66 ++++++
 lib/xarray.c                           |  31 +++
 mm/Makefile                            |   2 +-
 mm/filemap.c                           |  67 +++---
 mm/internal.h                          |  53 ++++-
 mm/memcontrol-v1.c                     |  28 ++-
 mm/memcontrol-v1.h                     |   7 -
 mm/memcontrol.c                        | 199 ++----------------
 mm/objcg_map.c                         | 362 +++++++++++++++++++++++++++++++++
 mm/swap.h                              |  22 +-
 mm/swap_state.c                        | 148 +++++++++-----
 mm/swap_table.h                        |  78 ++-----
 mm/swapfile.c                          |  54 ++---
 mm/vmscan.c                            |  11 +-
 mm/workingset.c                        | 232 +++++++++++----------
 tools/testing/shared/linux/objcg_map.h |   2 +
 tools/testing/shared/shared.mk         |   1 +
 22 files changed, 1168 insertions(+), 546 deletions(-)
---
base-commit: 6e088131615932d9434d443b97ec29084b5e96c5
change-id: 20261204-b4-objcg-map-96669a058616

Best regards,
--  
Kairui Song <kasong@tencent.com>

