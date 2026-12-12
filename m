From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:32:27 +0100
Subject: [PATCH net 2/4] net: mctp: test: add KUnit test for dying bound
 socket lookup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-core-v1-2-3c9878fbb4fd@microsoft.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067948; l=5790;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=cFN8S11iSMbwVRl1/GbrRa+7eKoj9f/NfiJNvENW9CY=;
 b=RY4WiG/4YHSk6t0djCpiu21v/xDyG2mBrSXh1G+lqk9nj//tNw16KQtNYnOGIQ7aKndnKN0Wc
 6jB+AJDOhSzAnwXidV9Ys6CcvBQ4yM8h4ogQ7TIzvuVwVsl4tBz6EyC
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add mctp_test_bind_lookup_dying_sk to exercise mctp_lookup_bind() when a
bound SOCK_RCU_FREE socket has reached sk_refcnt == 0 prior to RCU
grace-period teardown:

1. Single-packet input skips a more specific zero-refcount peer bind and
   delivers to a live wildcard bind.
2. Multi-fragment SOM + EOM input allocates the reassembly key on the
   live wildcard bind without triggering refcount_t addition-on-zero on
   the dying peer bind.
3. Input matching only a zero-refcount bind returns -ENOENT cleanly.

Drafted with assistance from GitHub Copilot (Claude Opus 5.5) and
verified on net/main under ARCH=um (CONFIG_KASAN=y) and ARCH=arm
(CONFIG_PROVE_LOCKING=y), with revert-falsifiability verified under
ARCH=um (CONFIG_KASAN=y).

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 net/mctp/test/route-test.c | 112 +++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 112 insertions(+)

diff --git a/net/mctp/test/route-test.c b/net/mctp/test/route-test.c
index f05f75bf93e0..c81726d8afa1 100644
--- a/net/mctp/test/route-test.c
+++ b/net/mctp/test/route-test.c
@@ -1606,6 +1606,117 @@ static void mctp_test_bind_lookup(struct kunit *test)
 	__mctp_route_test_fini(test, dev, &dst, sock_ty0);
 }
 
+static void mctp_test_bind_lookup_dying_sk(struct kunit *test)
+{
+	static const struct mctp_test_bind_setup bind_peer20 = {
+		.name = "peer20", .bind_addr = MCTP_ADDR_ANY,
+		.bind_net = MCTP_NET_ANY, .bind_type = 1,
+		.have_peer = true, .peer_addr = 20, .peer_net = MCTP_NET_ANY,
+	};
+	static const struct mctp_test_bind_setup bind_any = {
+		.name = "any", .bind_addr = MCTP_ADDR_ANY,
+		.bind_net = MCTP_NET_ANY, .bind_type = 1,
+	};
+	static const struct mctp_test_bind_setup bind_ty2 = {
+		.name = "ty2", .bind_addr = MCTP_ADDR_ANY,
+		.bind_net = MCTP_NET_ANY, .bind_type = 2,
+	};
+	static const struct mctp_hdr hdr_frag1 =
+		RX_HDR(1, 20, 8, FL_E | FL_TO | (1 << MCTP_HDR_SEQ_SHIFT) | 2);
+	static const struct mctp_hdr hdr_frag0 =
+		RX_HDR(1, 20, 8, FL_S | FL_TO | 2);
+	static const struct mctp_hdr hdr_single = LK(20, 8);
+	struct socket *sock_ty0, *sock_any = NULL, *sock_peer = NULL;
+	struct sk_buff *skb1, *skb2, *skb3, *skb4, *skb_rx;
+	unsigned int saved_peer, saved_ty2;
+	struct socket *sock_ty2 = NULL;
+	struct mctp_test_dev *dev;
+	struct mctp_dst dst;
+	u8 ty1 = 1, ty2 = 2;
+	u8 payload = 0x5a;
+	int rc;
+
+	__mctp_route_test_init(test, &dev, &dst, &sock_ty0, 1);
+
+	mctp_test_bind_run(test, &bind_any, &rc, &sock_any);
+	if (rc)
+		goto err_cleanup_socks;
+	mctp_test_bind_run(test, &bind_peer20, &rc, &sock_peer);
+	if (rc)
+		goto err_cleanup_socks;
+	mctp_test_bind_run(test, &bind_ty2, &rc, &sock_ty2);
+	if (rc)
+		goto err_cleanup_socks;
+
+	skb1 = mctp_test_create_skb_data(&hdr_single, &ty1);
+	skb2 = mctp_test_create_skb_data(&hdr_frag0, &ty1);
+	skb3 = mctp_test_create_skb_data(&hdr_frag1, &payload);
+	skb4 = mctp_test_create_skb_data(&hdr_frag0, &ty2);
+	if (!skb1 || !skb2 || !skb3 || !skb4) {
+		kfree_skb(skb1);
+		kfree_skb(skb2);
+		kfree_skb(skb3);
+		kfree_skb(skb4);
+		rc = -ENOMEM;
+		goto err_cleanup_socks;
+	}
+
+	/* Directly set sk_refcnt to 0 on the hashed sockets to deterministically
+	 * model the SOCK_RCU_FREE window after sk_common_release() drops the
+	 * final reference before RCU unhash/destruction completes.
+	 */
+	saved_peer = refcount_read(&sock_peer->sk->sk_refcnt);
+	saved_ty2 = refcount_read(&sock_ty2->sk->sk_refcnt);
+	refcount_set(&sock_peer->sk->sk_refcnt, 0);
+	refcount_set(&sock_ty2->sk->sk_refcnt, 0);
+
+	/* 1. Single-packet message skips dying peer20 bind and delivers to any */
+	mctp_test_skb_set_dev(skb1, dev);
+	rc = mctp_dst_input(&dst, skb1);
+	KUNIT_EXPECT_EQ(test, rc, 0);
+	KUNIT_EXPECT_EQ(test, refcount_read(&sock_peer->sk->sk_refcnt), 0);
+
+	skb_rx = skb_recv_datagram(sock_any->sk, MSG_DONTWAIT, &rc);
+	KUNIT_EXPECT_NOT_NULL(test, skb_rx);
+	kfree_skb(skb_rx);
+
+	/* 2. Multi-fragment message allocates key on fallback socket without
+	 *    resurrecting dying peer20 socket via sock_hold() on refcnt 0.
+	 */
+	mctp_test_skb_set_dev(skb2, dev);
+	rc = mctp_dst_input(&dst, skb2);
+	KUNIT_EXPECT_EQ(test, rc, 0);
+	KUNIT_EXPECT_EQ(test, refcount_read(&sock_peer->sk->sk_refcnt), 0);
+
+	mctp_test_skb_set_dev(skb3, dev);
+	rc = mctp_dst_input(&dst, skb3);
+	KUNIT_EXPECT_EQ(test, rc, 0);
+
+	skb_rx = skb_recv_datagram(sock_any->sk, MSG_DONTWAIT, &rc);
+	KUNIT_EXPECT_NOT_NULL(test, skb_rx);
+	kfree_skb(skb_rx);
+
+	/* 3. Dying bind with no wildcard fallback returns -ENOENT cleanly */
+	mctp_test_skb_set_dev(skb4, dev);
+	rc = mctp_dst_input(&dst, skb4);
+	KUNIT_EXPECT_EQ(test, rc, -ENOENT);
+	KUNIT_EXPECT_EQ(test, refcount_read(&sock_ty2->sk->sk_refcnt), 0);
+
+	refcount_set(&sock_peer->sk->sk_refcnt, saved_peer);
+	refcount_set(&sock_ty2->sk->sk_refcnt, saved_ty2);
+	rc = 0;
+
+err_cleanup_socks:
+	if (sock_ty2)
+		sock_release(sock_ty2);
+	if (sock_peer)
+		sock_release(sock_peer);
+	if (sock_any)
+		sock_release(sock_any);
+	__mctp_route_test_fini(test, dev, &dst, sock_ty0);
+	KUNIT_ASSERT_EQ(test, rc, 0);
+}
+
 static void mctp_test_route_output_direct_no_eids(struct kunit *test)
 {
 	struct mctp_dst dst = { 0 };
@@ -1740,6 +1851,7 @@ static struct kunit_case mctp_test_cases[] = {
 	KUNIT_CASE_PARAM(mctp_test_route_gw_mtu, mctp_route_gw_mtu_gen_params),
 	KUNIT_CASE(mctp_test_route_gw_output),
 	KUNIT_CASE_PARAM(mctp_test_bind_lookup, mctp_bind_lookup_gen_params),
+	KUNIT_CASE(mctp_test_bind_lookup_dying_sk),
 	KUNIT_CASE(mctp_test_route_output_direct_no_eids),
 	KUNIT_CASE(mctp_test_route_output_gw_no_eids),
 	KUNIT_CASE(mctp_test_route_output_extaddr_no_eids),

-- 
Git-157)

