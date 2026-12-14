From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:21 -0800
Subject: [PATCH RFC 20/21] selftests/mm: add private unreserved allocation
 rollback HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-20-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=4747;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=l5mdKLXOj4/j22ADxnkTAnt3POfX/2hiDB5MPSvi2PA=;
 b=jBLYkhg30L5hOsvWCQzDV4D0Eg1Z2XsQgrvlFAhhKgO2DihY+mULinMIf9WNAHfH+mvFD1bvb
 6xE21BaA2jyDkwsb5BVMzC3kg4YOytsGZ5bvBoMCgzjNkJy4HIBaO7D
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a test across all five subpool variants verifying that rolling back
a failed allocation on an unreserved private mapping returns any
consumed subpool reservation to the subpool rather than leaking a
global reservation.

When an unreserved private mapping faults in a page using a subpool
minimum reservation and then retries or aborts before installing the
page table entry, leaving the restore-reserve folio flag set causes the
free path to increment the global reservation count without returning
the page to the subpool. On mounts with a minimum size, this drains
subpool reserves and leaks global reservations that survive unmount; on
mounts with both minimum and maximum sizes, it also leaks subpool
usage.

To reproduce this rollback path without depending on userfaultfd, the
test pre-populates one page in a file, maps it as a private unreserved
mapping, reads it to install a read-only mapping without preparing
anonymous rmap metadata, and writes to trigger a copy-on-write fault
under the per-VMA lock while a helper thread contends on the mmap write
lock. That contention forces a fault retry after the hugepage has
already been allocated from the subpool, exercising the rollback path
repeatedly and checking that kernel accounting counters match the model.

Suggested-by: Chris Mason <mason@kernel.org>
Suggested-by: David Hildenbrand (Arm) <david@kernel.org>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Link: https://lore.kernel.org/all/20261116-fixes_hugetlb-v2-13-4dd9e94ea9ac@kernel.org/
---
 .../testing/selftests/mm/hugetlb_accounting_test.c | 77 ++++++++++++++++++++++
 1 file changed, 77 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index 0328040680c13..fb74cd88ed98c 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -6,8 +6,10 @@
  */
 #define _GNU_SOURCE
 #include <errno.h>
+#include <linux/compiler.h>
 #include <linux/magic.h>
 #include <mm/hugepage_settings.h>
+#include <pthread.h>
 #include <stdbool.h>
 #include <stddef.h>
 #include <stdlib.h>
@@ -953,4 +955,79 @@ TEST_F(accounting, unallocate_to_reserve_pinned)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+#define COW_RACE_ITERS 1000
+
+struct mmap_lock_hammer_ctx {
+	bool stop;
+};
+
+static void *mmap_lock_hammer_fn(void *arg)
+{
+	struct mmap_lock_hammer_ctx *ctx = arg;
+	void *p;
+
+	while (!READ_ONCE(ctx->stop)) {
+		p = mmap(NULL, 4096, PROT_READ | PROT_WRITE,
+			 MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
+		if (p != MAP_FAILED)
+			munmap(p, 4096);
+	}
+
+	return NULL;
+}
+
+/*
+ * Test failed CoW allocation rollback on a MAP_PRIVATE|MAP_NORESERVE mapping.
+ * Concurrent mmap/munmap in a worker thread contends on mmap_write_lock so
+ * hugetlb_wp() under FAULT_FLAG_VMA_LOCK hits VM_FAULT_RETRY in
+ * __vmf_anon_prepare() after alloc_hugetlb_folio() already consumed a subpool
+ * reserve. Rollback via restore_reserve_on_error() must return the subpool
+ * reservation rather than leaking it as a global reservation.
+ */
+TEST_F(accounting, private_unreserved_alloc_rollback)
+{
+	struct mmap_lock_hammer_ctx ctx;
+	pthread_t worker;
+	void *addr;
+	long i;
+
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_create_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_create_resv_map(&self->sys), 0);
+	ASSERT_EQ(kernel_allocate_unreserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_unreserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ctx.stop = false;
+	ASSERT_EQ(pthread_create(&worker, NULL, mmap_lock_hammer_fn, &ctx), 0);
+
+	for (i = 0; i < COW_RACE_ITERS; i++) {
+		addr = mmap(NULL, self->hpage_size, PROT_READ | PROT_WRITE,
+			    MAP_PRIVATE | MAP_NORESERVE, self->ksys.rm->fd, 0);
+		ASSERT_NE(addr, MAP_FAILED);
+
+		ASSERT_EQ(READ_ONCE(*(char *)addr), 0);
+		WRITE_ONCE(*(char *)addr, 1);
+
+		ASSERT_EQ(munmap(addr, self->hpage_size), 0);
+	}
+
+	WRITE_ONCE(ctx.stop, true);
+	ASSERT_EQ(pthread_join(worker, NULL), 0);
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

