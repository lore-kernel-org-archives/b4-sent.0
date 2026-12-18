From: Ackerley Tng <ackerleytng@google.com>
Subject: [PATCH 0/5] Add tools/include to CFLAGS for mm selftests
Date: Fri, 18 Dec 2026 11:19:27 -0800
Message-Id: <20261218-mm-selftest-cleanup-v1-0-cbd99a2afcaa@google.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAD+HJWsC/yXMQQrCMBBG4auUWTvQBKrFq4iLJP6xI20smbQUS
 u9u1OW3eG8nRRYoXZudMlZReacKc2ooDC49wfKoJtvas7Gm52lixRgLtHAY4dIys8Eleu+j7Vp
 HtZwzomy/6+3+ty7+hVC+KzqODyMfg7l3AAAA
X-Change-ID: 20261218-mm-selftest-cleanup-1e7fbbbf250a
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797621579; l=2647;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=3f7BSo1tOkGGXpCnfnUVAZwvx9cEF1+9ZVcIFRc1T5k=;
 b=YP1PD5ZwU4RZLSURi4v9lKbXd8mTt4XGcf/ZZy5ijiz5QDB0FsUC4ylyqJS32Ej86/wL1xnkz
 blEl3ZmGOXyBio30dAwmRLnh7g36B3J67WycMPv56sEQH+grjTpS4Hy
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds -I $(top_srcdir)/tools/include to the mm selftests Makefile so
tests can reuse standard kernel-style helpers.

I also cleaned up existing local redefinitions I could find in
tools/testing/selftests/mm/, hope that helps :)

== Motivation

This was separated out from the HugeTLB accounting selftests RFC as suggested by
Joshua Hahn [1] so that adding tools/include to the mm selftests build can be
discussed and merged independently.

The same need also came up earlier during review of the shmem memory-failure
selftest, where David Hildenbrand noted [2] that fallthrough should come from
<linux/compiler.h> rather than being redefined locally.

Hence, copy the pattern from other selftest suites (such as kvm and rseq).

== Awkward pre-refactoring in patch 1

I would have liked patch 2 to be the first patch, but patch 1 is a necessary
pre-refactor because adding tools/include in patch 2 shadows UAPI
<linux/types.h> with tools/include/linux/types.h (which typedefs u64 as
uint64_t) and would cause typedef conflicts and -Wformat warnings in the
protection key tests. Patch 1 aligns the typedefs with those in the new header
before patch 2 swaps the local redefinition out.

[1] https://lore.kernel.org/all/20261214110452.500509-1-joshua.hahnjy@gmail.com/
[2] https://lore.kernel.org/all/8a99f753-0713-4194-8eb5-90da0724e647@kernel.org/

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
Ackerley Tng (2):
      selftests/mm: use barrier() and noinline from linux/compiler.h
      selftests/mm: use compiler attribute macros from linux/compiler.h

Lisa Wang (3):
      selftests/mm: use uint64_t and PRIx64 for protection key u64 types
      selftests/mm: add tools/include to CFLAGS
      selftests/mm: replace FALLTHROUGH comments with fallthrough pseudo-keyword

 tools/testing/selftests/mm/Makefile          |  2 +-
 tools/testing/selftests/mm/cow.c             |  3 +-
 tools/testing/selftests/mm/gup_longterm.c    |  3 +-
 tools/testing/selftests/mm/memory-failure.c  |  3 +-
 tools/testing/selftests/mm/pagemap_ioctl.c   |  3 +-
 tools/testing/selftests/mm/pkey-arm64.h      |  4 +-
 tools/testing/selftests/mm/pkey-helpers.h    | 21 +++------
 tools/testing/selftests/mm/pkey-powerpc.h    |  4 +-
 tools/testing/selftests/mm/pkey-x86.h        |  2 +-
 tools/testing/selftests/mm/protection_keys.c | 68 ++++++++++++++--------------
 10 files changed, 54 insertions(+), 59 deletions(-)
---
base-commit: 93204efc930bd7e1d6c4ac323e77b7d1bd856023
change-id: 20261218-mm-selftest-cleanup-1e7fbbbf250a

Best regards,
--  
Ackerley Tng <ackerleytng@google.com>

