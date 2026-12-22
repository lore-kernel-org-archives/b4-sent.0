From: Yu Gao <evangao.dev@foxmail.com>
Date: Tue, 22 Dec 2026 13:16:30 +0800
Subject: [PATCH ipsec 1/3] xfrm: iptfs: orphan subsequent skbs before
 aggregation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-wave1b-iptfs-v1-1-f0ccb2f9f18c@foxmail.com>
References: <20261222-b4-wave1b-iptfs-v1-0-f0ccb2f9f18c@foxmail.com>
In-Reply-To: <20261222-b4-wave1b-iptfs-v1-0-f0ccb2f9f18c@foxmail.com>
To: netdev@vger.kernel.org, ipsec@lists.linux.dev, 
 Herbert Xu <herbert@gondor.apana.org.au>, 
 Steffen Klassert <steffen.klassert@secunet.com>
Cc: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Christian Hopps <chopps@labn.net>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797916590; l=1512;
 i=evangao.dev@foxmail.com; s=20261125; h=from:subject:message-id;
 bh=9J79jn8B7MwNcQHPe6VK3FNMxl3Hm02HNhss8SClW7I=;
 b=0HzOT35IK7tjnCpsnIcKVNg/tdGQCxhX4p0SJQ5WEel5kUueal4aOCr+zUyryNx1PkeWee02T
 ayWqMBcWl7PD/cIDKtA88CIFtwyzdFMQ7t3tszb7dTDqqhF8oD40KYZ
X-Developer-Key: i=evangao.dev@foxmail.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for evangao.dev@foxmail.com/20261125 with auth_id=1956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In iptfs_output_queued(), the aggregation loop calls skb_orphan(skb)
instead of skb_orphan(skb2) after unlinking skb2. The outer skb is
already unowned (orphaned in iptfs_first_skb() or newly allocated as a
final fragment), leaving skb2 attached to its originating socket.

When skb2 is appended to the outer frag_list, its destructor and socket
wmem reclamation are delayed until the outer packet is freed. When
iptfs_consume_frags() transfers skb2's fragments into skb, it shrinks
skb2->truesize before consume_skb(skb2) runs, which can break socket
wmem accounting for destructors such as sock_wfree().

Call skb_orphan(skb2) instead. Tested on the frag_list aggregation path
over veth/netns by tracing sock_wfree() relative to xfrm_output().

Fixes: 0e4fbf013fa5 ("xfrm: iptfs: add user packet (tunnel ingress) handling")
Cc: stable@vger.kernel.org
Signed-off-by: Yu Gao <evangao.dev@foxmail.com>
---
 net/xfrm/xfrm_iptfs.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/xfrm/xfrm_iptfs.c b/net/xfrm/xfrm_iptfs.c
index a0df08490..e6ce1226a 100644
--- a/net/xfrm/xfrm_iptfs.c
+++ b/net/xfrm/xfrm_iptfs.c
@@ -2302,7 +2302,7 @@ static void iptfs_output_queued(struct xfrm_state *x, struct sk_buff_head *list)
 			__skb_unlink(skb2, list);
 
 			/* Consider the buffer Tx'd and no longer owned */
-			skb_orphan(skb);
+			skb_orphan(skb2);
 
 			/* If we don't have a cksum in the packet we need to add
 			 * one before encapsulation.

-- 
Git-157)

