From: Arijit Desai <arijit.desai@crusoe.ai>
Date: Sat, 19 Dec 2026 04:21:41 +0000
Subject: [PATCH RFC 2/2] mm/mglru: count repeated pageout swap-ins in
 memory PSI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-psi6-2p-v1-2-4b87777e7d23@crusoe.ai>
References: <20261219-psi6-2p-v1-0-4b87777e7d23@crusoe.ai>
In-Reply-To: <20261219-psi6-2p-v1-0-4b87777e7d23@crusoe.ai>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797654110; l=2644;
 i=arijit.desai@crusoe.ai; s=20261130; h=from:subject:message-id;
 bh=hMV8BfNmNB1t9dQStQ66C2CUcdPg3prXviskvpY5r5g=;
 b=1u7JYbKnaAk5pUYJAVyY+Fwxz2i30N4lqqeff3BdKDn0L9wwTlqBFCsiMwH/OMPKYb3GkXeNU
 OHdrwcZyFHVCminP9Vb7eTV6QcARwAi50T1hF4vCKAy5/H7Fw99K4Rp
X-Developer-Key: i=arijit.desai@crusoe.ai; a=ed25519;
 pk=fhZ7RksdC2CoJKc9JE6T3wo7VKQBq4PybPWqWa0K248=
X-Endpoint-Received: by B4 Relay for arijit.desai@crusoe.ai/20261130 with auth_id=1704
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A page that is paged out, faulted back in and paged out again before
any aging comes back with no refs each time, so none of its swap-ins
is counted in memory PSI.  The classic LRU avoids this: it activates
every recent refault, and an active folio keeps its workingset
classification at pageout.

Do the same under MGLRU, more narrowly:

 - In lru_gen_refault(), give a recently refaulted anon folio with no
   refs one ref, without activating it.  One ref is not workingset,
   so this swap-in is not counted.

 - In folio_pageout_cap_refs(), keep the workingset classification
   for an anon folio with any ref, so its next swap-in is counted.
   File folios keep the MGLRU-FG rule.

There is no generation test at pageout: a read fault keeps the swap
slot, so the folio is added to the oldest generation, and a young
test would miss read-only refaults.

Signed-off-by: Arijit Desai <arijit.desai@crusoe.ai>
---
 include/linux/mm_inline.h | 12 ++++++++++--
 mm/workingset.c           |  7 +++++++
 2 files changed, 17 insertions(+), 2 deletions(-)

diff --git a/include/linux/mm_inline.h b/include/linux/mm_inline.h
index ee0088345548..e47ff44a3b1b 100644
--- a/include/linux/mm_inline.h
+++ b/include/linux/mm_inline.h
@@ -358,8 +358,16 @@ static inline void folio_pageout_cap_refs(struct folio *folio)
 		return;
 
 	refs = folio_lru_refs(folio);
-	__folio_set_lru_refs(folio, lru_refs_is_workingset(refs) ?
-			     LRU_REFS_WORKINGSET : 0);
+	/*
+	 * Keep the workingset classification for an anon folio used since
+	 * its last pageout.  No generation test: a read fault keeps the
+	 * swap slot, so the folio is added to the oldest generation.
+	 */
+	if (lru_refs_is_workingset(refs) ||
+	    (!folio_is_file_lru(folio) && refs >= LRU_REFS_REFERENCED))
+		__folio_set_lru_refs(folio, LRU_REFS_WORKINGSET);
+	else
+		__folio_set_lru_refs(folio, 0);
 }
 
 #ifdef CONFIG_LRU_GEN
diff --git a/mm/workingset.c b/mm/workingset.c
index 79cfaefad772..0532f07aaa3a 100644
--- a/mm/workingset.c
+++ b/mm/workingset.c
@@ -335,6 +335,13 @@ static void lru_gen_refault(struct folio *folio, void *shadow)
 		}
 		/* Refault is also promotion, cap the refs like folio_inc_lru_refs */
 		__folio_set_lru_refs(folio, min(refs, LRU_REFS_PROTECTED));
+	} else if (!refs && !type) {
+		/*
+		 * A recent refault is one access, as in the classic LRU,
+		 * but without activation.  One ref is not workingset, so
+		 * this swap-in is not counted in PSI; the next one is.
+		 */
+		__folio_set_lru_refs(folio, LRU_REFS_REFERENCED);
 	}
 
 	if (lru_refs_is_workingset(refs))

-- 
2.47.3

