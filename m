From: Felix Marti <felixmarti@microsoft.com>
Date: Sun, 13 Dec 2026 13:21:53 +0100
Subject: [PATCH net 1/2] net: mctp: test: take mctp_dev references with
 mctp_dev_hold()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-net-mctp-test-fixes-v1-1-7e1c1cc87e23@microsoft.com>
References: <20261213-net-mctp-test-fixes-v1-0-7e1c1cc87e23@microsoft.com>
In-Reply-To: <20261213-net-mctp-test-fixes-v1-0-7e1c1cc87e23@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797164514; l=2498;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=AlRvC90TVceTeZKFMg+UijKaBU6v1fvDJxEuojWugik=;
 b=mn3Q7yXAMPE69pGOtDVgC8GTyR8GBa99U9S9sVCgu0ynqVaQhyuHKuD1AsWMlO5Sky/2u9Ja/
 txtQkwwBsIlAZ4DHDAeAB4o9wBVJvCx/RzfoA1VxZQ+57vs9Orqo9wb
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_test_dst_setup() and mctp_test_route_gw_output() take a reference
on a test device's mctp_dev by calling __mctp_dev_get(). They do this
without holding rcu_read_lock(), which __mctp_dev_get() requires. With
CONFIG_PROVE_LOCKING, the first test that uses the helper triggers:

  WARNING: suspicious RCU usage
  net/mctp/device.c:32 suspicious rcu_dereference_check() usage!
  ...
   __mctp_dev_get from mctp_test_dst_setup+0x64/0x110
   mctp_test_dst_setup from mctp_test_fragment+0xb4/0x6a0

Both callers reach the same rcu_dereference() in __mctp_dev_get(). Once
the first caller triggers the warning, that site does not report the
gateway caller separately.

The test fixture already owns a reference to dev->mdev, so no lookup is
needed. Take the destination's reference directly with
mctp_dev_hold(); mctp_dst_release() is unchanged.

Found while running the MCTP KUnit tests with PROVE_LOCKING for an
unrelated series. On net, all 94 MCTP KUnit tests passed without an RCU
warning on ARM with PROVE_LOCKING and on UML with KASAN and
PROVE_LOCKING. Reverting either change alone on ARM restored the
warning at that caller; all 94 tests still passed. GitHub Copilot
helped draft the code and changelog, and I reviewed them.

Fixes: 269936db5eb3 ("net: mctp: separate routing database from routing operations")
Fixes: 48e1736e5dc1 ("net: mctp: test: Add tests for gateway routes")
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 net/mctp/test/route-test.c | 2 +-
 net/mctp/test/utils.c      | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/net/mctp/test/route-test.c b/net/mctp/test/route-test.c
index f05f75bf93e0..105ff847547a 100644
--- a/net/mctp/test/route-test.c
+++ b/net/mctp/test/route-test.c
@@ -1372,7 +1372,7 @@ static void mctp_test_route_gw_output(struct kunit *test)
 	dev->ndev->header_ops = &ops;
 
 	dst.dev = dev->mdev;
-	__mctp_dev_get(dst.dev->dev);
+	mctp_dev_hold(dst.dev);
 	dst.mtu = 68;
 	dst.nexthop = 9;
 
diff --git a/net/mctp/test/utils.c b/net/mctp/test/utils.c
index 6b131084a249..9c05660646d4 100644
--- a/net/mctp/test/utils.c
+++ b/net/mctp/test/utils.c
@@ -198,7 +198,7 @@ void mctp_test_dst_setup(struct kunit *test, struct mctp_dst *dst,
 	memset(dst, 0, sizeof(*dst));
 
 	dst->dev = dev->mdev;
-	__mctp_dev_get(dst->dev->dev);
+	mctp_dev_hold(dst->dev);
 	dst->mtu = mtu;
 	dst->output = mctp_test_dst_output;
 	dst->saddr = MCTP_ADDR_NULL;

-- 
Git-157)

