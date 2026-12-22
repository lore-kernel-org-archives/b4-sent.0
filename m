From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 22 Dec 2026 18:24:48 +0000
Subject: [PATCH net] net: gro: do not inflate truesize of socket-owned skbs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-gro-truesize-v1-1-614dfc9f072e@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6W8swGzVUF/RTzU+FrXQyq7aRFL/
 92oxxmYWeA0pePULDDO6jrmCnHTIN27PDDorTJkK4coImGwMRSb6PpmYNvuuiP7FPcRNXkae33
 9dmdkFlz+0qfrg6l8R1jXD+JeI4t1AAAA
X-Change-ID: 20261222-gro-truesize-e334a9efc151
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>
Cc: netdev@vger.kernel.org, bpf@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797963895; l=4957;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=kd4HY8Mb3VfbSpZ9q1ABmk0y/AXBZdG+wLx0sHC9FaQ=;
 b=bkJF1rOAsVbn+dM+yihYm+E2UAG9vNukzzqJgUvnF2qpWq+1r8I4MGf0/Ff9kc/3+JyDomLgR
 ubEr52x4UGFCJhe4mUAjPe7mcKYzOdTx4dZgjhAULwfXO0Uxo5nWLED
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 5e10da5385d2 ("skbuff: allow 'slow_gro' for skb carring
sock reference"), skbs that still carry a sock_wfree() owner can be
aggregated by GRO, and the GRO engine is expected to leave the owner's
sk_wmem_alloc unchanged. When skb_gro_receive() steals the frags of
such an skb, it sets

	new_truesize = SKB_TRUESIZE(skb_end_offset(skb));

and moves skb->truesize - new_truesize onto the aggregate.

That assumes skb->truesize covers the skb head. It does not when GRO
had to pull headers into the head first: pskb_expand_head() only
updates truesize when !skb->sk (or for sock_edemux), so for a
socket-owned skb the head can grow well past what was charged to the
socket. An IPv6 packet carrying a few KB of extension headers, sent
from an AF_PACKET socket with a 14 byte linear part over a veth with
GRO enabled and a jumbo MTU, gets its extension headers pulled by
ipv6_gro_pull_exthdrs() and hits this. A debug print in this branch
showed, at MTU 65535:

	truesize=37760 new_truesize=65792 skb_end_offset=65216

delta_truesize then wraps. The freed skb uncharges 65792 bytes from a
socket that was charged 37760 for it, and the aggregate's truesize is
reduced by the same amount. Whenever sk_wmem_alloc is small enough
when the freed skb is released, the refcount underflows and
saturates:

  refcount_t: underflow; use-after-free.
  WARNING: lib/refcount.c:37 at refcount_warn_saturate+0xad/0xe0, CPU#0: napi/vv-65/221
  Call Trace:
   sock_wfree+0x1cb/0x490
   skb_release_head_state+0x13c/0x1a0
   __napi_kfree_skb+0x1a/0x70
   gro_receive_skb+0x7ba/0xaa0
   veth_xdp_rcv+0x6d0/0xb20
   veth_poll+0x201/0x7d0
   __napi_poll+0x9d/0x4a0
   napi_threaded_poll_loop+0x508/0x6d0
   napi_threaded_poll+0x253/0x300
   kthread+0x2cd/0x3a0
   ret_from_fork+0x3b6/0x5e0
   ret_from_fork_asm+0x1a/0x30
  refcount_t: saturated; leaking memory.

A saturated sk_wmem_alloc never reaches zero, so the socket is never
freed and it pins its network namespace. User namespaces let an
unprivileged user create the netns, veth pair and packet socket
involved, so this can be triggered repeatedly by an unprivileged user
where unprivileged user namespaces are allowed. In a test that created
and deleted 20 network namespaces running the trigger, about 18 were
never freed.

When the head is larger than what was charged, fall back to the
frag_list merge path. It hands the skb's whole truesize and its socket
ownership to the aggregate, as it already does when the frags do not
fit, so sk_wmem_alloc stays balanced and the aggregate's truesize stays
accurate. Socket-owned skbs with a normal head are not affected.

Reproduced on net-main (v7.4-rc7) and on v7.0.14 with KASAN, both as
root and from an unprivileged user namespace, and on a stock Ubuntu
7.0.0-48-generic kernel as root. With this patch the reproducer gives
no refcount warning and no KASAN report, no namespaces leak, and a
GRO fuzzer still sees TCP, UDP and tunnel aggregation with all stream
data verified. A reproducer is available to the maintainers on
request.

The bug was found with a custom GRO/reassembly fuzzer. The analysis,
fix and testing were done with an AI coding assistant (Claude); I
reviewed and tested the change.

Fixes: 5e10da5385d2 ("skbuff: allow 'slow_gro' for skb carring sock reference")
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
The reproducer (a short Python script using veth and AF_PACKET) will be
sent off-list to the networking maintainers, per
Documentation/process/security-bugs.rst.
---
 net/core/gro.c | 12 ++++++++++--
 1 file changed, 10 insertions(+), 2 deletions(-)

diff --git a/net/core/gro.c b/net/core/gro.c
index c093fe388dfe..87aa28c47a9d 100644
--- a/net/core/gro.c
+++ b/net/core/gro.c
@@ -135,6 +135,16 @@ int skb_gro_receive(struct sk_buff *p, struct sk_buff *skb)
 		if (nr_frags > MAX_SKB_FRAGS)
 			goto merge;
 
+		/* all fragments truesize : remove (head size + sk_buff) */
+		new_truesize = SKB_TRUESIZE(skb_end_offset(skb));
+
+		/* pskb_expand_head() does not grow the truesize of a socket-owned
+		 * skb, so its head can be larger than what was charged for it.
+		 * Stealing the frags would then uncharge more than was charged.
+		 */
+		if (unlikely(new_truesize > skb->truesize))
+			goto merge;
+
 		offset -= headlen;
 		pinfo->nr_frags = nr_frags;
 		skbinfo->nr_frags = 0;
@@ -148,8 +158,6 @@ int skb_gro_receive(struct sk_buff *p, struct sk_buff *skb)
 		skb_frag_off_add(frag, offset);
 		skb_frag_size_sub(frag, offset);
 
-		/* all fragments truesize : remove (head size + sk_buff) */
-		new_truesize = SKB_TRUESIZE(skb_end_offset(skb));
 		delta_truesize = skb->truesize - new_truesize;
 
 		skb->truesize = new_truesize;

---
base-commit: 52ea7895c537e60cb3b6e15831ab729d3f9fac2e
change-id: 20261222-gro-truesize-e334a9efc151

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

