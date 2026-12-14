From: Felix Marti <felixmarti@microsoft.com>
Date: Mon, 14 Dec 2026 17:53:19 +0100
Subject: [PATCH net-next v2 2/2] net: mctp: test: fix gateway output test
 teardown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-net-mctp-test-fixes-v2-2-68d602869395@microsoft.com>
References: <20261214-net-mctp-test-fixes-v2-0-68d602869395@microsoft.com>
In-Reply-To: <20261214-net-mctp-test-fixes-v2-0-68d602869395@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 netdev@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267199; l=6380;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=Qd7fgbbSQmsEiCQ2teJQMCbRa0a2dG7QYZ4kIblohKM=;
 b=V2e/h6PEIzvEzKUWKlLcdabF4+VYkX+i/ml0wkz6wb0i/qozkZMKy9X/VxxfWGnLUjOrWcAVz
 Pn7FLPnI7ULD/9mjaCVi5qgvmeTzq320zVrGd5tYMil3H6m7FSR06dF
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_test_route_gw_output() creates a test device and points its
header_ops at a structure on the test's stack, but never destroys the
device. After the test returns, the device stays registered with
header_ops pointing at freed stack memory.

The test also lists a neighbour that lives on its stack on the global
init_net neighbour list, without holding neigh_lock. A concurrent
neighbour removal could unlink that entry and pass it to call_rcu() for
kfree(), and the test returns without waiting for an RCU grace period
after its own list_del_rcu().

Destroy the device through a KUnit action, so that it is also cleaned
up when an assertion fails, and make the header_ops static. Allocate
the neighbour from the heap and add it under neigh_lock, as
mctp_neigh_add() does. Unregistering the device then removes it and
frees it after a grace period, so the test no longer has to.

Assert that the skb allocation succeeded, and do it before the test
takes the destination's device reference. In the header_ops callback,
return -EINVAL when an address is missing instead of dereferencing it:
mctp_dst_output() passes no destination address when the neighbour
lookup fails, and AF_PACKET can pass no source address. Only inspect
the link-layer header on success: a failed neighbour lookup can leave
the MAC header unset.

Found by an AI-assisted review (GitHub Copilot) of the previous patch.
GitHub Copilot helped draft the code and changelog, and I reviewed
them. On net-next, all 95 MCTP KUnit tests passed with this patch on
ARM with PROVE_LOCKING and on UML with KASAN and PROVE_LOCKING. A
temporary KUnit case (not part of this patch) that runs after this
test found one mctptest netdev still registered without this patch,
and none with it. I did not reproduce the concurrent neighbour removal.

Fixes: 48e1736e5dc1 ("net: mctp: test: Add tests for gateway routes")
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 net/mctp/test/route-test.c | 63 ++++++++++++++++++++++++++++++----------------
 1 file changed, 42 insertions(+), 21 deletions(-)

diff --git a/net/mctp/test/route-test.c b/net/mctp/test/route-test.c
index d0bd5247e543..4a08c2a97eb3 100644
--- a/net/mctp/test/route-test.c
+++ b/net/mctp/test/route-test.c
@@ -1335,6 +1335,10 @@ static int test_dev_header_create(struct sk_buff *skb, struct net_device *dev,
 	struct kunit *test = current->kunit_test;
 	struct mctp_test_llhdr *hdr;
 
+	/* no daddr if the neighbour lookup fails; AF_PACKET may omit saddr */
+	if (!daddr || !saddr)
+		return -EINVAL;
+
 	hdr = skb_push(skb, sizeof(*hdr));
 	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, hdr);
 	skb_reset_mac_header(skb);
@@ -1346,6 +1350,11 @@ static int test_dev_header_create(struct sk_buff *skb, struct net_device *dev,
 	return 0;
 }
 
+static void mctp_test_destroy_dev_action(void *data)
+{
+	mctp_test_destroy_dev(data);
+}
+
 /* Test the dst_output path for a gateway-routed skb: we should have it
  * lookup the nexthop EID in the neighbour table, and call into
  * header_ops->create to resolve that to a lladdr. Our mock header_ops->create
@@ -1355,45 +1364,55 @@ static void mctp_test_route_gw_output(struct kunit *test)
 {
 	const unsigned char haddr_self[MCTP_TEST_LLADDR_LEN] = { 0xaa, 0x03 };
 	const unsigned char haddr_peer[MCTP_TEST_LLADDR_LEN] = { 0xaa, 0x02 };
-	const struct header_ops ops = {
+	static const struct header_ops ops = {
 		.create = test_dev_header_create,
 	};
-	struct mctp_neigh neigh = { 0 };
 	struct mctp_test_llhdr *ll_hdr;
 	struct mctp_dst dst = { 0 };
 	struct mctp_hdr hdr = { 0 };
 	struct mctp_test_dev *dev;
+	struct mctp_neigh *neigh;
 	struct sk_buff *skb;
 	unsigned char *buf;
 	int i, rc;
 
 	dev = mctp_test_create_dev_lladdr(sizeof(haddr_self), haddr_self);
 	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, dev);
+	rc = kunit_add_action_or_reset(test, mctp_test_destroy_dev_action, dev);
+	KUNIT_ASSERT_EQ(test, rc, 0);
 	dev->ndev->header_ops = &ops;
 
+	/* simple mctp_neigh_add for the gateway (not dest!) endpoint. Device
+	 * unregister removes and frees it.
+	 */
+	neigh = kzalloc_obj(*neigh);
+	KUNIT_ASSERT_NOT_NULL(test, neigh);
+	INIT_LIST_HEAD(&neigh->list);
+	neigh->dev = dev->mdev;
+	mctp_dev_hold(neigh->dev);
+	neigh->eid = 9;
+	neigh->source = MCTP_NEIGH_STATIC;
+	memcpy(neigh->ha, haddr_peer, sizeof(haddr_peer));
+	mutex_lock(&init_net.mctp.neigh_lock);
+	list_add_rcu(&neigh->list, &init_net.mctp.neighbours);
+	mutex_unlock(&init_net.mctp.neigh_lock);
+
+	/* construct enough for a future link-layer header, the provided
+	 * mctp header, and 4 bytes of data
+	 */
+	skb = alloc_skb(sizeof(*ll_hdr) + sizeof(hdr) + 4, GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, skb);
+
 	dst.dev = dev->mdev;
 	mctp_dev_hold(dst.dev);
 	dst.mtu = 68;
 	dst.nexthop = 9;
 
-	/* simple mctp_neigh_add for the gateway (not dest!) endpoint */
-	INIT_LIST_HEAD(&neigh.list);
-	neigh.dev = dev->mdev;
-	mctp_dev_hold(dev->mdev);
-	neigh.eid = 9;
-	neigh.source = MCTP_NEIGH_STATIC;
-	memcpy(neigh.ha, haddr_peer, sizeof(haddr_peer));
-	list_add_rcu(&neigh.list, &init_net.mctp.neighbours);
-
 	hdr.ver = 1;
 	hdr.src = 8;
 	hdr.dest = 10;
 	hdr.flags_seq_tag = FL_S | FL_E | FL_TO;
 
-	/* construct enough for a future link-layer header, the provided
-	 * mctp header, and 4 bytes of data
-	 */
-	skb = alloc_skb(sizeof(*ll_hdr) + sizeof(hdr) + 4, GFP_KERNEL);
 	skb->dev = dev->ndev;
 	__mctp_cb(skb);
 
@@ -1411,14 +1430,16 @@ static void mctp_test_route_gw_output(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, rc, 0);
 
 	mctp_dst_release(&dst);
-	list_del_rcu(&neigh.list);
-	mctp_dev_put(dev->mdev);
 
 	/* check that we have our header created with the correct neighbour */
-	ll_hdr = (void *)skb_mac_header(skb);
-	KUNIT_EXPECT_EQ(test, ll_hdr->magic, mctp_test_llhdr_magic);
-	KUNIT_EXPECT_MEMEQ(test, ll_hdr->src, haddr_self, sizeof(haddr_self));
-	KUNIT_EXPECT_MEMEQ(test, ll_hdr->dst, haddr_peer, sizeof(haddr_peer));
+	if (!rc) {
+		ll_hdr = (void *)skb_mac_header(skb);
+		KUNIT_EXPECT_EQ(test, ll_hdr->magic, mctp_test_llhdr_magic);
+		KUNIT_EXPECT_MEMEQ(test, ll_hdr->src, haddr_self,
+				   sizeof(haddr_self));
+		KUNIT_EXPECT_MEMEQ(test, ll_hdr->dst, haddr_peer,
+				   sizeof(haddr_peer));
+	}
 	kfree_skb(skb);
 }
 

-- 
Git-157)

