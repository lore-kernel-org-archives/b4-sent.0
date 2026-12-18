From: Ackerley Tng <ackerleytng@google.com>
Date: Fri, 18 Dec 2026 11:19:32 -0800
Subject: [PATCH 5/5] selftests/mm: use compiler attribute macros from
 linux/compiler.h
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mm-selftest-cleanup-v1-5-cbd99a2afcaa@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797621579; l=1794;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=zZE6A33CLGDj73dPd1CWZsPZme2lMEJh82J0tYZWaO8=;
 b=8s70BPn/VaY9uCG2M38BCg2OZ78w8wAGxMWrc5Jpkv8T9z/GqrGxjlYXeWYe4SRocgvxpnNWH
 UTQXGXXI8DiDlb7VWu7Os0zXuP47ghb1lfJWmkB6pVL6CQZUPHS1gtA
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Replace raw GCC attribute annotations for unused parameters and alignment
with the standard kernel-style attribute macros provided by the shared
tools compiler header.

No functional change intended.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/mm/pagemap_ioctl.c   | 3 ++-
 tools/testing/selftests/mm/protection_keys.c | 4 ++--
 2 files changed, 4 insertions(+), 3 deletions(-)

diff --git a/tools/testing/selftests/mm/pagemap_ioctl.c b/tools/testing/selftests/mm/pagemap_ioctl.c
index 03898b4f6cdab..ae07d91c570ef 100644
--- a/tools/testing/selftests/mm/pagemap_ioctl.c
+++ b/tools/testing/selftests/mm/pagemap_ioctl.c
@@ -7,6 +7,7 @@
 #include <sys/mman.h>
 #include <errno.h>
 #include <malloc.h>
+#include <linux/compiler.h>
 #include <linux/types.h>
 #include <linux/mman.h>
 #include <linux/memfd.h>
@@ -1641,7 +1642,7 @@ static void zeropfn_tests(void)
 	munmap(mmap_mem, mem_size);
 }
 
-int main(int __attribute__((unused)) argc, char *argv[])
+int main(int __maybe_unused argc, char *argv[])
 {
 	int shmid, fd, ret;
 	size_t mem_size, buf_size, i;
diff --git a/tools/testing/selftests/mm/protection_keys.c b/tools/testing/selftests/mm/protection_keys.c
index 42675ab6f4ea0..b7e18afedc445 100644
--- a/tools/testing/selftests/mm/protection_keys.c
+++ b/tools/testing/selftests/mm/protection_keys.c
@@ -70,9 +70,9 @@ noinline int read_ptr(int *ptr)
  */
 #if defined(__powerpc64__) || defined(__aarch64__)
 /* This way, both 4K and 64K alignment are maintained */
-__attribute__((__aligned__(65536)))
+__aligned(65536)
 #else
-__attribute__((__aligned__(PAGE_SIZE)))
+__aligned(PAGE_SIZE)
 #endif
 static void lots_o_noops_around_write(int *write_to_me)
 {

-- 
2.98.0.rc2.307.g244b56dba8-goog

