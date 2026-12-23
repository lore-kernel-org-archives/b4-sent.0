From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/2] mm: zswap: stop usage from growing far past
 memory.zswap.max
Date: Wed, 23 Dec 2026 23:36:53 +0900
Message-Id: <20261223-zswap-max-recheck-v1-0-4303ee403756@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIXcK2sC/x3MSwqAMAwA0atI1gZMKgpeRVzUGjWIH1rQonh3i
 8u3mHkgiFcJ0GQPeDk16L4lUJ6Bm+02CeqQDFxwRcwG73DZA1cb0YubxS1YjyX1RGxM5SB1h5d
 R4/9su/f9ANY8d+djAAAA
To: Johannes Weiner <hannes@cmpxchg.org>, Yosry Ahmed <yosry@kernel.org>, 
 Nhat Pham <nphamcs@gmail.com>, Andrew Morton <akpm@linux-foundation.org>, 
 Tejun Heo <tj@kernel.org>, 
 =?utf-8?q?Michal_Koutn=C3=BD?= <mkoutny@suse.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, cgroups@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Shakeel Butt <shakeel.butt@linux.dev>, 
 Joanne Koong <joannelkoong@gmail.com>, 
 =?utf-8?q?Tom=C3=A1s_Senart?= <ts@perfloop.ai>, 
 Hao Jia <jiahao.kernel@gmail.com>, 
 "Kanchana P. Sridhar" <kanchanapsridhar2026@gmail.com>, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798036613; l=941;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=mPjL1/tgvbwEgj1Por37tmyG+Bf3Gi4zQtjYJf8v0e4=;
 b=mELspb4+ssdaPH3NWReLVSuDH3buLPPvCZiYQFU7gaGzq5uRFriaK1tFvO4ry9hsQBy9eIyl5
 W/xIWVggy7lDcQ+qBWs9bAa605pcWPfsp+Q2Vvu/6AMt7NQaQyw37UD
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mostly with large folios, zswap usage can grow far past
memory.zswap.max. Patch 1 fixes that and patch 2 adds a test.

In 220 runs of test_zswap per kernel, with the zswap shrinker off, the
new test failed 219 times without patch 1 and passed 219 times with it.
In the remaining run on each kernel, the program was OOM killed in
test_no_invasive_cgroup_shrink, which puts the program itself under a
memory.max of 2M.

---
Daejun Park (2):
      mm: zswap: check memory.zswap.max again after writeback
      selftests/cgroup: test memory.zswap.max with THP swapout

 mm/zswap.c                                  |   2 +-
 tools/testing/selftests/cgroup/test_zswap.c | 134 ++++++++++++++++++++++++++++
 2 files changed, 135 insertions(+), 1 deletion(-)
---
base-commit: 204d9a62039b78714199e4e77b03d07618af1f3e
change-id: 20261223-zswap-max-recheck-7f41b112336c

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

