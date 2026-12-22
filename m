From: James Sawyer <james@jamessawyer.co.uk>
Date: Tue, 22 Dec 2026 21:57:47 +0000
Subject: [PATCH 6.6.y v2] tcp: ipv6: do not read ireq->pktopts from
 tcp_v6_send_synack()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-pktopts-6-6-y-v2-1-1624d41bcd10@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6DIBREr2L+uhDAlmhXvUfjguKnoqkYQFtiv
 HvRrptZzeTNzAoBvcUA12IFj4sN1o3ZiFMBulPjE4ltswfBhOSC1WQaoptiIDIrESXYWQtTM5Q
 GcmfyaOzn2LuDpJImaH5xmB896rhv7WBnQ3Q+Hb8LP/A/FwsnnChZVqZll6qS5a1XLwxBvRN6q
 h2dB2i2bfsCTg4R8csAAAA=
X-Change-ID: 20261209-pktopts-6-6-y-a204c2f90e6f
To: stable@vger.kernel.org
Cc: Eric Dumazet <edumazet@kernel.org>, netdev@vger.kernel.org, 
 Anvik Loitongbam <permissiontogallop@gmail.com>, 
 Yingjie Wang <x-professor@outlook.com>, 
 Jiayuan Chen <jiayuan.chen@linux.dev>, Neal Cardwell <ncardwell@google.com>, 
 Kuniyuki Iwashima <kuniyu@google.com>, Paolo Abeni <pabeni@redhat.com>, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797976672; l=6590;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=OxH2OVsVO7JZb0i3hyxZCTfERMkRu30YddYqZBWtz4U=;
 b=IfTMUXNBabmF83mZGT+1o4PHfl/AUyOTbmi/+aJS9+eg2qhMrA7b38vYZ+yVnFMn19fo57dK1
 q/k9bVGEQmHD5ATjx6Qx7dldQZsF3xB1muCxmlvmxeegu3/eNhJHuhP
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

[ Adapted: 6.6.y tests np->repflow rather than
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
  but 6.6.y still reads ireq->pktopts in tcp_v6_send_synack(), and so
  do the other older stable trees. The change is the same as upstream; the
  only differences are np->repflow and the position of syn_flowlabel, as
  noted in the changelog.
- Tested on 6.6.164 x86_64 (QEMU/KVM, KASAN) with
  net.ipv6.flowlabel_reflect=1 and a local harness that races a
  retransmitted SYN against the final ACK over tun. The unpatched kernel
  reported a KASAN slab-use-after-free in tcp_v6_send_synack() once in
  200,000 attempts and the patched kernel none in 200,000. With a
  diagnostic-only delay before the read, the unpatched kernel hits it on
  the first attempt and the patched one stays clean for 20,000 attempts.
  Without KASAN the stale read is silent by default; with init_on_free=1
  it is a NULL pointer dereference ending in "Fatal exception in
  interrupt". W=1 build of tcp_ipv6.o is clean.
- Found and backported with AI assistance, per
  Documentation/process/coding-assistants.rst.
---
Changes in v2:
- Add the Signed-off-by of the submitter, which v1 was missing. No code changes.
- Link to v1: https://patch.msgid.link/20261209-pktopts-6-6-y-v1-1-a638fd058863@jamessawyer.co.uk
---
 include/linux/tcp.h | 3 +++
 net/ipv6/tcp_ipv6.c | 5 +++--
 2 files changed, 6 insertions(+), 2 deletions(-)

diff --git a/include/linux/tcp.h b/include/linux/tcp.h
index e51ffc5c5de7..f5e40c682f32 100644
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
index 5c7a992f291c..de726ad98d1d 100644
--- a/net/ipv6/tcp_ipv6.c
+++ b/net/ipv6/tcp_ipv6.c
@@ -541,8 +541,8 @@ static int tcp_v6_send_synack(const struct sock *sk, struct dst_entry *dst,
 				    &ireq->ir_v6_rmt_addr);
 
 		fl6->daddr = ireq->ir_v6_rmt_addr;
-		if (np->repflow && ireq->pktopts)
-			fl6->flowlabel = ip6_flowlabel(ipv6_hdr(ireq->pktopts));
+		if (np->repflow)
+			fl6->flowlabel = tcp_rsk(req)->syn_flowlabel;
 
 		tclass = READ_ONCE(sock_net(sk)->ipv4.sysctl_tcp_reflect_tos) ?
 				(tcp_rsk(req)->syn_tos & ~INET_ECN_MASK) |
@@ -774,6 +774,7 @@ static void tcp_v6_init_req(struct request_sock *req,
 
 	ireq->ir_v6_rmt_addr = ipv6_hdr(skb)->saddr;
 	ireq->ir_v6_loc_addr = ipv6_hdr(skb)->daddr;
+	tcp_rsk(req)->syn_flowlabel = ip6_flowlabel(ipv6_hdr(skb));
 
 	/* So that link locals have meaning */
 	if ((!sk_listener->sk_bound_dev_if || l3_slave) &&

---
base-commit: 5988c32aec6c8c13172e7cbec889a6f68e1baf6c
change-id: 20261209-pktopts-6-6-y-a204c2f90e6f

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

