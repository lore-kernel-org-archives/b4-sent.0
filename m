From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:22 -0800
Subject: [PATCH RFC 21/21] selftests/mm: add shared unreserved allocation
 rollback HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-21-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=4681;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=qng4m21QVu1y8WQHADOkOQD6kRdjNr7zP/v0INc7m/w=;
 b=6FQxCDr8AT3A42o8Lt/OSWJyRnhaR2s/tyXd3k9MSt/inUHT+d27r2YPLD5KI650sHo9j021a
 YnBVrANJ0vzCXrncV35xcWSIYpRRvnEl4WEMOD6y3X9bF53pqv/hrzp
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When an unreserved shared mapping allocates a hugepage using a subpool
minimum reservation and then fails before instantiating the page, the
error path removes the reservation map entry while leaving the
restore-reserve flag set on the folio. Freeing the folio then
increments the global reservation count without returning the page to
the subpool, draining subpool minimum reserves and leaking subpool
usage and global reservations that survive unmount.

Add a deterministic test across all five subpool variants that maps an
unreserved shared file, registers it with userfaultfd, triggers failing
copy operations with an invalid source address to exercise allocation
rollback, and verifies that kernel counters match the reference model
before and after unmount.

Suggested-by: Gregory Price <gourry@gourry.net>
Suggested-by: David Hildenbrand (Arm) <david@kernel.org>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Cc: Jose A. Perez de Azpillaga <azpijr@gmail.com>
Link: https://lore.kernel.org/all/20261208-hugetlb_fixes_2-v3-4-c58829b0625c@kernel.org/
---
 .../testing/selftests/mm/hugetlb_accounting_test.c | 78 ++++++++++++++++++++++
 1 file changed, 78 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index fb74cd88ed98c..c8d5648203238 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -6,16 +6,20 @@
  */
 #define _GNU_SOURCE
 #include <errno.h>
+#include <fcntl.h>
 #include <linux/compiler.h>
 #include <linux/magic.h>
+#include <linux/userfaultfd.h>
 #include <mm/hugepage_settings.h>
 #include <pthread.h>
 #include <stdbool.h>
 #include <stddef.h>
 #include <stdlib.h>
 #include <string.h>
+#include <sys/ioctl.h>
 #include <sys/mman.h>
 #include <sys/stat.h>
+#include <sys/syscall.h>
 #include <sys/vfs.h>
 #include <unistd.h>
 
@@ -1030,4 +1034,78 @@ TEST_F(accounting, private_unreserved_alloc_rollback)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test failed unreserved allocation rollback on a MAP_SHARED|MAP_NORESERVE
+ * mapping. A failing UFFDIO_COPY (invalid src) allocates a folio from the
+ * subpool minimum reserve and rolls it back via restore_reserve_on_error();
+ * rollback must return the reservation to the subpool rather than leaking a
+ * global reservation or subpool usage.
+ */
+TEST_F(accounting, shared_unreserved_alloc_rollback)
+{
+	struct uffdio_register uffd_reg = { 0 };
+	struct uffdio_copy uffd_copy = { 0 };
+	struct uffdio_api uffd_api = { 0 };
+	char file_path[128];
+	long nr_rollbacks;
+	void *addr;
+	long uffd;
+	long i;
+	int fd;
+
+	uffd = syscall(__NR_userfaultfd, O_CLOEXEC | O_NONBLOCK);
+	if (uffd < 0)
+		SKIP(return, "userfaultfd not available");
+
+	uffd_api.api = UFFD_API;
+	ASSERT_EQ(ioctl(uffd, UFFDIO_API, &uffd_api), 0);
+
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	snprintf(file_path, sizeof(file_path), "%s/shared_rollback",
+		 self->ksys.spool->mount_dir);
+	fd = open(file_path, O_CREAT | O_RDWR, 0600);
+	ASSERT_GE(fd, 0);
+	ASSERT_EQ(ftruncate(fd, (off_t)self->hpage_size), 0);
+
+	addr = mmap(NULL, self->hpage_size, PROT_READ | PROT_WRITE,
+		    MAP_SHARED | MAP_NORESERVE, fd, 0);
+	ASSERT_NE(addr, MAP_FAILED);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	uffd_reg.range.start = (unsigned long)addr;
+	uffd_reg.range.len = self->hpage_size;
+	uffd_reg.mode = UFFDIO_REGISTER_MODE_MISSING;
+	ASSERT_EQ(ioctl(uffd, UFFDIO_REGISTER, &uffd_reg), 0);
+
+	/*
+	 * Trigger enough failed allocations to drain the subpool minimum
+	 * floor if rollback fails to return subpool reserves.
+	 */
+	nr_rollbacks = variant->min_hpages > 0 ? variant->min_hpages : 1;
+	for (i = 0; i < nr_rollbacks; i++) {
+		uffd_copy.dst = (unsigned long)addr;
+		uffd_copy.src = 0;
+		uffd_copy.len = self->hpage_size;
+		uffd_copy.mode = 0;
+		ASSERT_EQ(ioctl(uffd, UFFDIO_COPY, &uffd_copy), -1);
+		ASSERT_EQ(errno, EFAULT);
+		ASSERT_KERNEL_MATCHES_MODEL();
+	}
+
+	ASSERT_EQ(close(uffd), 0);
+	ASSERT_EQ(munmap(addr, self->hpage_size), 0);
+	ASSERT_EQ(close(fd), 0);
+	ASSERT_EQ(unlink(file_path), 0);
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

