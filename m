From: Ackerley Tng <ackerleytng@google.com>
Date: Fri, 18 Dec 2026 11:19:29 -0800
Subject: [PATCH 2/5] selftests/mm: add tools/include to CFLAGS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mm-selftest-cleanup-v1-2-cbd99a2afcaa@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797621579; l=1826;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=S7MegH4wB2T/gKpmDM1DmLvwv2+W9RpAO8pExwh+BXM=;
 b=BSJHyJLKeEvjpyTnLnnD0ElRat49oxdnO4T6gd2zCK1pFOQJUvOpvcIKvSMzx7dv1eRW7FMdq
 9lLvTg8Km8KCE3hbiE+atSvF74d+KhWY31LXt2xSQ+uE9Im2nHTFJ+P
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Lisa Wang <wyihan@google.com>

Include the shared tools header directory when building memory
management selftests so tests can reuse standard kernel-style helpers
such as min, max, error-pointer macros, and compiler annotations instead
of redefining them locally.

Remove the now-duplicate local integer typedefs from the protection key
helpers since the shared types header provides them.

No functional change intended.

Signed-off-by: Lisa Wang <wyihan@google.com>
Co-developed-by: Ackerley Tng <ackerleytng@google.com>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 tools/testing/selftests/mm/Makefile       | 2 +-
 tools/testing/selftests/mm/pkey-helpers.h | 6 ------
 2 files changed, 1 insertion(+), 7 deletions(-)

diff --git a/tools/testing/selftests/mm/Makefile b/tools/testing/selftests/mm/Makefile
index 0ea72e9979347..4caa8f85f94aa 100644
--- a/tools/testing/selftests/mm/Makefile
+++ b/tools/testing/selftests/mm/Makefile
@@ -37,7 +37,7 @@ endif
 # LDLIBS.
 MAKEFLAGS += --no-builtin-rules
 
-CFLAGS = -Wall -O2 -I $(top_srcdir) -I $(top_srcdir)/tools/lib
+CFLAGS = -Wall -O2 -I $(top_srcdir) -I $(top_srcdir)/tools/lib -I $(top_srcdir)/tools/include
 CFLAGS += $(EXTRA_CFLAGS) $(KHDR_INCLUDES) $(TOOLS_INCLUDES)
 CFLAGS += -Wunreachable-code
 LDLIBS = -lrt -lpthread -lm
diff --git a/tools/testing/selftests/mm/pkey-helpers.h b/tools/testing/selftests/mm/pkey-helpers.h
index 1531e1364b6d4..25909e3b9f7d5 100644
--- a/tools/testing/selftests/mm/pkey-helpers.h
+++ b/tools/testing/selftests/mm/pkey-helpers.h
@@ -19,12 +19,6 @@
 
 #include "kselftest.h"
 
-/* Define some kernel-like types */
-typedef __u8	u8;
-typedef __u16	u16;
-typedef __u32	u32;
-typedef uint64_t u64;
-
 #define PTR_ERR_ENOTSUP ((void *)-ENOTSUP)
 
 #ifndef DEBUG_LEVEL

-- 
2.98.0.rc2.307.g244b56dba8-goog

