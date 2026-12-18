From: Ackerley Tng <ackerleytng@google.com>
Date: Fri, 18 Dec 2026 11:19:30 -0800
Subject: [PATCH 3/5] selftests/mm: replace FALLTHROUGH comments with
 fallthrough pseudo-keyword
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mm-selftest-cleanup-v1-3-cbd99a2afcaa@google.com>
References: <20261218-mm-selftest-cleanup-v1-0-cbd99a2afcaa@google.com>
In-Reply-To: <20261218-mm-selftest-cleanup-v1-0-cbd99a2afcaa@google.com>
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>, Jason Gunthorpe <jgg@ziepe.ca>, 
 John Hubbard <jhubbard@nvidia.com>, Peter Xu <peterx@redhat.com>, 
 Miaohe Lin <linmiaohe@huawei.com>, 
 Naoya Horiguchi <nao.horiguchi@gmail.com>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 Joshua Hahn <joshua.hahnjy@gmail.com>, Lisa Wang <wyihan@google.com>, 
 Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797621579; l=3074;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=C24Jh+uE+ke40z1xev26sK/eRz1sDBIt6RBOo9nXeGw=;
 b=GaWsjDYjUa219UthvN0rtOfxEJe1RDX7yad2qHAEk/Z9aGqnsoYLfW2YW515dr7n9nGfcksfr
 47VONwS5TVFBD+6P2julGhrlC/3YZcqO1cqDjawvj9ud4ITr1l2PnFH
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Lisa Wang <wyihan@google.com>

With the shared tools headers now in the include path, memory management
selftests can use the standard fallthrough pseudo-keyword instead of
relying on comment annotations for intentional switch-case fallthrough.
Using the compiler-attribute-backed pseudo-keyword matches kernel coding
conventions and avoids checkpatch warnings on fallthrough comments.

No functional change intended.

Signed-off-by: Lisa Wang <wyihan@google.com>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Link: https://lore.kernel.org/all/8a99f753-0713-4194-8eb5-90da0724e647@kernel.org/
---
 tools/testing/selftests/mm/cow.c            | 3 ++-
 tools/testing/selftests/mm/gup_longterm.c   | 3 ++-
 tools/testing/selftests/mm/memory-failure.c | 3 ++-
 3 files changed, 6 insertions(+), 3 deletions(-)

diff --git a/tools/testing/selftests/mm/cow.c b/tools/testing/selftests/mm/cow.c
index 3264a828575bd..ae2b6a49643c4 100644
--- a/tools/testing/selftests/mm/cow.c
+++ b/tools/testing/selftests/mm/cow.c
@@ -19,6 +19,7 @@
 #include <sys/mman.h>
 #include <sys/ioctl.h>
 #include <sys/wait.h>
+#include <linux/compiler.h>
 #include <linux/memfd.h>
 
 #include "local_config.h_gen"
@@ -1380,7 +1381,7 @@ static void do_test_anon_thp_collapse(char *mem, size_t size,
 			wait(&ret);
 			goto close_comm_pipes;
 		}
-		/* FALLTHROUGH */
+		fallthrough;
 	case ANON_THP_COLLAPSE_FULLY_SHARED:
 		/* Collapse before anyone modified the COW-shared page. */
 		ret = madvise(mem, size, MADV_COLLAPSE);
diff --git a/tools/testing/selftests/mm/gup_longterm.c b/tools/testing/selftests/mm/gup_longterm.c
index c9d8b44912638..ae5db7eccaeee 100644
--- a/tools/testing/selftests/mm/gup_longterm.c
+++ b/tools/testing/selftests/mm/gup_longterm.c
@@ -18,6 +18,7 @@
 #include <sys/mman.h>
 #include <sys/ioctl.h>
 #include <sys/vfs.h>
+#include <linux/compiler.h>
 #include <linux/magic.h>
 #include <linux/memfd.h>
 
@@ -161,7 +162,7 @@ static void do_test(int fd, size_t size, enum test_type type, bool shared)
 			result = KSFT_FAIL;
 			goto munmap;
 		}
-		/* FALLTHROUGH */
+		fallthrough;
 	case TEST_TYPE_RW:
 	case TEST_TYPE_RW_FAST: {
 		struct pin_longterm_test args;
diff --git a/tools/testing/selftests/mm/memory-failure.c b/tools/testing/selftests/mm/memory-failure.c
index 135a2e8069ba5..e24146086ac9e 100644
--- a/tools/testing/selftests/mm/memory-failure.c
+++ b/tools/testing/selftests/mm/memory-failure.c
@@ -8,6 +8,7 @@
 #include "../kselftest_harness.h"
 
 #include <sys/mman.h>
+#include <linux/compiler.h>
 #include <linux/mman.h>
 #include <linux/string.h>
 #include <unistd.h>
@@ -165,7 +166,7 @@ static void check(struct __test_metadata *_metadata, FIXTURE_DATA(memory_failure
 	case MADV_SOFT_DIRTY_SHMEM:
 		/* The page content should remain unchanged. */
 		ASSERT_TRUE(check_memory(vaddr, self->page_size));
-		/* FALLTHROUGH */
+		fallthrough;
 	case MADV_HARD_CLEAN_SHMEM:
 	case MADV_SOFT_CLEAN_SHMEM:
 		/* It is not expected to receive a SIGBUS signal. */

-- 
2.98.0.rc2.307.g244b56dba8-goog

