From: Arijit Desai <arijit.desai@crusoe.ai>
Date: Sat, 19 Dec 2026 04:21:40 +0000
Subject: [PATCH RFC 1/2] mm/damon/paddr: keep the workingset classification
 on pageout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-psi6-2p-v1-1-4b87777e7d23@crusoe.ai>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797654110; l=4168;
 i=arijit.desai@crusoe.ai; s=20261130; h=from:subject:message-id;
 bh=g19lCLjCEzWNyTm+2pQERqDp7rdmPYxKhbIu+rfdGwM=;
 b=0fvzVr5ZyGAaXOQzevNq9ki4TlK/iUp7/64vkBthUr4HX1OKMHXT5uAvsktpBgMDrLgy1dcjj
 LgN3k0mmQZjA7AxitEmCJ4fpn3zjtfodAc9Ny2olQBGP5fJ9I6/zUYd
X-Developer-Key: i=arijit.desai@crusoe.ai; a=ed25519;
 pk=fhZ7RksdC2CoJKc9JE6T3wo7VKQBq4PybPWqWa0K248=
X-Endpoint-Received: by B4 Relay for arijit.desai@crusoe.ai/20261130 with auth_id=1704
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

damon_pa_pageout() clears all LRU refs before isolating a folio.
Under MGLRU this also drops the workingset classification, which
MADV_PAGEOUT keeps on purpose so that the folio's next swap-in is
counted in memory PSI.

Move the madvise refs cap into a shared helper,
folio_pageout_cap_refs(), and use it on both paths.  The classic LRU
is unchanged.

Link: https://patch.msgid.link/20261209-mglru-fg-v9-12-9a20fce0c70d@tencent.com
Signed-off-by: Arijit Desai <arijit.desai@crusoe.ai>
---
 include/linux/mm_inline.h | 21 +++++++++++++++++++++
 mm/damon/paddr.c          | 11 +++++++++--
 mm/madvise.c              | 18 ++----------------
 3 files changed, 32 insertions(+), 18 deletions(-)

diff --git a/include/linux/mm_inline.h b/include/linux/mm_inline.h
index 01cc4da50da9..ee0088345548 100644
--- a/include/linux/mm_inline.h
+++ b/include/linux/mm_inline.h
@@ -341,6 +341,27 @@ static __always_inline bool folio_test_workingset(const struct folio *folio)
 	return lru_refs_is_workingset(folio_lru_refs(folio));
 }
 
+/**
+ * folio_pageout_cap_refs - Cap the refs of an isolated folio before pageout.
+ * @folio: the folio, isolated from the LRU
+ *
+ * For MGLRU, drop refs below LRU_REFS_WORKINGSET and cap the rest at it: the
+ * caller suggests the folio is cold, so the eviction shadow should not record
+ * its hotness in the high tier counters, but the workingset classification is
+ * preserved for memory PSI.
+ */
+static inline void folio_pageout_cap_refs(struct folio *folio)
+{
+	unsigned int refs;
+
+	if (!lru_gen_enabled())
+		return;
+
+	refs = folio_lru_refs(folio);
+	__folio_set_lru_refs(folio, lru_refs_is_workingset(refs) ?
+			     LRU_REFS_WORKINGSET : 0);
+}
+
 #ifdef CONFIG_LRU_GEN
 static inline bool lru_refs_is_active(unsigned int refs)
 {
diff --git a/mm/damon/paddr.c b/mm/damon/paddr.c
index 76eb45267283..d5138a8a6416 100644
--- a/mm/damon/paddr.c
+++ b/mm/damon/paddr.c
@@ -296,10 +296,17 @@ static unsigned long damon_pa_pageout(struct damon_region *r,
 		else
 			*sz_filter_passed += folio_size(folio) / addr_unit;
 
-		/* The region is cold, better drop the hotness info. */
-		folio_clear_lru_refs(folio);
+		/*
+		 * The region is cold, better drop the hotness info, but keep the
+		 * workingset classification like MADV_PAGEOUT does.
+		 */
+		if (lru_gen_enabled())
+			folio_test_clear_young(folio);
+		else
+			folio_clear_lru_refs(folio);
 		if (!folio_isolate_lru(folio))
 			goto put_folio;
+		folio_pageout_cap_refs(folio);
 		if (folio_test_unevictable(folio))
 			folio_putback_lru(folio);
 		else
diff --git a/mm/madvise.c b/mm/madvise.c
index ff6486573e83..761e37655167 100644
--- a/mm/madvise.c
+++ b/mm/madvise.c
@@ -386,20 +386,6 @@ static void madvise_cold_prep_folio(struct folio *folio)
 	}
 }
 
-static void madvise_pageout_prep_folio(struct folio *folio)
-{
-	unsigned int refs = folio_lru_refs(folio);
-
-	/*
-	 * For MGLRU, clear refs below LRU_REFS_WORKINGSET and cap
-	 * the rest at it: MADV suggests the folio is cold, so the eviction shadow
-	 * should not record its hotness in the high tier counters, but
-	 * the workingset classification is preserved for PSI.
-	 */
-	if (lru_gen_enabled())
-		__folio_set_lru_refs(folio, refs >= LRU_REFS_WORKINGSET ? LRU_REFS_WORKINGSET : 0);
-}
-
 static int madvise_cold_or_pageout_pte_range(pmd_t *pmd,
 				unsigned long addr, unsigned long end,
 				struct mm_walk *walk)
@@ -477,7 +463,7 @@ static int madvise_cold_or_pageout_pte_range(pmd_t *pmd,
 		madvise_cold_prep_folio(folio);
 		if (pageout) {
 			if (folio_isolate_lru(folio)) {
-				madvise_pageout_prep_folio(folio);
+				folio_pageout_cap_refs(folio);
 				if (folio_test_unevictable(folio))
 					folio_putback_lru(folio);
 				else
@@ -585,7 +571,7 @@ static int madvise_cold_or_pageout_pte_range(pmd_t *pmd,
 		madvise_cold_prep_folio(folio);
 		if (pageout) {
 			if (folio_isolate_lru(folio)) {
-				madvise_pageout_prep_folio(folio);
+				folio_pageout_cap_refs(folio);
 				if (folio_test_unevictable(folio))
 					folio_putback_lru(folio);
 				else

-- 
2.47.3

