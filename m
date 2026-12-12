From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:32:29 +0100
Subject: [PATCH net 4/4] net: mctp: test: add KUnit test for failed
 mctp_register_netdev() rollback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-core-v1-4-3c9878fbb4fd@microsoft.com>
References: <20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com>
In-Reply-To: <20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067948; l=2789;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=3ZN+fgSQTl1Vd+BvXGm01EZSTZn2FA2oq7SQJsZS+qg=;
 b=T37gVKeg66+Wtgc3gG7FAiMZYtP0f2rpxgTXktQ2OnXhNagC1i2YS3rcsi/gmiCMkNNtXs5Ko
 SEfpA7A/JfjCN9+jOQXFEpjETfFvcus2P9wn3Uyt5a0xixMmS+m70Fs
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add mctp_test_register_netdev_duplicate_name to verify that when
mctp_register_netdev() fails with -EEXIST on a colliding interface name
before NETDEV_REGISTER notifiers run, dev->mctp_ptr is cleared and the
netdev reference acquired by mctp_add_dev() is released back to its
post-alloc_netdev() baseline.

Drafted with assistance from GitHub Copilot (Claude Opus 5.5) and
verified on net/main under ARCH=um (CONFIG_KASAN=y) and ARCH=arm
(CONFIG_PROVE_LOCKING=y), with revert-falsifiability verified under
ARCH=um (CONFIG_KASAN=y).

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 net/mctp/test/route-test.c | 45 +++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 45 insertions(+)

diff --git a/net/mctp/test/route-test.c b/net/mctp/test/route-test.c
index c81726d8afa1..b215613bf5a8 100644
--- a/net/mctp/test/route-test.c
+++ b/net/mctp/test/route-test.c
@@ -1828,6 +1828,50 @@ static void mctp_test_route_output_extaddr_no_eids(struct kunit *test)
 	mctp_test_destroy_dev(dev);
 }
 
+static netdev_tx_t mctp_test_dup_start_xmit(struct sk_buff *skb,
+					    struct net_device *ndev)
+{
+	kfree_skb(skb);
+	return NETDEV_TX_OK;
+}
+
+static const struct net_device_ops mctp_test_dup_netdev_ops = {
+	.ndo_start_xmit = mctp_test_dup_start_xmit,
+};
+
+static void mctp_test_dup_setup(struct net_device *ndev)
+{
+	ndev->type = ARPHRD_MCTP;
+	ndev->mtu = MCTP_DEV_TEST_MTU;
+	ndev->netdev_ops = &mctp_test_dup_netdev_ops;
+}
+
+static void mctp_test_register_netdev_duplicate_name(struct kunit *test)
+{
+	struct mctp_test_dev *existing;
+	struct net_device *dup;
+	int init_refs, rc;
+
+	existing = mctp_test_create_dev();
+	KUNIT_ASSERT_NOT_NULL(test, existing);
+
+	dup = alloc_netdev(0, existing->ndev->name, NET_NAME_PREDICTABLE,
+			   mctp_test_dup_setup);
+	if (!dup) {
+		mctp_test_destroy_dev(existing);
+		KUNIT_FAIL_AND_ABORT(test, "alloc_netdev failed");
+	}
+
+	init_refs = netdev_refcnt_read(dup);
+	rc = mctp_register_netdev(dup, NULL, MCTP_PHYS_BINDING_SMBUS);
+	KUNIT_EXPECT_EQ(test, rc, -EEXIST);
+	KUNIT_EXPECT_NULL(test, rcu_access_pointer(dup->mctp_ptr));
+	KUNIT_EXPECT_EQ(test, netdev_refcnt_read(dup), init_refs);
+
+	free_netdev(dup);
+	mctp_test_destroy_dev(existing);
+}
+
 static struct kunit_case mctp_test_cases[] = {
 	KUNIT_CASE_PARAM(mctp_test_fragment, mctp_frag_gen_params),
 	KUNIT_CASE_PARAM(mctp_test_rx_input, mctp_rx_input_gen_params),
@@ -1855,6 +1899,7 @@ static struct kunit_case mctp_test_cases[] = {
 	KUNIT_CASE(mctp_test_route_output_direct_no_eids),
 	KUNIT_CASE(mctp_test_route_output_gw_no_eids),
 	KUNIT_CASE(mctp_test_route_output_extaddr_no_eids),
+	KUNIT_CASE(mctp_test_register_netdev_duplicate_name),
 	{}
 };
 

-- 
Git-157)

