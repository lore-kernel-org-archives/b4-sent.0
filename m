From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:16 -0800
Subject: [PATCH RFC 15/21] selftests/mm: add basic HugeTLB page pin and
 unpin test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-15-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=9018;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=X60n77c3414LXgxdjh4HPpDBO8ygvnT3FdJOn9WVSoQ=;
 b=DNaX46oRYPOHdVdCYK8Aba9VVIknJJ9p3WnIQ7G2req+3Q+/VROhoX4TXt0Konl1+6J9OH/fN
 KjclyiFS+3IBPiaXqcSfR3Ow2w/d/szXjgqSqdT8UnL6hC7ipLHRJLJ
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add open-mapping page pinning and unpinning support to the reference
model and kernel helpers so tests can verify that pinning a faulted
shared HugeTLB folio prevents premature freeing without altering
reservation or allocation counters.

Add a test across all five subpool variants that reserves, faults,
pins, and unpins a page while the mapping remains open.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 .../selftests/mm/hugetlb_accounting_kernel.c       | 84 +++++++++++++++++++++-
 .../selftests/mm/hugetlb_accounting_kernel.h       |  6 ++
 .../selftests/mm/hugetlb_accounting_model.h        | 34 +++++++++
 .../testing/selftests/mm/hugetlb_accounting_test.c | 42 +++++++++++
 4 files changed, 165 insertions(+), 1 deletion(-)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
index 92faf5e8d3cbb..3c357ed3ef1b6 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.c
@@ -13,6 +13,7 @@
 #include <string.h>
 #include <sys/mman.h>
 #include <sys/mount.h>
+#include <sys/uio.h>
 #include <unistd.h>
 
 #include "hugetlb_accounting_kernel.h"
@@ -68,10 +69,41 @@ int kernel_init_system_state(struct kernel_system_state *ksys,
 	return 0;
 }
 
+static void init_pin_pipes(int pipes[MAX_PIN_PAGES][2])
+{
+	int i;
+
+	for (i = 0; i < MAX_PIN_PAGES; i++) {
+		pipes[i][0] = -1;
+		pipes[i][1] = -1;
+	}
+}
+
+static void close_pin_pipes(int pipes[MAX_PIN_PAGES][2], long *count,
+			    long nr_pages)
+{
+	long i;
+
+	for (i = 0; i < nr_pages; i++) {
+		int *p = pipes[*count - 1 - i];
+
+		if (p[0] >= 0)
+			close(p[0]);
+		if (p[1] >= 0)
+			close(p[1]);
+		p[0] = -1;
+		p[1] = -1;
+	}
+	*count -= nr_pages;
+}
+
 void kernel_cleanup_system_state(struct kernel_system_state *ksys)
 {
-	if (ksys->rm)
+	if (ksys->rm) {
+		if (ksys->rm->pinned_pages > 0)
+			kernel_unpin_pages(ksys, ksys->rm->pinned_pages);
 		kernel_destroy_resv_map(ksys);
+	}
 	if (ksys->spool)
 		kernel_umount_subpool(ksys);
 	free(ksys->h);
@@ -152,6 +184,7 @@ int kernel_create_resv_map(struct kernel_system_state *ksys)
 	rm = calloc(1, sizeof(*rm));
 	if (!rm)
 		return -ENOMEM;
+	init_pin_pipes(rm->pin_pipes);
 
 	snprintf(rm->file_path, sizeof(rm->file_path), "%s/testfile",
 		 ksys->spool->mount_dir);
@@ -347,3 +380,52 @@ int kernel_free_pages(struct kernel_system_state *ksys, long nr_pages)
 	rm->allocated_pages -= nr_pages;
 	return 0;
 }
+
+int kernel_pin_pages(struct kernel_system_state *ksys, long nr_pages)
+{
+	long base_page_size = sysconf(_SC_PAGESIZE);
+	struct kernel_resv_map *rm = ksys->rm;
+	long i;
+
+	if (!ksys->h || !rm || rm->mapped_addr == MAP_FAILED || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages > rm->allocated_pages - rm->pinned_pages)
+		return -EINVAL;
+	if (rm->pinned_pages + nr_pages > MAX_PIN_PAGES)
+		return -ENOSPC;
+
+	for (i = 0; i < nr_pages; i++) {
+		size_t off = (rm->pinned_pages + i) * ksys->h->hpage_size;
+		struct iovec iov = {
+			.iov_base = (char *)rm->mapped_addr + off,
+			.iov_len = (size_t)base_page_size,
+		};
+		int *p = rm->pin_pipes[rm->pinned_pages + i];
+
+		if (pipe(p) < 0)
+			return -errno;
+		if (vmsplice(p[1], &iov, 1, 0) < 0) {
+			int err = -errno;
+
+			close(p[0]);
+			close(p[1]);
+			p[0] = -1;
+			p[1] = -1;
+			return err;
+		}
+	}
+
+	rm->pinned_pages += nr_pages;
+	return 0;
+}
+
+int kernel_unpin_pages(struct kernel_system_state *ksys, long nr_pages)
+{
+	struct kernel_resv_map *rm = ksys->rm;
+
+	if (!rm || nr_pages < 0 || nr_pages > rm->pinned_pages)
+		return -EINVAL;
+
+	close_pin_pipes(rm->pin_pipes, &rm->pinned_pages, nr_pages);
+	return 0;
+}
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
index a6ba479b06ae0..99d2593622596 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_kernel.h
@@ -5,14 +5,18 @@
 #include <stdbool.h>
 #include <stddef.h>
 
+#define MAX_PIN_PAGES 8
+
 struct kernel_subpool {
 	char mount_dir[64];
 	bool mounted;
 };
 
 struct kernel_resv_map {
+	int pin_pipes[MAX_PIN_PAGES][2];
 	char file_path[128];
 	long allocated_pages;
+	long pinned_pages;
 	size_t mapped_size;
 	size_t file_size;
 	void *mapped_addr;
@@ -52,5 +56,7 @@ int kernel_allocate_reserved_pages(struct kernel_system_state *ksys,
 int kernel_allocate_unreserved_pages(struct kernel_system_state *ksys,
 				     long nr_pages);
 int kernel_free_pages(struct kernel_system_state *ksys, long nr_pages);
+int kernel_pin_pages(struct kernel_system_state *ksys, long nr_pages);
+int kernel_unpin_pages(struct kernel_system_state *ksys, long nr_pages);
 
 #endif /* _HUGETLB_ACCOUNTING_KERNEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_model.h b/tools/testing/selftests/mm/hugetlb_accounting_model.h
index a7c7449de17a2..fcaba5612b319 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_model.h
+++ b/tools/testing/selftests/mm/hugetlb_accounting_model.h
@@ -48,6 +48,8 @@ struct model_resv_map {
 	long available;
 	/* Allocated folios currently owned by this mapping/file. */
 	long allocated;
+	/* Subset of allocated folios pinned via get_user_pages / vmsplice. */
+	long pinned;
 };
 
 struct model_hstate {
@@ -121,6 +123,8 @@ static inline void assert_model_invariants(struct __test_metadata *_metadata,
 	if (sys->rm) {
 		ASSERT_GE(sys->rm->available, 0L);
 		ASSERT_GE(sys->rm->allocated, 0L);
+		ASSERT_GE(sys->rm->pinned, 0L);
+		ASSERT_LE(sys->rm->pinned, sys->rm->allocated);
 		ASSERT_EQ(sys->rm->allocated, h->allocated);
 	} else {
 		ASSERT_EQ(h->allocated, 0L);
@@ -391,6 +395,8 @@ static inline int action_free_pages(struct model_system_state *sys,
 
 	if (!rm || nr_pages < 0 || nr_pages > rm->allocated)
 		return -EINVAL;
+	if (nr_pages > rm->allocated - rm->pinned)
+		return -EBUSY;
 	if (nr_pages == 0)
 		return 0;
 
@@ -447,4 +453,32 @@ static inline int action_allocate_unreserved_pages(struct model_system_state *sy
 	return 0;
 }
 
+/* Mirrors pinning @nr_pages allocated folios via vmsplice / GUP. */
+static inline int action_pin_pages(struct model_system_state *sys,
+				   long nr_pages)
+{
+	struct model_resv_map *rm = sys->rm;
+
+	if (!rm || nr_pages < 0)
+		return -EINVAL;
+	if (nr_pages > rm->allocated - rm->pinned)
+		return -EINVAL;
+
+	rm->pinned += nr_pages;
+	return 0;
+}
+
+/* Mirrors releasing @nr_pages pins while the mapping is still open. */
+static inline int action_unpin_pages(struct model_system_state *sys,
+				     long nr_pages)
+{
+	struct model_resv_map *rm = sys->rm;
+
+	if (!rm || nr_pages < 0 || nr_pages > rm->pinned)
+		return -EINVAL;
+
+	rm->pinned -= nr_pages;
+	return 0;
+}
+
 #endif /* _HUGETLB_ACCOUNTING_MODEL_H */
diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index 4ed0f4b184e92..1ee54cbceb951 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -725,4 +725,46 @@ TEST_F(accounting, unreserved_alloc_global_oom)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test basic open-mapping pinning and unpinning of a faulted shared
+ * folio: reserve, fault, pin, and unpin 1 page while the mapping is
+ * open without altering reservation or allocation counters.
+ */
+TEST_F(accounting, shared_pin_and_unpin)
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
+	ASSERT_EQ(kernel_reserve_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_reserve_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_allocate_reserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_reserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_pin_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_pin_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_unpin_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_unpin_pages(&self->sys, 1), 0);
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

