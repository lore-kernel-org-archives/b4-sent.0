From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:32:26 +0100
Subject: [PATCH net 1/4] net: mctp: pin bound socket with
 refcount_inc_not_zero() in lookup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-net-mctp-core-v1-1-3c9878fbb4fd@microsoft.com>
References: <20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com>
In-Reply-To: <20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com>
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067948; l=3496;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=J8KNr3NX/umnzr9hhfg8iKuL644Hf3Kua+EOR+ov6oo=;
 b=/surAix/ZEeR8sPcnnmQREIbnaPeyuj3fAqw6wc2Iw/5xqhtU+lVwj2zYeRbUt7wj7ql4eT93
 qq9IrL1YgS+CVn6G+QTaVpJZJVhrX91osJOFrWx+Y/qyvg5+83aW30D
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mctp_bind() sets SOCK_RCU_FREE so mctp_lookup_bind() can traverse
net->mctp.binds[] under rcu_read_lock(). When a bound socket closes, an
RCU reader in mctp_lookup_bind_details() can load sk from
net->mctp.binds[] just before mctp_sk_unhash() removes it and observe
sk->sk_refcnt == 0 after sk_common_release() drops the final socket
reference prior to RCU grace-period destruction.

mctp_lookup_bind_details() currently returns a matching mctp_sock
without checking or incrementing sk->sk_refcnt. A single-packet message
can then queue onto a dying socket instead of falling back to a wider
live bind, while a multi-fragment SOM message passes the zero-refcount
socket to mctp_key_alloc() -> sock_hold() (and subsequently
mctp_key_unref() when mctp_key_add() rejects SOCK_DEAD), triggering
refcount_t addition-on-zero and underflow warnings (and panicking under
panic_on_warn).

Acquire a reference on the matched socket via refcount_inc_not_zero()
inside mctp_lookup_bind_details() (continuing the widening-scope lookup
if sk_refcnt is already zero), and release that reference in
mctp_dst_input() once sock_queue_rcv_skb() or mctp_key_alloc() has
completed.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) while auditing OpenBMC MCTP socket
teardown; the live RCU unhash race window was not triggered directly,
and the fix was validated on net/main with the in-tree KUnit test in the
next commit, which forces sk_refcnt to 0 on hashed sockets (all net/mctp
KUnit tests passing under ARCH=um CONFIG_KASAN=y and ARCH=arm
CONFIG_PROVE_LOCKING=y; reverting this fix under ARCH=um triggers the
refcount_t addition-on-zero and underflow warnings).

Fixes: 833ef3b91de6 ("mctp: Populate socket implementation")
Fixes: 52024cd6ec71 ("net: mctp: Set SOCK_RCU_FREE")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 net/mctp/route.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/net/mctp/route.c b/net/mctp/route.c
index 96fd75ea791b..1a3c8f6fa488 100644
--- a/net/mctp/route.c
+++ b/net/mctp/route.c
@@ -72,12 +72,16 @@ static struct mctp_sock *mctp_lookup_bind_details(struct net *net,
 		if (!mctp_address_matches(msk->bind_local_addr, dest))
 			continue;
 
+		if (!refcount_inc_not_zero(&sk->sk_refcnt))
+			continue;
+
 		return msk;
 	}
 
 	return NULL;
 }
 
+/* Returns a socket with an incremented refcount; caller must sock_put(). */
 static struct mctp_sock *mctp_lookup_bind(struct net *net, struct sk_buff *skb)
 {
 	struct mctp_sock *msk;
@@ -436,6 +440,7 @@ static int mctp_dst_input(struct mctp_dst *dst, struct sk_buff *skb)
 	struct mctp_sk_key *key, *any_key = NULL;
 	struct net *net = dev_net(skb->dev);
 	struct mctp_sock *msk;
+	bool msk_held = false;
 	struct mctp_hdr *mh;
 	unsigned int netid;
 	unsigned long f;
@@ -503,8 +508,11 @@ static int mctp_dst_input(struct mctp_dst *dst, struct sk_buff *skb)
 			}
 		}
 
-		if (!key && !msk && (tag & MCTP_HDR_FLAG_TO))
+		if (!key && !msk && (tag & MCTP_HDR_FLAG_TO)) {
 			msk = mctp_lookup_bind(net, skb);
+			if (msk)
+				msk_held = true;
+		}
 
 		if (!msk) {
 			rc = -ENOENT;
@@ -623,6 +631,8 @@ static int mctp_dst_input(struct mctp_dst *dst, struct sk_buff *skb)
 	}
 	if (any_key)
 		mctp_key_unref(any_key);
+	if (msk_held)
+		sock_put(&msk->sk);
 out:
 	kfree_skb(skb);
 	return rc;

-- 
Git-157)

