From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH net-next v2 0/2] net: mctp: test: fix RCU usage and gateway
 test teardown
Date: Mon, 14 Dec 2026 17:53:17 +0100
Message-Id: <20261214-net-mctp-test-fixes-v2-0-68d602869395@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/32OwQ6CMBBEf4Xs2TW0qIgn/8Nw0GUrNYGS7kowh
 H+34N3jZObNzAzC0bPAJZsh8ujFhz4Ju8uA2nv/ZPRN0mBzezLWFNizYkc6oLIoOj+xoHFEVXP
 IXXmsIJFD5M1I4A1WoOdJof458n68mHQtXbOtFw3xsx0YzUb83RoN5liyIUN0LtkW185TDBKc7
 il0UC/L8gXlYk5C1gAAAA==
X-Change-ID: 20261213-net-mctp-test-fixes-1fcc9d40f759
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267199; l=2529;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=CVVHSdl7ld6tV4Q0ZoKCObSTpHUuWwebVW+xRMcwWhc=;
 b=s3XQsc+K6U0HX9NaqrWMZ154kXvTptlcj8Lvh5pK+iXm94dM2IVByDU+s1mva0WT425cP1Qku
 owTRranCEQfBroKk+vhJiX5G++5hoG/j19IVv+T6T122pS1AHXwhY81
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for the MCTP KUnit tests.

Patch 1 fixes a "suspicious RCU usage" warning seen when the route
tests first run with PROVE_LOCKING. Two test paths call
__mctp_dev_get() without rcu_read_lock(), only to take a reference on an
mctp_dev that the test already owns; they now use mctp_dev_hold().

Patch 2 fixes teardown of the gateway output test. The test never
destroyed its device, which kept header_ops pointing at the test's
stack after it returned. It also listed a stack-allocated neighbour on
the global list without neigh_lock.

Testing, on net-next:
- MCTP KUnit: 95/95 on ARM with PROVE_LOCKING and on UML with KASAN and
  PROVE_LOCKING, both with NET_DEV_REFCNT_TRACKER. Neither run reported
  an RCU warning, lockdep splat or KASAN error.
- Without the series, the ARM run reports the RCU warning from
  mctp_test_dst_setup(). Reverting either half of patch 1 alone brings
  the warning back at that caller.
- A temporary KUnit case run after the gateway test counted the
  registered mctptest netdevs: 1 without patch 2, 0 with it.
- GCC and Clang W=1 builds of net/mctp after each patch, and sparse
  (C=2) on net/mctp: no diagnostics.

GitHub Copilot helped draft both patches and this cover letter, and I
reviewed them.

---
Changes in v2:
- Retargeted to net-next (Jeremy).
- Added Jeremy's Reviewed-by to patch 1.
- Patch 2, reworked following Jeremy's review:
  - Destroy the device through a KUnit action, so the skb allocation
    check is a plain KUNIT_ASSERT_NOT_NULL().
  - Allocate the neighbour from the heap and add it under neigh_lock;
    device unregister removes and frees it. neigh_lock is no longer
    held across mctp_dst_output().
  - Keep KUNIT_EXPECT_EQ() next to the mctp_dst_output() call it checks.
  - Keep the skb_push() assertion in the header_ops callback.
  - Make the header_ops static, and drop the comment about the stack
    header_ops.
- v1: https://lore.kernel.org/r/20261213-net-mctp-test-fixes-v1-0-7e1c1cc87e23@microsoft.com

---
Felix Marti (2):
      net: mctp: test: take mctp_dev references with mctp_dev_hold()
      net: mctp: test: fix gateway output test teardown

 net/mctp/test/route-test.c | 65 ++++++++++++++++++++++++++++++----------------
 net/mctp/test/utils.c      |  2 +-
 2 files changed, 44 insertions(+), 23 deletions(-)
---
base-commit: 5522001ea087422dccd05018e1b7ec9dc1060cd7
change-id: 20261213-net-mctp-test-fixes-1fcc9d40f759

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

