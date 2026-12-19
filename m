From: Arijit Desai <arijit.desai@crusoe.ai>
Subject: [PATCH RFC 0/2] mm: count repeated pageout swap-ins in memory PSI
 under MGLRU
Date: Sat, 19 Dec 2026 04:21:39 +0000
Message-Id: <20261219-psi6-2p-v1-0-4b87777e7d23@crusoe.ai>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFMGJmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0NL3YLiTDNdowJd02TLVBODRLOklFRDJaDqgqLUtMwKsEnRSkFuzkq
 xEMHi0qSs1OQSkBlKtbUADAaFC3AAAAA=
X-Change-ID: 20261219-psi6-2p-5c9e40a6bde1
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Qi Zheng <qi.zheng@linux.dev>, Shakeel Butt <shakeel.butt@linux.dev>, 
 Baoquan He <baoquan.he@linux.dev>, 
 Baolin Wang <baolin.wang@linux.alibaba.com>, 
 Lorenzo Stoakes <ljs@kernel.org>, Pedro Falcato <pfalcato@suse.de>
Cc: Aveline Noir <jm5905938@gmail.com>, Kairui Song <kasong@tencent.com>, 
 Johannes Weiner <hannes@cmpxchg.org>, Yu Zhao <yuzhao@google.com>, 
 SeongJae Park <sj@kernel.org>, Yuanchu Xie <yuanchu@google.com>, 
 Axel Rasmussen <axelrasmussen@google.com>, Barry Song <baohua@kernel.org>, 
 Suren Baghdasaryan <surenb@google.com>, damon@lists.linux.dev, 
 linux-mm@kvack.org, linux-kernel@vger.kernel.org, 
 Arijit Desai <arijit.desai@crusoe.ai>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797654110; l=3494;
 i=arijit.desai@crusoe.ai; s=20261130; h=from:subject:message-id;
 bh=ZSOysMvL9rfG6L3nRco2RkAufkdBO7ue+irWXc0HAi0=;
 b=uf56R6Wwqul/qTOMdb4BTpJgaY6YBD7yTICnevJ33StaZZnt953iJFBIkyhDzCoN1JKFV1jQZ
 IEa+XCqB4O7D2JlqbA8VIROb3cpxfJKsvagoRpQa94gzunKsGrThJ8U
X-Developer-Key: i=arijit.desai@crusoe.ai; a=ed25519;
 pk=fhZ7RksdC2CoJKc9JE6T3wo7VKQBq4PybPWqWa0K248=
X-Endpoint-Received: by B4 Relay for arijit.desai@crusoe.ai/20261130 with auth_id=1704
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a page is paged out again and again by MADV_PAGEOUT or DAMOS
pageout, the classic LRU counts its second and later swap-ins in
memory PSI.  MGLRU counts none of them.  So a DAMOS quota goal on
some_mem_psi_us never fires under MGLRU, and PSI-based controllers
do not see the pressure.

This series makes MGLRU behave like the classic LRU here: the first
swap-in is not counted, later ones are.  It is based on mm-unstable
with MGLRU-FG v9.

  1. mm/damon/paddr: keep the workingset classification on pageout.
     A fixup for FG v9: DAMOS paddr pageout cleared the workingset
     bit that MADV_PAGEOUT keeps.  Both now share one helper.

  2. mm/mglru: count repeated pageout swap-ins in memory PSI.
     A recently refaulted anon folio with no refs gets one ref, much
     as the classic LRU activates recent refaults; this swap-in is
     not counted.  At the next pageout, that ref keeps the workingset
     classification, so the next swap-in is counted.

Results (16-vCPU VMs, 62 GiB RAM, 16 GiB swap file, zswap off)

wsprobe: page out a 256 MiB slice of a 4 GiB working set, touch it
again, 3 rounds.  PSI coverage = PSI time / swap-in wait time
(~0.45 means fully counted):

      path            MGLRU base   MGLRU + series   classic
      madvise         0/0/0        0/.46/.47        0/.47/.49
      madvise (read)  -            0/.49/.48        -
      DAMOS vaddr     0/0/0        0/.47/.49        0/.48/.44
      DAMOS paddr     0/0/0        .48/.48/.49      .48/.44/.41
      DAMON_RECLAIM   0/0/0        .16/.34/.48      .37/.43/.46

DAMOS paddr counts round 1 on both LRUs because it keeps paging out
the slice while the workload uses it.

Redis (10 GiB data set, memtier at ~64k ops/s, DAMOS vaddr with a
quota goal on some_mem_psi_us):

                      MGLRU base   MGLRU + series (2 runs)
      PSI             0 ms         1.1-1.3 s
      swap-ins        542k         23k-76k
      paged out       104 GiB      1.4-3.1 GiB
      worst p99       0.86 ms      0.47-0.59 ms

Normal reclaim without DAMON (anon sweep in an 8 GiB cgroup, 9 runs
per kernel): no difference.  Both kernels are bimodal (~1,000 s or
~1,850 s per run).  A file-backed sweep is unchanged.

Rejected alternatives:
  - Counting the refaulting swap-in itself: counts the first swap-in.
  - Keeping workingset only for young folios: a read-only refault
    lands in the oldest generation, so Redis stayed at PSI ~0.
  - Crediting only faults that read the page: swap readahead serves
    about 7 of 8 swap-ins, so almost nothing is counted.

Open questions:
  - Patch 2 also gives a ref to readahead neighbours the task may
    never touch.  The classic LRU goes further and activates them.
    Is one ref acceptable?
  - If the LRU ages between pageout and refault, neither LRU counts
    the swap-in.  That is the shared recency rule, not this series.

---
Arijit Desai (2):
      mm/damon/paddr: keep the workingset classification on pageout
      mm/mglru: count repeated pageout swap-ins in memory PSI

 include/linux/mm_inline.h | 29 +++++++++++++++++++++++++++++
 mm/damon/paddr.c          | 11 +++++++++--
 mm/madvise.c              | 18 ++----------------
 mm/workingset.c           |  7 +++++++
 4 files changed, 47 insertions(+), 18 deletions(-)
---
base-commit: 0e0e2f5d12322892964a2717c1b63ab239d6ec71
change-id: 20261219-psi6-2p-5c9e40a6bde1

Best regards,
--  
Arijit Desai <arijit.desai@crusoe.ai>

