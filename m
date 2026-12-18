From: Ackerley Tng <ackerleytng@google.com>
Date: Fri, 18 Dec 2026 11:19:31 -0800
Subject: [PATCH 4/5] selftests/mm: use barrier() and noinline from
 linux/compiler.h
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mm-selftest-cleanup-v1-4-cbd99a2afcaa@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797621579; l=1296;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=hp/XBw+JYyOwN9Q6uu4DPG1Gk0bgUHHQB+ePevG93tc=;
 b=Nd4CDkPgEBpFR0EEQ2HneY4inhkJ1Sb8PKPtl6NX8zLhJwjoR/XnEX/fAYahm/ewDnmg+6us/
 wPhoOal4UJ5Dr1Kwi8mjOBU3+Mqt5nOTVEbywiBo8OM8PLxrtaULiPH
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With the shared tools headers in the include path, the protection key
helpers no longer need to define their own compiler barrier and noinline
macros. Include the shared compiler header so these definitions stay
consistent with the rest of the kernel tools tree.

No functional change intended.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/mm/pkey-helpers.h | 6 +-----
 1 file changed, 1 insertion(+), 5 deletions(-)

diff --git a/tools/testing/selftests/mm/pkey-helpers.h b/tools/testing/selftests/mm/pkey-helpers.h
index 25909e3b9f7d5..6e8fe06dbf7b8 100644
--- a/tools/testing/selftests/mm/pkey-helpers.h
+++ b/tools/testing/selftests/mm/pkey-helpers.h
@@ -14,6 +14,7 @@
 #include <ucontext.h>
 #include <sys/mman.h>
 
+#include <linux/compiler.h>
 #include <linux/mman.h>
 #include <linux/types.h>
 
@@ -78,11 +79,6 @@ void abort_hooks(void);
 	}								\
 } while (0)
 
-#define barrier() __asm__ __volatile__("": : :"memory")
-#ifndef noinline
-# define noinline __attribute__((noinline))
-#endif
-
 int sys_pkey_alloc(unsigned long flags, unsigned long init_val);
 int sys_pkey_free(unsigned long pkey);
 int sys_mprotect_pkey(void *ptr, size_t size, unsigned long orig_prot,

-- 
2.98.0.rc2.307.g244b56dba8-goog

