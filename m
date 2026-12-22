From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 22 Dec 2026 21:57:43 +0000
Subject: [PATCH 6.1.y v2] tcp: ipv6: do not read ireq->pktopts from
 tcp_v6_send_synack()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-pktopts-6-1-y-v2-1-27e038e5244c@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6DIBREr2L+uhChEWNXvUfjAuFb0VQNH22J8
 e5Fu+5qMpM3MxsQeocEt2wDj6sjN43JyEsGptPjE5mzyYPMpRIyr9g8hGkOxBQTLLJSFEpLo21
 jNaTO7LF1n3PvAYoLHqH+xbQ0PZpwbB1g5yhMPp6/qzjxPxerSGJsWzVXWWhRmnuvX0ik3xE9N
 xNfBqj3ff8CJr19/csAAAA=
X-Change-ID: 20261209-pktopts-6-1-y-7156a2cadbda
To: stable@vger.kernel.org
Cc: Eric Dumazet <edumazet@kernel.org>, netdev@vger.kernel.org, 
 Anvik Loitongbam <permissiontogallop@gmail.com>, 
 Yingjie Wang <x-professor@outlook.com>, 
 Jiayuan Chen <jiayuan.chen@linux.dev>, Neal Cardwell <ncardwell@google.com>, 
 Kuniyuki Iwashima <kuniyu@google.com>, Paolo Abeni <pabeni@redhat.com>, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797976664; l=6449;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=A9kskPqb5LHgC2ZVBZLptWB1PYGtLUTzFwZtcZwR0sM=;
 b=lIjWC7DmJfWm9Bv+ebjI+U7mn8QInxxk8M4oRobEMR4WMpoeEj3IetfkV4pxcrIp/fVWnwIGJ
 nNkmuPvpQcvBX8lAHbqiDn8c1XTktfyN6uyC4fFExIovEXr1s0RT7xB
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Eric Dumazet <edumazet@kernel.org>

[ Upstream commit 8e069fd3fd396b89af417e50b359bc9892dd41cd ]

When IPV6_FL_F_REFLECT is set on a listener, or the
net.ipv6.flowlabel_reflect sysctl has FLOWLABEL_REFLECT_ESTABLISHED,
tcp_v6_send_synack() reflects the flowlabel of the SYN packet,
reading it from the skb stored in ireq->pktopts.

Since commit 079096f103fa ("tcp/dccp: install syn_recv requests
into ehash table"), request sockets are processed without holding
the listener lock. A cpu can then process a retransmitted SYN for a
request socket, and send a SYNACK from tcp_check_req(), while another
cpu receives the ACK completing the 3WHS. tcp_v6_syn_recv_sock()
consumes ireq->pktopts when it wins the hashdance, and the first cpu
reads a freed skb:

  BUG: KASAN: slab-use-after-free in tcp_v6_send_synack (include/linux/skbuff.h:3152 include/linux/ipv6.h:110 net/ipv6/tcp_ipv6.c:582)
  Read of size 8 at addr ffff88802b08b608 by task poc-ipv6-pktopt/5076

  Call Trace:
   <IRQ>
   tcp_v6_send_synack (include/linux/skbuff.h:3152 include/linux/ipv6.h:110 net/ipv6/tcp_ipv6.c:582)
   tcp_rtx_synack (net/ipv4/tcp_output.c:4719)
   tcp_check_req (net/ipv4/tcp_minisocks.c:762)
   tcp_v6_rcv (net/ipv6/tcp_ipv6.c:1826)
   ip6_protocol_deliver_rcu (net/ipv6/ip6_input.c:479)
   ip6_input_finish (net/ipv6/ip6_input.c:534)
   ip6_input (include/linux/netfilter.h:325 include/linux/netfilter.h:319 net/ipv6/ip6_input.c:545)
   ipv6_rcv (include/net/dst.h:481 net/ipv6/ip6_input.c:119 include/linux/netfilter.h:325 include/linux/netfilter.h:319 net/ipv6/ip6_input.c:351)

  Freed by task 5074 on cpu 0 at 15.412249s:
   kmem_cache_free (include/linux/kasan.h:235 mm/slub.c:2780 mm/slub.c:6630 mm/slub.c:6757)
   tcp_v6_syn_recv_sock (net/ipv6/tcp_ipv6.c:1528)
   tcp_check_req (net/ipv4/tcp_minisocks.c:934)
   tcp_v6_rcv (net/ipv6/tcp_ipv6.c:1826)
   ip6_protocol_deliver_rcu (net/ipv6/ip6_input.c:479)
   ip6_input_finish (net/ipv6/ip6_input.c:534)

Request socket migration has the same issue: reqsk_migrate_reset()
transfers ireq->pktopts to the clone, which can be freed while
another cpu holding a reference on the old request socket is still
sending a SYNACK.

The SYNACK timer itself is not an issue, because
inet_csk_reqsk_queue_drop() calls timer_delete_sync().

Save the flowlabel of the SYN in the request socket instead, so that
tcp_v6_send_synack() no longer needs ireq->pktopts.

As a side effect, the flowlabel is also reflected for SYN packets
reusing a TIME_WAIT socket, as ireq->pktopts is not set in this case.

[ Adapted: 6.1.y tests np->repflow rather than
  inet6_test_bit(REPFLOW, sk), and struct tcp_request_sock has no TCP-AO
  members, so syn_flowlabel follows syn_tos. ]

Fixes: e994b2f0fb92 ("tcp: do not lock listener to process SYN packets")
Fixes: 079096f103fa ("tcp/dccp: install syn_recv requests into ehash table")
Fixes: c905dee62232 ("tcp: Migrate TCP_NEW_SYN_RECV requests at retransmitting SYN+ACKs.")
Reported-by: Anvik Loitongbam <permissiontogallop@gmail.com>
Reported-by: Yingjie Wang <x-professor@outlook.com>
Closes: https://lore.kernel.org/netdev/82c31e4d5043f3dbd11b44177cfba779d335aae3.1793599929.git.x-professor@outlook.com/
Signed-off-by: Eric Dumazet <edumazet@kernel.org>
Reviewed-by: Jiayuan Chen <jiayuan.chen@linux.dev>
Reviewed-by: Neal Cardwell <ncardwell@google.com>
Reviewed-by: Kuniyuki Iwashima <kuniyu@google.com>
Link: https://patch.msgid.link/20261102075441.3771550-1-edumazet@kernel.org
Signed-off-by: Paolo Abeni <pabeni@redhat.com>
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Notes for the stable maintainers (not for the commit):
- 8e069fd3fd39 has no Cc: stable. It is in 6.12.120, 6.18.66 and 7.3.7,
  but 6.1.y still reads ireq->pktopts in tcp_v6_send_synack(), and so
  do the other older stable trees. The change is the same as upstream; the
  only differences are np->repflow and the position of syn_flowlabel, as
  noted in the changelog.
- Tested on 6.1.194 x86_64 (QEMU/KVM, KASAN) with
  net.ipv6.flowlabel_reflect=1 and a local harness that races a
  retransmitted SYN against the final ACK over tun. The unpatched kernel
  reported a KASAN use-after-free in tcp_v6_send_synack(), freed by
  tcp_v6_syn_recv_sock(), once in 200,000 attempts and the patched kernel
  none in 200,000. The same change on 6.6.164 also stays clean with a
  diagnostic-only delay that makes the unpatched kernel hit on the first
  attempt. W=1 build of tcp_ipv6.o is clean.
- Found and backported with AI assistance, per
  Documentation/process/coding-assistants.rst.
---
Changes in v2:
- Add the Signed-off-by of the submitter, which v1 was missing. No code changes.
- Link to v1: https://patch.msgid.link/20261209-pktopts-6-1-y-v1-1-cdf9b325a17c@jamessawyer.co.uk
---
 include/linux/tcp.h | 3 +++
 net/ipv6/tcp_ipv6.c | 5 +++--
 2 files changed, 6 insertions(+), 2 deletions(-)

diff --git a/include/linux/tcp.h b/include/linux/tcp.h
index 7efca409f654..e2ff015b81a5 100644
--- a/include/linux/tcp.h
+++ b/include/linux/tcp.h
@@ -165,6 +165,9 @@ struct tcp_request_sock {
 						  * after data-in-SYN.
 						  */
 	u8				syn_tos;
+#if IS_ENABLED(CONFIG_IPV6)
+	__be32				syn_flowlabel;
+#endif
 };
 
 static inline struct tcp_request_sock *tcp_rsk(const struct request_sock *req)
diff --git a/net/ipv6/tcp_ipv6.c b/net/ipv6/tcp_ipv6.c
index 479a4a74d1d1..5f34c3b45e71 100644
--- a/net/ipv6/tcp_ipv6.c
+++ b/net/ipv6/tcp_ipv6.c
@@ -545,8 +545,8 @@ static int tcp_v6_send_synack(const struct sock *sk, struct dst_entry *dst,
 				    &ireq->ir_v6_rmt_addr);
 
 		fl6->daddr = ireq->ir_v6_rmt_addr;
-		if (np->repflow && ireq->pktopts)
-			fl6->flowlabel = ip6_flowlabel(ipv6_hdr(ireq->pktopts));
+		if (np->repflow)
+			fl6->flowlabel = tcp_rsk(req)->syn_flowlabel;
 
 		tclass = READ_ONCE(sock_net(sk)->ipv4.sysctl_tcp_reflect_tos) ?
 				(tcp_rsk(req)->syn_tos & ~INET_ECN_MASK) |
@@ -785,6 +785,7 @@ static void tcp_v6_init_req(struct request_sock *req,
 
 	ireq->ir_v6_rmt_addr = ipv6_hdr(skb)->saddr;
 	ireq->ir_v6_loc_addr = ipv6_hdr(skb)->daddr;
+	tcp_rsk(req)->syn_flowlabel = ip6_flowlabel(ipv6_hdr(skb));
 
 	/* So that link locals have meaning */
 	if ((!sk_listener->sk_bound_dev_if || l3_slave) &&

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261209-pktopts-6-1-y-7156a2cadbda

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

