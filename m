From: Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>
Date: Sun, 13 Dec 2026 13:50:33 +0800
Subject: [PATCH nf-next] netfilter: conntrack: ignore ack_seq on RST in
 ESTABLISHED state
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-p4am1-conntrack-rst-ack-v1-1-e64008cd7af3@mail.nwpu.edu.cn>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWM0Q6CMAxFf4X02SZ0IgZ/xfAwS6fVWMg2DQnh3
 x34dHNyc84CSaJKgku1QJSvJh2tAB0q4Ie3u6AOhcHVriVHR5wa/ybk0SxHzy+MKeO2oTt1Z2o
 91dxAsacoQee9fAULaDJn6P9H+tyewnnrwrr+AAubWBqEAAAA
X-Change-ID: 20261213-p4am1-conntrack-rst-ack-f959716a10c4
To: Pablo Neira Ayuso <pablo@netfilter.org>, 
 Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>
Cc: netfilter-devel@vger.kernel.org, coreteam@netfilter.org, 
 Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797141033; l=4249;
 i=dengzhouyan@mail.nwpu.edu.cn; s=20261207; h=from:subject:message-id;
 bh=exhOy4gC36pkQdKNWDNK4rw9/tAgBFsLgnXT0XNKL+g=;
 b=VaznDR3zU4NEkSilUnoKs8KveQuwm2fLOqEd6nTNxM+27qwvbFmOYtAPflvy6qxXWCPoZHfCB
 ncD6tU+EBWpAQDMkxvvkUSXcqQmhTgjjPZZG5JFDr5VhdacPth1xyQ5
X-Developer-Key: i=dengzhouyan@mail.nwpu.edu.cn; a=ed25519;
 pk=Jb1ZgLoYJdfbzs1XYVLCanOEmIgFZ4TemM2G+4gudyg=
X-Endpoint-Received: by B4 Relay for dengzhouyan@mail.nwpu.edu.cn/20261207 with auth_id=1780
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In net/netfilter/nf_conntrack_proto_tcp.c, conntrack ignores ack_seq
only for bare RST and RST|ACK with ack_seq == 0, so a RST|ACK carrying
an out-of-window non-zero ack_seq fails to move an ESTABLISHED flow to
CLOSE (10s). However, Linux TCP endpoints accept an in-sequence reset in
ESTABLISHED without checking ack_seq. Such a RST|ACK can therefore close
the peer while leaving the 5-day ASSURED entry pinned in conntrack,
allowing repeated resets to exhaust SNAT ports to a destination or
nf_conntrack_max.

Specifically, when a non-zero ack_seq falls under the lower bound,
tcp_in_window() returns NFCT_TCP_IGNORE, so conntrack accepts the packet
(NF_ACCEPT) and keeps it classified as ESTABLISHED instead of moving the
entry to CLOSE. The RST|ACK is therefore translated and forwarded as
normal traffic while the ASSURED entry remains ineligible for early
eviction or NAT port reuse.

Reproduced on an unmodified Linux v7.3.6 NAT gateway with default
conntrack settings: a host behind NAT opened TCP connections to a remote
server and closed them with exact-sequence RST|ACK segments carrying a
stale non-zero ack_seq. The server closed each connection immediately,
while conntrack kept 65,520 ESTABLISHED [ASSURED] entries, exhausting
SNAT source ports to that server so new TCP connections from another
host behind NAT to the same server failed (0/40; SYNs dropped at NAT)
while connections to other destinations succeeded.

To fix this, in tcp_in_window() ignore ack_seq for RST segments in
ESTABLISHED state, skip the window-overshot workaround for RST, and
return early after sequence validation so reset packets do not update
tracked window or ACK state. Verified on nf-next (v7.4-rc2): with this
fix, such RST|ACK entries move to CLOSE (10s), new connections succeed,
and netfilter kselftests (including nf_conntrack_packetdrill.sh) pass. A
minimal reproducer is available privately on request.

This issue was found and the fix written with AI assistance.

Fixes: 9fb9cbb1082d ("[NETFILTER]: Add nf_conntrack subsystem.")
Signed-off-by: Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>
---
Feedback on whether handling this in tcp_in_window() is the preferred
approach is welcome.
---
 net/netfilter/nf_conntrack_proto_tcp.c | 17 +++++++++++------
 1 file changed, 11 insertions(+), 6 deletions(-)

diff --git a/net/netfilter/nf_conntrack_proto_tcp.c b/net/netfilter/nf_conntrack_proto_tcp.c
index ad6f1986d..e0cba54c5 100644
--- a/net/netfilter/nf_conntrack_proto_tcp.c
+++ b/net/netfilter/nf_conntrack_proto_tcp.c
@@ -642,12 +642,13 @@ tcp_in_window(struct nf_conn *ct, enum ip_conntrack_dir dir,
 		 * If there is no ACK, just pretend it was set and OK.
 		 */
 		ack = sack = receiver->td_end;
-	} else if (((tcp_flag_word(tcph) & (TCP_FLAG_ACK|TCP_FLAG_RST)) ==
-		    (TCP_FLAG_ACK|TCP_FLAG_RST))
-		   && (ack == 0)) {
+	} else if (tcph->rst &&
+		   (ack == 0 || state->state == TCP_CONNTRACK_ESTABLISHED)) {
 		/*
-		 * Broken TCP stacks, that set ACK in RST packets as well
-		 * with zero ack value.
+		 * RFC 9293 Section 3.5.2: in synchronized states, RST segments
+		 * are validated by their sequence number regardless of ACK.
+		 * Also handle broken TCP stacks that set ACK in RST packets
+		 * with zero ack value during handshake.
 		 */
 		ack = sack = receiver->td_end;
 	}
@@ -667,7 +668,8 @@ tcp_in_window(struct nf_conn *ct, enum ip_conntrack_dir dir,
 		in_recv_win = receiver->td_maxwin &&
 			      after(end, sender->td_end - receiver->td_maxwin - 1);
 
-		if (in_recv_win &&
+		if (!tcph->rst &&
+		    in_recv_win &&
 		    ack_ok &&
 		    overshot <= receiver->td_maxwin &&
 		    before(sack, receiver->td_end + 1)) {
@@ -708,6 +710,9 @@ tcp_in_window(struct nf_conn *ct, enum ip_conntrack_dir dir,
 					   NF_TCP_LOG_ACK_UNDER,
 					   receiver->td_end - MAXACKWINDOW(sender) - 1);
 
+	if (tcph->rst)
+		return NFCT_TCP_ACCEPT;
+
 	/* Take into account window scaling (RFC 1323). */
 	if (!tcph->syn)
 		win <<= sender->td_scale;

---
base-commit: 994089a3fa3882f27f4bed9fc5815ee7df502e88
change-id: 20261213-p4am1-conntrack-rst-ack-f959716a10c4

Best regards,
--  
Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>

