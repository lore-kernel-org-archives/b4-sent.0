From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:15 -0800
Subject: [PATCH RFC 14/21] selftests/mm: add global-OOM unreserved
 allocation HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-14-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=4339;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=47CShkJE2l+XlrYCkkv6Zol4tLDUH1XeecNFJdU0tq0=;
 b=R0Sp24tZ/5QThG8swEgamEXfzNM5dluGZJsOQBQN0f5FXh3TqMn165Ke1HzRsE9L5O91TKwd+
 CtiEpXjcmQQDOCSp4Hp6KabpqX3fKqAHqS3+E3T87DoqSAHoc3QdV1V
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an unreserved allocation runs on a subpool with a maximum size
limit and no remaining minimum-size reserves, the subpool usage count
is incremented before attempting global hugepage allocation. If the
global pool is exhausted and allocation fails, the error path skips
returning that subpool usage charge, leaking subpool quota on every
failed allocation.

The existing unreserved OOM test only fills up to the smaller of the
subpool ceiling and the global pool, so subpools with a maximum limit
below the global pool size fail at the subpool check and never reach
the global allocation failure path.

Add a test across all five subpool variants that drains any subpool
minimum reserve floor, exhausts all remaining global hugepages outside
the subpool while keeping subpool usage below its maximum limit, and
verifies that a failing unreserved allocation leaves subpool quota and
global accounting unchanged.

Suggested-by: Zhao Li <enderaoelyther@gmail.com>
Suggested-by: David Carlier <devnexen@gmail.com>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Cc: Karl Mehltretter <kmehltretter@gmail.com>
Link: https://lore.kernel.org/all/20260428113037.88766-2-enderaoelyther@gmail.com/
Link: https://lore.kernel.org/all/20260515202902.461539-1-devnexen@gmail.com/
---
 .../testing/selftests/mm/hugetlb_accounting_test.c | 63 ++++++++++++++++++++++
 1 file changed, 63 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index 45ec8d4890c9a..4ed0f4b184e92 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -12,6 +12,7 @@
 #include <stddef.h>
 #include <stdlib.h>
 #include <string.h>
+#include <sys/mman.h>
 #include <sys/stat.h>
 #include <sys/vfs.h>
 #include <unistd.h>
@@ -662,4 +663,66 @@ TEST_F(accounting, unreserved_alloc_oom)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test unreserved allocation failing due to global HugeTLB exhaustion while
+ * the subpool still has quota available (used_hpages < max_hpages) and its
+ * minimum reserve floor is already drained. On failure, alloc_hugetlb_folio()
+ * must undo the subpool usage charge taken before global allocation failed.
+ */
+TEST_F(accounting, unreserved_alloc_global_oom)
+{
+	long floor = variant->min_hpages > 0 ? variant->min_hpages : 0;
+	long outside_pages = TEST_NR_HUGEPAGES - floor;
+	size_t outside_len;
+	void *outside;
+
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
+	/* Drain subpool min_size reserves so the next alloc needs global. */
+	if (floor > 0) {
+		ASSERT_EQ(kernel_allocate_unreserved_pages(&self->ksys, floor),
+			  0);
+		ASSERT_EQ(action_allocate_unreserved_pages(&self->sys, floor),
+			  0);
+		ASSERT_KERNEL_MATCHES_MODEL();
+	}
+
+	/* Exhaust all remaining global hugepages outside the subpool. */
+	outside_len = (size_t)outside_pages * self->hpage_size;
+	outside = mmap(NULL, outside_len, PROT_READ | PROT_WRITE,
+		       MAP_PRIVATE | MAP_ANONYMOUS | MAP_HUGETLB, -1, 0);
+	ASSERT_NE(outside, MAP_FAILED);
+
+	/*
+	 * Subpool quota still has room (used_hpages < max_hpages), so
+	 * hugepage_subpool_get_pages() succeeds and global allocation fails.
+	 */
+	ASSERT_EQ(kernel_allocate_unreserved_pages(&self->ksys, 1), -ENOSPC);
+
+	ASSERT_EQ(munmap(outside, outside_len), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	if (floor > 0) {
+		ASSERT_EQ(kernel_free_pages(&self->ksys, floor), 0);
+		ASSERT_EQ(action_free_pages(&self->sys, floor), 0);
+		ASSERT_KERNEL_MATCHES_MODEL();
+	}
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

