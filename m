From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH net 0/2] net: mctp: test: fix RCU usage and gateway test
 teardown
Date: Sun, 13 Dec 2026 13:21:52 +0100
Message-Id: <20261213-net-mctp-test-fixes-v1-0-7e1c1cc87e23@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQ6CQAxFr0K6tgkzggavYlho6WBNHMm0EBPC3
 am6fO/n/RWUi7DCpVqh8CIq7+wQDhXQ45ZHRhmcIdbxFGI4YmbDF9mExmqY5MOKIRF1Q1Onc9u
 Bl1Ph3+DhFTyA/i91vj+Z7PsH27YDHSokvXwAAAA=
X-Change-ID: 20261213-net-mctp-test-fixes-1fcc9d40f759
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797164514; l=2073;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=JHOJh7ZBlUYOwcuiYEcgftpFA0cwHxeRk6ThFcuAizA=;
 b=KsHB8/NOir5u75D4CGNyUc3XksHBccAs5Df8ncRJynIRqFGJl1xBYlU0HvgDZzRM3vHFxMFms
 iGvKG6XZib2C3ktKG9+bPn2FtKJidiOR11WZ7Sh2u3/qOPrf07mp26P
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
the global list without neigh_lock, where a concurrent neighbour
removal could free it, and did not wait for an RCU grace period before
returning.

The test helpers that insert routes, mctp_test_create_route_direct()
and mctp_test_create_route_gw(), also add to the route list without
RTNL. This series does not change them.

Testing, on net (035e85510185):
- MCTP KUnit: 94/94 on ARM with PROVE_LOCKING and on UML with KASAN and
  PROVE_LOCKING, both with NET_DEV_REFCNT_TRACKER. Neither run reported
  an RCU warning, lockdep splat or KASAN error.
- Without the series, the ARM run reports the RCU warning from
  mctp_test_dst_setup(). Reverting either half of patch 1 alone brings
  the warning back at that caller.
- A temporary probe at the end of the gateway test counted the
  registered mctptest netdevs: 1 without patch 2, 0 with it.
- GCC and Clang W=1 builds of net/mctp after each patch, and sparse
  (C=2) on net/mctp: no diagnostics.

GitHub Copilot helped draft both patches and this cover letter, and I
reviewed them.

---
Felix Marti (2):
      net: mctp: test: take mctp_dev references with mctp_dev_hold()
      net: mctp: test: fix gateway output test teardown

 net/mctp/test/route-test.c | 58 ++++++++++++++++++++++++++++++++--------------
 net/mctp/test/utils.c      |  2 +-
 2 files changed, 42 insertions(+), 18 deletions(-)
---
base-commit: 035e8551018552be3eb2fd78c886a0f09d24363e
change-id: 20261213-net-mctp-test-fixes-1fcc9d40f759

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

