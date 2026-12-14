From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:07 -0800
Subject: [PATCH RFC 06/21] selftests/mm: add basic reserved allocation and
 free HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-6-643564f4f9c6@google.com>
References: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
In-Reply-To: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>, Muchun Song <muchun.song@linux.dev>, 
 Oscar Salvador <osalvador@suse.de>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aveline Noir <jm5905938@gmail.com>, 
 Chris Mason <mason@kernel.org>, David Carlier <devnexen@gmail.com>, 
 Gregory Price <gourry@gourry.net>, Hanxiang Xu <xuhx@hust.edu.cn>, 
 Hongfu Li <lihongfu@kylinos.cn>, Jianyue Wu <wujianyue000@gmail.com>, 
 Jinmeng Zhou <zhoujinmeng@bytedance.com>, 
 "Jose A. Perez de Azpillaga" <azpijr@gmail.com>, 
 Josef Bacik <josef@toxicpanda.com>, Joshua Hahn <joshua.hahnjy@gmail.com>, 
 Kaitao Cheng <kaitao.cheng@linux.dev>, 
 Karl Mehltretter <kmehltretter@gmail.com>, 
 Lance Yang <lance.yang@linux.dev>, Lisa Wang <wyihan@google.com>, 
 Usama Arif <usama.arif@linux.dev>, Wupeng Ma <mawupeng1@huawei.com>, 
 Zhao Li <enderaoelyther@gmail.com>, Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=14025;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=9qliDoGreVkSzZ1vrjQzdij2Mn8V7v3+78DtluJ67Go=;
 b=DIFkgZKRIyWlq2Bvsnao2EaJ6XCXFHEr4V4U9fssFE2lrc9PXsiUb8W98bhMTLNpGcdnTXVOl
 7MlOWGZzrhvDPDeTUEEBRchRf8DRT9HBHRRL3/iVgPNNu2wOGq3Jf+3
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Extend the HugeTLB accounting reference model and kernel helpers to track
allocated folios alongside free availability buckets, and verify
per-file block counts against model allocations.

Add a basic reserved allocation and deallocation lifecycle test across
all five subpool variants covering reserving, allocating, and freeing
pages within the minimum-size floor back to the pool.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 .../selftests/mm/hugetlb_accounting_kernel.c       | 78 +++++++++++++++++-
 .../selftests/mm/hugetlb_accounting_kernel.h       |  5 ++
 .../selftests/mm/hugetlb_accounting_model.h        | 96 +++++++++++++++++++---
 .../testing/selftests/mm/hugetlb_accounting_test.c | 45 +++++++++-
 4 files changed, 207 insertions(+), 17 deletions(-)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
index 1367b6d2ee3cd..16b53c6150369 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
@@ -211,7 +211,7 @@ int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages)
 	if (nr_pages == 0)
 		return 0;
 
-	new_size = rm->mapped_size + (size_t)nr_pages * ksys->h->hpage_size;
+	new_size = rm->file_size + (size_t)nr_pages * ksys->h->hpage_size;
 	addr = mmap(NULL, new_size, PROT_READ | PROT_WRITE, MAP_SHARED,
 		    rm->fd, 0);
 	if (addr == MAP_FAILED)
@@ -222,6 +222,7 @@ int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages)
 
 	rm->mapped_addr = addr;
 	rm->mapped_size = new_size;
+	rm->file_size = new_size;
 	return 0;
 }
 
@@ -237,10 +238,11 @@ int kernel_unreserve_pages(struct kernel_system_state *ksys, long nr_pages)
 		return 0;
 
 	drop_size = (size_t)nr_pages * ksys->h->hpage_size;
-	if (drop_size > rm->mapped_size)
+	if (drop_size > rm->file_size -
+	    (size_t)rm->allocated_pages * ksys->h->hpage_size)
 		return -EINVAL;
 
-	new_size = rm->mapped_size - drop_size;
+	new_size = rm->file_size - drop_size;
 	if (ftruncate(rm->fd, (off_t)new_size) < 0)
 		return -errno;
 
@@ -253,5 +255,75 @@ int kernel_unreserve_pages(struct kernel_system_state *ksys, long nr_pages)
 			rm->mapped_addr = MAP_FAILED;
 	}
 
+	rm->file_size = new_size;
+	return 0;
+}
+
+int kernel_allocate_reserved_pages(struct kernel_system_state *ksys,
+				   long nr_pages)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+	unsigned long hpage_size;
+	long total_pages;
+	long i;
+
+	if (!ksys->h || !rm || rm->mapped_addr == MAP_FAILED || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	hpage_size = ksys->h->hpage_size;
+	total_pages = rm->mapped_size / hpage_size;
+	if (rm->allocated_pages + nr_pages > total_pages)
+		return -EINVAL;
+
+	for (i = 0; i < nr_pages; i++) {
+		size_t off = (rm->allocated_pages + i) * hpage_size;
+
+		memset((char *)rm->mapped_addr + off, 1, 1);
+	}
+
+	rm->allocated_pages += nr_pages;
+	return 0;
+}
+
+int kernel_free_pages(struct kernel_system_state *ksys, long nr_pages)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+	unsigned long hpage_size;
+	size_t alloc_size;
+	size_t new_size;
+
+	if (!ksys->h || !rm || rm->fd < 0 || nr_pages < 0 ||
+	    nr_pages > rm->allocated_pages)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	hpage_size = ksys->h->hpage_size;
+	alloc_size = (size_t)rm->allocated_pages * hpage_size;
+	new_size = alloc_size - (size_t)nr_pages * hpage_size;
+	if (alloc_size == rm->file_size) {
+		if (ftruncate(rm->fd, (off_t)new_size) < 0)
+			return -errno;
+		if (rm->mapped_addr != MAP_FAILED &&
+		    rm->mapped_size > new_size) {
+			if (munmap((char *)rm->mapped_addr + new_size,
+				   rm->mapped_size - new_size) < 0)
+				return -errno;
+			rm->mapped_size = new_size;
+			if (!new_size)
+				rm->mapped_addr = MAP_FAILED;
+		}
+		rm->file_size = new_size;
+	} else {
+		if (fallocate(rm->fd,
+			      FALLOC_FL_PUNCH_HOLE | FALLOC_FL_KEEP_SIZE,
+			      (off_t)new_size,
+			      (off_t)((size_t)nr_pages * hpage_size)) < 0)
+			return -errno;
+	}
+
+	rm->allocated_pages -= nr_pages;
 	return 0;
 }
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
index 9a825bbddca81..9e1eba31c35d8 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
@@ -12,7 +12,9 @@ struct kernel_subpool {
 
 struct kernel_resv_map {
 	char file_path[128];
+	long allocated_pages;
 	size_t mapped_size;
+	size_t file_size;
 	void *mapped_addr;
 	int fd;
 };
@@ -45,5 +47,8 @@ int kernel_destroy_resv_map(struct kernel_system_state *ksys);
 
 int kernel_reserve_pages(struct kernel_system_state *ksys, long nr_pages);
 int kernel_unreserve_pages(struct kernel_system_state *ksys, long nr_pages);
+int kernel_allocate_reserved_pages(struct kernel_system_state *ksys,
+				   long nr_pages);
+int kernel_free_pages(struct kernel_system_state *ksys, long nr_pages);
 
 #endif /* _HUGETLB_ACCOUNTING_KERNEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_model.h b/tools/testing/selftests/mm/hugetlb_accounting_model.h
index 6efdb598b2992..dfa2ad8423307 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_model.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_model.h
@@ -1,15 +1,18 @@
 /* SPDX-License-Identifier: GPL-2.0 */
 /*
- * Pure-userspace reference model and actions for HugeTLB reservation
- * accounting across a single hstate, subpool, and reservation map.
+ * Pure-userspace reference model and actions for HugeTLB reservation and
+ * allocation accounting across a single hstate, subpool, and reservation map.
  *
- * Accounting model: free hugepages are partitioned into availability buckets:
+ * Accounting model: a single hstate is a conserved tree of physical hugepages
+ * partitioned into allocated folios and free hugepages, where every free
+ * hugepage belongs to exactly one availability bucket:
  *
  *   nr_hugepages  (physical hugepages in this hstate)
+ *   |-- allocated  (faulted / fallocated folios currently in use)
  *   `-- free_hugepages  (unallocated folios on hugepage_freelists)
  *       |-- system_available   (unclaimed)
  *       |-- subpool.available  (promised to subpool's min_size)
- *       `-- resv_map.available (promised to mapping)
+ *       `-- resv_map.available (promised to mapping, not yet allocated)
  *
  * Global resv_hugepages exposed via sysfs is the promised portion of
  * free_hugepages:
@@ -34,13 +37,17 @@ struct model_subpool {
 	long max_hpages;
 	/* Unused min_size reserve held by this subpool (spool->rsv_hpages). */
 	long available;
-	/* Total reservations currently used from this subpool (spool->used_hpages). */
+	/* Total reservations and allocations used from this subpool. */
 	long used;
+	/* Allocated folios currently belonging to this subpool. */
+	long allocated;
 };
 
 struct model_resv_map {
 	/* Unconsumed reservations currently held by this mapping/file. */
 	long available;
+	/* Allocated folios currently owned by this mapping/file. */
+	long allocated;
 };
 
 struct model_hstate {
@@ -48,6 +55,8 @@ struct model_hstate {
 	long system_available;
 	/* Total physical hugepages in this hstate (h->nr_huge_pages). */
 	long nr_hugepages;
+	/* Total allocated folios currently in use in this hstate. */
+	long allocated;
 };
 
 struct model_system_state {
@@ -86,10 +95,11 @@ static inline void assert_model_invariants(struct __test_metadata *_metadata,
 
 	ASSERT_GE(h->nr_hugepages, 0L);
 	ASSERT_GE(h->system_available, 0L);
+	ASSERT_GE(h->allocated, 0L);
 
 	/* Core tree conservation law */
 	total_free = sys->h->system_available + total_resv;
-	ASSERT_EQ(total_free, h->nr_hugepages);
+	ASSERT_EQ(h->allocated + total_free, h->nr_hugepages);
 	ASSERT_LE(total_resv, total_free);
 
 	if (sys->spool) {
@@ -98,6 +108,9 @@ static inline void assert_model_invariants(struct __test_metadata *_metadata,
 
 		ASSERT_GE(spool->available, 0L);
 		ASSERT_GE(spool->used, 0L);
+		ASSERT_GE(spool->allocated, 0L);
+		ASSERT_LE(spool->allocated, spool->used);
+		ASSERT_LE(spool->allocated, h->allocated);
 
 		ASSERT_EQ(spool->available, max(floor - spool->used, 0L));
 
@@ -105,11 +118,16 @@ static inline void assert_model_invariants(struct __test_metadata *_metadata,
 			ASSERT_LE(spool->used, spool->max_hpages);
 	}
 
-	if (sys->rm)
+	if (sys->rm) {
 		ASSERT_GE(sys->rm->available, 0L);
+		ASSERT_GE(sys->rm->allocated, 0L);
+		ASSERT_EQ(sys->rm->allocated, h->allocated);
+	} else {
+		ASSERT_EQ(h->allocated, 0L);
+	}
 
 	subpool_used = sys->spool ? sys->spool->used : 0;
-	ASSERT_LE(subpool_used, resv_map_avail);
+	ASSERT_LE(subpool_used, resv_map_avail + h->allocated);
 }
 
 #define ASSERT_MODEL_INVARIANTS(sys) \
@@ -257,23 +275,32 @@ static inline int action_create_resv_map(struct model_system_state *sys)
 	return 0;
 }
 
-/* Mirrors evict_inode() or hugetlb_vm_op_close() releasing reservations. */
+/*
+ * Mirrors evict_inode() or hugetlb_vm_op_close(): frees allocated folios and
+ * releases unconsumed reservations upward.
+ */
 static inline int action_destroy_resv_map(struct model_system_state *sys)
 {
 	struct model_subpool *spool = sys->spool;
 	struct model_resv_map *rm = sys->rm;
 	long unconsumed_resv;
+	long allocated;
 
 	if (!rm)
 		return -EINVAL;
 
 	sys->rm = NULL;
 	unconsumed_resv = rm->available;
-	if (spool)
-		spool->used -= unconsumed_resv;
+	allocated = rm->allocated;
+	sys->h->allocated -= allocated;
+	if (spool) {
+		spool->allocated -= allocated;
+		spool->used -= unconsumed_resv + allocated;
+	}
 	free(rm);
 
-	subpool_return_availability(sys->h, spool, unconsumed_resv);
+	subpool_return_availability(sys->h, spool,
+				    unconsumed_resv + allocated);
 
 	return 0;
 }
@@ -334,4 +361,49 @@ static inline int action_unreserve_pages(struct model_system_state *sys,
 	return 0;
 }
 
+/* Mirrors faulting or fallocate()-ing pages already reserved in @sys->rm. */
+static inline int action_allocate_reserved_pages(struct model_system_state *sys,
+						 long nr_pages)
+{
+	struct model_subpool *spool = sys->spool;
+	struct model_resv_map *rm = sys->rm;
+
+	if (!rm || nr_pages < 0 || nr_pages > rm->available)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	rm->available -= nr_pages;
+	rm->allocated += nr_pages;
+	sys->h->allocated += nr_pages;
+	if (spool)
+		spool->allocated += nr_pages;
+
+	return 0;
+}
+
+/* Mirrors truncating / hole-punching allocated pages. */
+static inline int action_free_pages(struct model_system_state *sys,
+				    long nr_pages)
+{
+	struct model_subpool *spool = sys->spool;
+	struct model_resv_map *rm = sys->rm;
+
+	if (!rm || nr_pages < 0 || nr_pages > rm->allocated)
+		return -EINVAL;
+	if (nr_pages == 0)
+		return 0;
+
+	rm->allocated -= nr_pages;
+	sys->h->allocated -= nr_pages;
+	if (spool) {
+		spool->allocated -= nr_pages;
+		spool->used -= nr_pages;
+	}
+
+	subpool_return_availability(sys->h, spool, nr_pages);
+
+	return 0;
+}
+
 #endif /* _HUGETLB_ACCOUNTING_MODEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index 51ffdbf02cd6e..577af110835ff 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -120,8 +120,10 @@ static void assert_kernel_matches_model(struct __test_metadata *_metadata,
 
 		ASSERT_EQ(fstat(ksys->rm->fd, &st), 0);
 		ASSERT_EQ(st.st_size,
-			  (off_t)(sys->rm->available * hpage_size));
-		ASSERT_EQ(st.st_blocks, (blkcnt_t)0);
+			  (off_t)((sys->rm->allocated + sys->rm->available) *
+				  hpage_size));
+		ASSERT_EQ(st.st_blocks,
+			  (blkcnt_t)(sys->rm->allocated * (hpage_size / 512)));
 	}
 }
 
@@ -172,6 +174,7 @@ FIXTURE_TEARDOWN(accounting)
 	if (self->sys.h) {
 		EXPECT_EQ(model_resv_hugepages(&self->sys), 0L);
 		EXPECT_EQ(model_free_hugepages(&self->sys), TEST_NR_HUGEPAGES);
+		EXPECT_EQ(self->sys.h->allocated, 0L);
 		free(self->sys.h);
 	}
 
@@ -334,4 +337,42 @@ TEST_F(accounting, reserve_oom_preserves_state)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Basic reserved allocation and free lifecycle across all subpool variants:
+ * allocate within min_size, full free back to zero, and teardown.
+ */
+TEST_F(accounting, allocate_and_free_reserved)
+{
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_create_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_create_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Reserve and allocate 1 page (within min_size floor when min == 2). */
+	ASSERT_EQ(kernel_reserve_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_reserve_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+	ASSERT_EQ(kernel_allocate_reserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_reserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Freeing the allocated page restores the subpool floor cleanly. */
+	ASSERT_EQ(kernel_free_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_free_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_destroy_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_destroy_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_umount_subpool(&self->ksys), 0);
+	ASSERT_EQ(action_remove_subpool(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+}
+
 TEST_HARNESS_MAIN

-- 
2.56.1.987.g2ec0ab4260-goog

