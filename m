From: "Gregory Price (Meta)" <gourry@gourry.net>
Subject: [PATCH v7 00/65] Private NUMA nodes
Date: Fri, 11 Dec 2026 02:04:46 -0500
Message-Id: <20261211-private-numa-nodes-v7-0-1be29f58c80f@gourry.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBG4avIrDugEUzpVUoXE/O3nUKjZFQE8
 e7Gdvkt3tvIkBVGt2qjjEVNh1TgLxX1b0kvsMZicrXrGtfUPGZdZAKn+SuchghjwLcxdBKv4qm
 EY8ZT19/0/vjb5vBBP50n2vcDG4xbSXYAAAA=
X-Change-ID: 20261210-private-numa-nodes-ee73db6ad8a7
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
 linux-kselftest@vger.kernel.org, 
 Brendan Jackman <brendan.jackman@google.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796972715; l=27489;
 i=gourry@gourry.net; s=20261120; h=from:subject:message-id;
 bh=En7tlLDwmiOs723YKRx8hISVpQA8aPc1QX73G+OcM7Y=;
 b=BzYyozum2jJSW5YFlRHsOVCONR7FsMapWssImmF6zhBpKShWtARlbRA5+r2oQ8vE/Zigf61XV
 xuAFmU4IYGLAT+YAMqF9dsbFBQLMWBk1soZSMtbahsoPpuTk0TYfqIV
X-Developer-Key: i=gourry@gourry.net; a=ed25519;
 pk=BZWDlx4htkR5KcvGjGtSDfx1tM0E5dlyBR43FEhjWVc=
X-Endpoint-Received: by B4 Relay for gourry@gourry.net/20261120 with auth_id=1586
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is v7 of the Private NUMA node series. The series falls into four
parts, each building on the one before:

   1-18  mm: introduce N_MEMORY_COMMON
  19-27  restrict MM services that touch existing memory to common memory
  28-45  N_MEMORY_PRIVATE, kept out of cpusets, mempolicy, accounting
         and the page allocator's ordinary paths
  46-65  private node features, memory hotplug of private memory,
         dax/kmem private mode, selftests and documentation

Patches 1-27 can be reviewed and merged on their own. Without private
nodes, these patches otherwise preserve existing system behavior.

Motivation
==========

Some memory should be visible as a NUMA node without becoming part of
the general allocation pool: HBM, coherent GPU or accelerator memory,
or device memory a driver hands out itself.

Today such memory is either ordinary System RAM, where any allocation
can fall back onto it and every MM service manages it, or ZONE_DEVICE,
where the buddy allocator and the MM services are not available at all.

Private nodes sit in between. Their memory is managed by the buddy
allocator, but ordinary allocations never land on it, and generic MM
services leave it alone unless the node opts back in.

Node State Model
================

Today, N_MEMORY is a singular node state that means both "this node
has memory" and "linux/mm manages that memory. Splitting these two
properties up gives us the useful property of: "This node has memory
not managed by mm/".

The node state model becomes:

N_MEMORY:
    the node has memory - used to manage structural meta-data
    about the node (e.g. allocate pgdats).

N_MEMORY_COMMON:
   the node is common pool memory managed by mm/ and may be used
   for arbitrary allocations (subject to zone and gfp rules).

N_MEMORY_PRIVATE:
   the node is private memory, which is only reached via an explicit
   placement request. The memory is still allocated via the buddy
   allocator, but fallback allocations can never occur here and
   services in mm/ never touch these folios (similar to ZONE_DEVICE).

N_MEMORY = N_MEMORY_COMMON + N_MEMORY_PRIVATE

COMMON and PRIVATE are disjoint (prior versions attemped to make
N_MEMORY and N_MEMORY_PRIVATE disjoint, but this was significantly
more disruptive and required much more special-casing).

The allocation control comes from the zonelists: a private node is
on no fallback zonelist and has an empty __GFP_THISNODE zonelist.
It is reached only through its own private zonelist.  This prevents
incidental allocation (if the buddy hands it out, the caller explicit
asked for it).

Services that walk existing folios check folio_is_common_memory()
where they already skip ZONE_DEVICE.

Later we add feature bits and node states (N_MEMORY_RECLAIM,
N_MEMORY_COMPACTION, N_MEMORY_MEMPOLICY) which allows private node
owners to opt their memory back into mm/ services.

Feature bits are written in terms of the service (N_MEMORY_RECLAIM),
so that those services don't need to know about private nodes, they
only need to know "what is the set of nodes my service manages".

The node state use / filtering model goes as such:
 1) If you're walking the normal zonelists, it's filtered by nature
    of private nodes not being in the fallback zonelists.

 2) nodelist walkers should use N_MEMORY_COMMON in most cases if
    touching memory or deciding where to allocator from. If managing
    meta-data about nodes (pgdat, accounting) then N_MEMORY may be
    appropriate.

 3) When walking structures to operate on folios / pages, check
    page_is_common_memory() or folio_is_common_memory()

    *_is_common_memory() checks replace *_is_zone_device() checks,
    and check for zone_device as part of the check (zone device is
    also not common memory!).

 4) If the service allows private memory interactions, use the
    N_MEMORY_<FEATURE> bit corresponding to the service.  Otherwise
    using N_MEMORY_COMMON takes care of opting out.

N_MEMORY_COMMON (patches 1-18)
==============================

N_MEMORY has two meanings today:
  1) this node has memory
  2) ordinary allocations and MM services can use this node's memory

The two are the same today. They stop being the same once a NUMA node
with memory isn't part of the general allocation pool.

N_MEMORY_COMMON takes the second meaning, and the N_MEMORY users that
mean it are converted. N_MEMORY continues reporting memory topology.

The rule for choosing between them:

 N_MEMORY         the node has memory: topology, per-node metadata and
                  statistics, cpuset.mems.
 N_MEMORY_COMMON  ordinary allocations or a kernel service may use the
                  node's memory: zonelists, allocation and migration
                  targets, per-node service threads, and sizing or
                  accounting meant for ordinary allocations.

Code that walks the existing zonelist needs no check. The zonelists
are built from N_MEMORY_COMMON, so they already hold only memory the
allocation may use.

Unless a system actually has a private node, N_MEMORY and
N_MEMORY_COMMON are the same set, so behavior should be unchanged.

  1-3   node-state helpers, N_MEMORY_COMMON itself, and the
        `has_common_memory` sysfs ABI.
  4     zonelists: the fallback lists hold common nodes, and a node's
        __GFP_THISNODE list is built only for a common node
  5-11  allocation and migration targets
  12-13 kswapd and kcompactd
  14-18 sizing and accounting meant for ordinary allocations

has_common_memory lists the same nodes as has_memory until memory
outside N_MEMORY_COMMON exists. It is added now so that userspace, such
as libnuma, can start choosing allocation targets from it, and so that
the meaning is fixed before anything makes the two lists differ.

MM services that touch existing memory (patches 19-27)
======================================================

Patches 1-18 decide where memory comes from: zonelists, allocation
targets and per-node services follow N_MEMORY_COMMON.

Some MM services instead reach memory that already exists:
  through page tables:
    - KSM, khugepaged, NUMA hinting, madvise, mbind(),
      migrate_pages(), move_pages())

  through physical addresses:
    - DAMON, pfn walkers

  through the free lists:
    - free page reporting

Walkers (pt, pfn) skip ZONE_DEVICE folios with folio_is_zone_device()
and page_is_zone_device().

Patch 19 generalizes those checks into folio_is_common_memory() and
page_is_common_memory(), which reject ZONE_DEVICE folios and folios
on a node outside N_MEMORY_COMMON.

The rule: a service that walks folios checks folio_is_common_memory()
where it would otherwise have checked folio_is_zone_device().

The avoids the need to add new hooks, and simply reuses the places
that already opt out of touching ZONE_DEVICE.

Patches:
  19     folio_is_common_memory() and page_is_common_memory()

  20-26  ZONE_DEVICE checks in folio-walking services become
         page/folio_is_common_memory(). One component per patch.

  27     free page reporting reports only zones on common nodes, so
         free private memory is never handed to the hypervisor

N_MEMORY_PRIVATE (patches 28-45)
================================

A private node has online System RAM that ordinary allocations
do not use and MM services leave alone, so neither an allocation that
names no node (-1) nor a node-local kernel allocation can land on it.

This is done by adding N_MEMORY_PRIVATE and allowing N_MEMORY and
N_MEMORY_COMMON to have different sets of nodes.

Most of these patches add the explicit opt-outs that the N_MEMORY to
N_MEMORY_COMMON conversion did not cover, largely concentrated in
cpuset, mempolicy and migration.

In the page allocator, each node gets a private zonelist holding its
own zones only if it is private. MM code reaches private memory only
through that zonelist (ALLOC_ZONELIST_PRIVATE plus a nodemask naming
that node).

Some corner conditions and specific notes:

Exhausting an eligible private pool fails the allocation instead of
invoking the global OOM killer. (similar to __GFP_THISNODE).

 - A user fault whose required page allocation fails for that reason
   gets SIGBUS;

 - kernel callers must manage the allocation error.

 - Memcg charge failures keep their own handling.

A non-strict private request whose node becomes ineligible (hotunplug)
can relax onto common memory.  This is similar to a mempolicy nodemask
no longer intersecting its task's cpuset at allocation time - the
loosening is required to make forward progress instead of livelock.

Private memory holds no emergency reserve: a private request implies
__GFP_NOMEMALLOC, and private zones have a minimum watermark of 0.
Since this is not system memory that carries special failure and oom
behavior, there's no reason not to allow full usage of the node.

Nothing in patches 28-45 actually creates a private memory node.

Memory hotplug of private memory, with dax/kmem as its first user,
comes in patches 60-61, after the feature bits that let a private node
opt into reclaim, compaction and userspace placement.

  28-29 N_MEMORY_PRIVATE, exported as has_private_memory.
        A per-node feature mask on the pgdat.

  30-31 accounting: exclude private memory from the system totals
        (MemTotal, MemFree, the commit limit) and from the common
        auto-movable ratio

  32-36 cpusets and mempolicy: private nodes are inherited only on
        request, never rebound onto, never spread over, and never
        migrate_pages() destinations

  37    explicit reclaim and compaction requests refuse private nodes

  38-45 page allocator:

        38-39 the reserves and watermarks, and contiguous allocation,
              skip/refuse private memory

        40-41 the private zonelist and its selection by MM callers,
              which also denies a private request emergency reserves

        42    a private request whose node becomes ineligible relaxes
              onto common memory to ensure forward progress

        43    exhausting private memory fails with SIGBUS, like an
              exhausted HugeTLB pool

        44    an alloc_flags-aware folio allocator (Brendan Jackman)

        45    a bind policy whose nodes became private falls back to
              common memory

Private node features and providers (patches 46-65)
===================================================

Patches 1-45 keep every generic MM service off private memory.

Some private memory wants a few of them back: HBM or coherent GPU
memory that userspace manages with mbind() and migrate_pages() needs
reclaim and compaction, while staying out of incidental allocation
(no fallback onto it, only explicit placement).

Patches 46-59 add three opt-in feature bits and node states:

  N_MEMORY_COMPACTION   kcompactd, proactive and explicit compaction
  N_MEMORY_RECLAIM      kswapd, memcg and explicit reclaim
  N_MEMORY_MEMPOLICY    mbind() and explicit migration may target it

N_MEMORY_COMMON nodes will usually be required to carry all feature
bits, but there is nothing that technically requires this (it can be
losened in the future if a use case arrives - cough compressed ram
and write-fenced memory cough).

The states cover what the kernel does on its own initiative. Direct
reclaim and compaction serve an allocation within its own zonelist, so
an allocation from a private node may reclaim and compact it either way.

RECLAIM requires COMPACTION, and MEMPOLICY requires both. Userspace
control (mbind, migration) generates fragmentation, and as a result
private allocations would fail unpredictably without reclaim/compaction.

Every common node carries all three, so the existing N_MEMORY_COMMON
users that mean "reclaim" or "compaction" move to the new states.

Service support:

  46-47 N_MEMORY_COMPACTION, and compaction switched to it

  48    N_MEMORY_RECLAIM
  49-53 reclaim switched to it:
        49    only a common node's kswapd may OOM kill for MGLRU's
              min_ttl_ms
        50    the global shrinker walk on private nodes skips
              non-NUMA-aware shrinkers; per-memcg shrinkers still run
        51    kswapd runs on N_MEMORY_RECLAIM nodes
        52    reclaim-capable private zones get low and high
              watermarks as kswapd thresholds, and no minimum
        53    nodeN/reclaim and MGLRU's debugfs interface accept
              N_MEMORY_RECLAIM nodes

  54    madvise reclaim advice only for reclaim-capable memory

  55    memcg reclaim uses a dedicated reclaim zonelist to visit
        private nodes that permit reclaim; ordinary allocation reclaim
        still follows its own zonelist

  56    N_MEMORY_MEMPOLICY

  57    explicit migration acts on N_MEMORY_MEMPOLICY memory

  58    MPOL_F_PRIVATE_NODES: mbind() flag that binds a mapping to
        one private node.

  59    move_pages() and migrate_pages() allocate on eligible private
        destinations

Creating a private node

  60    memory hotplug of private memory, with a feature mask
  61    dax/kmem private mode

Testing and Documentation:

  62-64 selftests: private kmem devices and services, memory policy
        bindings, migration and exhaustion, and cpuset interaction
  65    Documentation/mm/numa_private_nodes.rst

Creating a Private Node
=======================

Memory hotplug is the only source of private memory right now. Drivers
will add private memory with their relevant feature-bits.

Included in the series is a `daxN.M/private` ABI that allows dax/kmem
to register a private node with Compaction, Reclaim, and Mempolicy
support.

This delivers an immediate user: HBM, CXL, and GPU memory onlined as
private memory via DAX.

We still export the registration interface to drivers so that device
developers can write their own driver services against the interface.

All System RAM on a node shares one node feature configuration,
including offline blocks. Otherwise hotplug fails with -EBUSY.

Mempolicy
=========

MPOL_F_PRIVATE_NODES is new uapi flag. Without it, private nodes in
an mbind() mask are ignored, similar to nodes outside the cpuset.

libnuma and numactl need a matching change to reach private nodes.

There is no sysfs list of mempolicy-supporting private nodes today.
Userspace can probe nodes in `has_private_memory` with the mpol
flag MPOL_F_PRIVATE_NODES to find whether it's eligible.

Cpuset
======

Cpuset still manages the entire set of N_MEMORY, but disallows a cgroup
to limit the cpuset to only private memory (normal allocations can't
land there, so kernel memory would never find a valid target).

Cpuset forces the inclusion of at least one common memory node in the
member set - exactly how it requires at least one memory node in the
set today.

Cpuset memory migration never moves pages to or from a private node.

Pages on a node a cpuset revokes stay until their owner moves them or
the node goes offline (hotunplug migrates them).

Costs and known limits
======================

There are a number of issues brought up by AI review consistently
that I do not think need to be addressed in the initial series.

If brought up, I will point back to this cover letter.

- On NUMA, ZONELIST_PRIVATE and ZONELIST_RECLAIM are the third and
  fourth zonelists per pgdat. Both are sized for every possible zone
  of every possible node. With NODES_SHIFT=10 and five zone types on
  a 64-bit kernel, each adds about 80 KiB per pgdat.

  A private zonelist holds at most one node's zones, so it can be
  made smaller if the storage matters.

- Tasks are OOM-scored by all of their resident memory, private
  pages included, as resident device-private memory already is.

  Since private memory is outside MemTotal, /proc/<pid>/oom_score
  can exceed its documented 2000 for a task holding more private
  memory than common memory and swap.

  This is already the case for device-private memory, so it's no
  worse than existing behavior.  This can be addressed separately
  to the series.

- Private memory, including memory that userspace can bind to,
  stays out of MemTotal and the commit limit, because a mapping is
  charged at mmap() time, before mbind() can bind it.

  With vm.overcommit_memory=0, a mapping larger than common memory
  plus swap needs MAP_NORESERVE.

  With vm.overcommit_memory=2, private mappings share the global
  commit limit. vm.overcommit_kbytes can raise it, for ordinary
  mappings as well.

  Its hard to predict if this will cause any real issues in practice,
  but this will only affect systems with private nodes.  Existing
  systems will be unaffected.

- A KSM page that is explicitly migrated to a private node stays
  shareable, so with merge_across_nodes other processes' identical
  pages can be merged into it.

- khugepaged can still collapse common huge pages in a VMA with an
  active private binding. I don't a clear issue with this, at most
  maybe there will be a need for some mmu_notifier event.

---
base-commit: bc42ae8d280c910250cca7ce7b55101adaf6ef27
Link: https://lore.kernel.org/r/20261120-private_nodes_v6-v1-0-74f5f9a115c2@gourry.net/

Changes in v7:

- Restore Brendan Jackman's folio allocator prereq.

(Sashiko fixes - most of these are narrow and only affect private nodes
 themselves, so it's starting to get to the point of diminishing returns
 to keep churning on these vs let real issues show in practice)

- Keep free-page reporting off private nodes independently of reclaim.
  This can be loosened later potentially.

- Deny emergency reserves at allocator entry.

- Adjusted page allocator relax/retry when the cpuset or zonelist
  cookies change.

- absurd corner case where a non-private bind becomes private.

  If this keeps showing up, I may drop all handling of this issue and
  call it operator error / start adding WARN if a node ever shifts
  between private and common. (This show never happen in practice)

- Rework some of the private-node allocaiton failure logic and SIGBUS
  logic so that it's cleaner and only user-faults are affected.

  Unshare and kernel callers still see the allocation failure.

- Gate MGLRU's global TTL OOM call to common nodes

- skip global non-NUMA-aware shrinkers under private pressure while
  keeping per-node and per-memcg shrinkers.

- Keep private minimum watermarks at zero but give reclaim-capable
  zones low and high watermarks.

- Replace the extra private memcg scan with one reclaim zonelist and
  name all lists in the boot debug dump.

- Adjsuted how cpuset guaranteed memory and rotors work to be more
  accurate under race conditions and on hotunplug.

- Keep all private memory out of MemTotal, MemFree and the commit
  limit, and count only common file pages in MemAvailable.

- simplified oom_score'ing when i realized device-private also causes
  the exact same scoring issue.  This can be solved separately.

- Document MAP_NORESERVE for private bindings larger than common mem.

- small adjustments to memory hotplug for auto-online behavior.

- Expanded dax tests for reclaim, exhaustion and cpuset/hotplug
  transitions.

---
Gregory Price (Meta) (65):
      nodemask: add node-state iterators
      mm: publish and clear node memory states via helpers
      mm: introduce the common-memory node state
      mm/page_alloc: build zonelists from common memory
      mm/mempolicy: keep interleave and tmpfs mount policies on common memory
      mm/memory_hotplug: migrate offlined pages to common memory
      mm/memory-tiers: restrict demotion topology to common memory
      mm/migrate: reject move_pages() destinations outside common memory
      mm/damon: reject migration destinations outside common memory
      sched/numa: restrict NUMA migration targets to common memory
      fork: check cached stack locality only on common memory nodes
      mm/vmscan: restrict reclaim to common memory
      mm/compaction: restrict compaction to common memory
      mm: base hash distribution on common memory nodes
      mm/page_alloc: count common memory nodes for kswapd recovery
      mm/oom_kill: compare OOM constraints against common memory
      PM: hibernate: size the image from common memory
      mm/khugepaged: base the recommended min_free_kbytes on common memory
      mm: add folio_is_common_memory() and page_is_common_memory()
      mm/ksm: restrict merging to common memory
      mm/khugepaged: restrict collapse to common memory
      mm/mempolicy: don't NUMA-hint folios outside common memory
      mm/damon: restrict DAMON-native folio operations to common memory
      mm/madvise: restrict reclaim advice to common memory
      mm/mempolicy: queue only common memory for mbind() and migrate_pages()
      mm/migrate: leave pages outside common memory in move_pages()
      mm/page_reporting: report only free common memory
      mm: add the private-memory node state
      mm: select memory features per node
      mm: keep private memory out of the system memory totals
      mm/memory_hotplug: keep private memory out of the auto-movable ratio
      cgroup/cpuset: inherit common memory when a nodemask is private only
      cgroup/cpuset: keep spread page cache off private nodes
      cgroup/cpuset: ignore private nodes when matching OOM victims
      mm/mempolicy: don't rebind policies onto private nodes
      mm/mempolicy: keep private nodes out of migrate_pages() destinations
      mm: refuse explicit reclaim and compaction of private nodes
      mm/page_alloc: keep private memory out of reclaim reserves
      mm/page_alloc: refuse contiguous allocation from private memory
      mm/page_alloc: add a private-node zonelist
      mm/page_alloc: let MM callers select the local private zonelist
      mm/page_alloc: relax a private request whose node becomes ineligible
      mm: fail private placement on exhaustion instead of OOM killing
      mm/page_alloc: add an alloc_flags-aware folio allocator
      mm/page_alloc: fall back when a bind policy's nodes become private
      mm: add N_MEMORY_COMPACTION node state
      mm/compaction: restrict compaction to N_MEMORY_COMPACTION
      mm: add N_MEMORY_RECLAIM node state
      mm/vmscan: keep kswapd's MGLRU OOM kill on common nodes
      mm/shrinker: skip global non-NUMA-aware shrinkers on private nodes
      mm/vmscan: run kswapd on N_MEMORY_RECLAIM nodes
      mm/page_alloc: give reclaim-capable private nodes watermarks
      mm/vmscan: allow explicit reclaim of N_MEMORY_RECLAIM nodes
      mm/madvise: restrict reclaim advice to reclaim-capable memory
      mm/vmscan: reclaim private nodes for memcg
      mm: add N_MEMORY_MEMPOLICY node state
      mm: restrict explicit migration to N_MEMORY_MEMPOLICY
      mm/mempolicy: add MPOL_F_PRIVATE_NODES for private node bindings
      mm/migrate: route explicit NUMA migration to private nodes
      mm/memory_hotplug: online and offline private memory nodes
      dax/kmem: add a private memory mode
      selftests/dax: test private kmem devices and services
      selftests/dax: test memory policy on private nodes
      selftests/dax: test cpuset interaction with private nodes
      Documentation/mm: describe private memory nodes

 Documentation/ABI/stable/sysfs-devices-node        |  27 +
 Documentation/ABI/testing/sysfs-bus-dax            |  21 +
 Documentation/admin-guide/cgroup-v1/cpusets.rst    |   8 +
 Documentation/admin-guide/cgroup-v2.rst            |  14 +-
 Documentation/admin-guide/mm/memory-hotplug.rst    |  11 +
 .../admin-guide/mm/numa_memory_policy.rst          |  22 +
 Documentation/mm/index.rst                         |   1 +
 Documentation/mm/numa_private_nodes.rst            | 281 +++++++
 Documentation/mm/physical_memory.rst               |  25 +-
 drivers/base/node.c                                |   9 +-
 drivers/dax/kmem.c                                 |  61 +-
 include/linux/memory_hotplug.h                     |   2 +-
 include/linux/mmzone.h                             |  23 +-
 include/linux/nodemask.h                           |  74 +-
 include/linux/sched.h                              |   1 +
 include/linux/swap.h                               |   4 +-
 include/uapi/linux/mempolicy.h                     |   4 +-
 kernel/cgroup/cpuset.c                             | 117 ++-
 kernel/fork.c                                      |   2 +-
 kernel/power/snapshot.c                            |  15 +-
 kernel/sched/fair.c                                |   2 +-
 mm/compaction.c                                    |  10 +-
 mm/damon/core.c                                    |   5 +-
 mm/damon/ops-common.c                              |   5 +-
 mm/damon/vaddr.c                                   |   2 +-
 mm/huge_memory.c                                   |   2 +-
 mm/internal.h                                      |  55 ++
 mm/khugepaged.c                                    |  20 +-
 mm/ksm.c                                           |   8 +-
 mm/madvise.c                                       |   6 +-
 mm/memory-tiers.c                                  |  23 +-
 mm/memory.c                                        |   6 +-
 mm/memory_hotplug.c                                | 125 ++-
 mm/mempolicy.c                                     | 180 ++++-
 mm/migrate.c                                       |  15 +-
 mm/mm_init.c                                       |  29 +-
 mm/mmap.c                                          |   6 +-
 mm/nommu.c                                         |   4 +-
 mm/oom_kill.c                                      |   7 +-
 mm/page-writeback.c                                |   2 +-
 mm/page_alloc.c                                    | 262 ++++--
 mm/page_alloc.h                                    |  28 +-
 mm/page_reporting.c                                |   4 +
 mm/show_mem.c                                      |  48 +-
 mm/shrinker.c                                      |   4 +
 mm/swap_state.c                                    |   3 +
 mm/vmscan.c                                        |  35 +-
 tools/testing/selftests/dax/.gitignore             |   3 +
 tools/testing/selftests/dax/Makefile               |  10 +
 tools/testing/selftests/dax/config                 |   7 +
 tools/testing/selftests/dax/kmem_private.sh        | 120 +++
 tools/testing/selftests/dax/kmem_private_cpuset.sh |  72 ++
 tools/testing/selftests/dax/kmem_private_policy.sh |  69 ++
 .../selftests/dax/kmem_private_policy_tool.c       | 877 +++++++++++++++++++++
 tools/testing/selftests/dax/kmem_private_rebind.sh | 339 ++++++++
 .../selftests/dax/kmem_private_rebind_tool.c       | 526 ++++++++++++
 .../testing/selftests/dax/kmem_private_services.sh | 133 ++++
 tools/testing/selftests/dax/private_node_common.sh | 349 ++++++++
 tools/testing/selftests/dax/settings               |   2 +-
 59 files changed, 3899 insertions(+), 226 deletions(-)
---
base-commit: 74c1390e0574681adae307a67dbdb867a5ebda47
change-id: 20261210-private-numa-nodes-ee73db6ad8a7

Best regards,
-- 
~Gregory

