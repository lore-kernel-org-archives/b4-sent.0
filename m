From: Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>
Date: Tue, 08 Dec 2026 01:19:08 +0800
Subject: [PATCH nf-next] netfilter: conntrack: bound ack and clamp
 td_maxwin in tcp_in_window()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-p7m1-conntrack-maxwin-v1-1-53487446f836@mail.nwpu.edu.cn>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQ6CMBBFr0Jm7SS0iUK9inFRhwFGw0Daqk0Id
 7fC3738vLdC5CAc4VqtEPgjUWYtYE4V0Oh1YJSuMNjaXoytW1yaySDNqil4euHk81cU26aMHXX
 u7KC4S+Be8t69gfaonBPcjyO+H0+m9K/Ctv0AoXTbA4IAAAA=
X-Change-ID: 20261208-p7m1-conntrack-maxwin-87777e9cd959
To: Pablo Neira Ayuso <pablo@netfilter.org>, 
 Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>
Cc: netfilter-devel@vger.kernel.org, coreteam@netfilter.org, 
 Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796663948; l=6250;
 i=dengzhouyan@mail.nwpu.edu.cn; s=20261207; h=from:subject:message-id;
 bh=iYSNeT/PQCQqzFUL4ieyVlzhxWCaUdESI7CYRRaPBxk=;
 b=v0nRvsG26nE/duI4w5HCugfQm2cv6jopIhoroMjAQJ9tQnEdgCJgJO0AsCL6wFY2elONI+pGN
 AtpCeFjghrGCaYjE2y7QYAPCKD7tgP0hyeobpkFcEteJXRyhZNbN8mu
X-Developer-Key: i=dengzhouyan@mail.nwpu.edu.cn; a=ed25519;
 pk=Jb1ZgLoYJdfbzs1XYVLCanOEmIgFZ4TemM2G+4gudyg=
X-Endpoint-Received: by B4 Relay for dengzhouyan@mail.nwpu.edu.cn/20261207 with auth_id=1780
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In net/netfilter/nf_conntrack_proto_tcp.c, tcp_in_window() updates
sender->td_maxwin from a packet's SACK option without bounding ack or
capping the resulting window size. A single ACK with a valid SACK block
and a very old ack_seq can push td_maxwin to >= 0x80000000 (2 GiB),
wrapping the signed 32-bit after() window checks. Because td_maxwin
never decreases, conntrack permanently freezes window tracking and marks
subsequent valid packets as INVALID, breaking stateful firewalling and
NAT.

Specifically, tcp_in_window() validates only the highest SACK right edge
(sack) against receiver->td_end and MAXACKWINDOW(sender), and then runs:

    swin = win + (sack - ack);
    if (sender->td_maxwin < swin)
        sender->td_maxwin = swin;

Because ack itself is not checked against the window bounds, an ACK on a
SACK-permitted flow with a valid sack (e.g., receiver->td_end), win >= 1,
and ack = sack - 0x7fffffff passes the checks and stores
swin >= 0x80000000 into sender->td_maxwin (win == 0 with
swin == 0x7fffffff also wraps the opposite direction).

Once td_maxwin >= 0x80000000, the signed 32-bit after() lower-bound
checks wrap and fail in both directions:
after(sack, receiver->td_end - MAXACKWINDOW(sender) - 1) in the same
direction, and after(end, sender->td_end - receiver->td_maxwin - 1) in
the opposite direction. Valid packets then hit NFCT_TCP_IGNORE without
advancing td_end; once new data is acknowledged, normal ACKs exceed the
frozen receiver->td_end and return NFCT_TCP_INVALID.

Either endpoint (or an on-path sender) can trigger this with one packet
that the peer drops as TCP_TOO_OLD_ACK (replying with a challenge ACK),
leaving both endpoints ESTABLISHED while conntrack is stuck. On a NAT
gateway (even with FORWARD DROP INVALID), inbound INVALID packets skip
reverse DNAT into LOCAL_IN and trigger a local RST to the server, while
unblocked outbound packets skip SNAT.

Validate ack against both receiver->td_end + 1 and
receiver->td_end - MAXACKWINDOW(sender) - 1 (in addition to sack), guard
(sack - ack) with after(sack, ack) against multi-block SACK wraparound,
and cap swin and receiver->td_maxwin below 2^30 (RFC 7323 max scaled
window, U16_MAX << TCP_MAX_WSCALE) via tcp_maxwin_add() so the signed
32-bit after() checks cannot wrap.

Verified before and after on nf-next (ip netns NAT setup and netfilter
kselftests including nf_conntrack_packetdrill.sh), in addition to the
original Linux v7.3.6 NAT gateway reproduction.

This issue was found and the fix written with AI assistance.

Link: https://lore.kernel.org/netfilter-devel/axadoZenyWc5mOvK@chamomile/
Signed-off-by: Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>
---
Notes for reviewers:
- Following up on Pablo's suggestion in the linked thread to provide a
  patch targeting nf-next for review.
- Built net/netfilter/nf_conntrack_proto_tcp.o with W=1 (0 warnings) and
  checked with checkpatch.pl --strict (0 errors, 0 warnings).
- Happy to add a packetdrill test under
  tools/testing/selftests/net/netfilter/packetdrill/ if desired.
- A minimal reproducer is available on request.
---
 net/netfilter/nf_conntrack_proto_tcp.c | 24 ++++++++++++++++++++----
 1 file changed, 20 insertions(+), 4 deletions(-)

diff --git a/net/netfilter/nf_conntrack_proto_tcp.c b/net/netfilter/nf_conntrack_proto_tcp.c
index ad6f1986d..d72937c51 100644
--- a/net/netfilter/nf_conntrack_proto_tcp.c
+++ b/net/netfilter/nf_conntrack_proto_tcp.c
@@ -15,6 +15,7 @@
 #include <linux/ipv6.h>
 #include <net/ip6_checksum.h>
 #include <linux/unaligned.h>
+#include <linux/overflow.h>
 
 #include <net/tcp.h>
 
@@ -323,10 +324,22 @@ static inline __u32 segment_seq_plus_len(__u32 seq,
 
 /* Fixme: what about big packets? */
 #define MAXACKWINCONST			66000
+#define MAX_TCP_SCALED_WINDOW		((u32)U16_MAX << TCP_MAX_WSCALE)
 #define MAXACKWINDOW(sender)						\
 	((sender)->td_maxwin > MAXACKWINCONST ? (sender)->td_maxwin	\
 					      : MAXACKWINCONST)
 
+static u32 tcp_maxwin_add(u32 base, u32 delta)
+{
+	u32 sum;
+
+	if (check_add_overflow(base, delta, &sum) ||
+	    sum > MAX_TCP_SCALED_WINDOW)
+		return MAX_TCP_SCALED_WINDOW;
+
+	return sum;
+}
+
 /*
  * Simplified tcp_parse_options routine from tcp_input.c
  */
@@ -692,7 +705,8 @@ tcp_in_window(struct nf_conn *ct, enum ip_conntrack_dir dir,
 				   NF_TCP_LOG_SEQ_OVER, sender->td_maxend + 1);
 	}
 
-	if (!before(sack, receiver->td_end + 1))
+	if (!before(sack, receiver->td_end + 1) ||
+	    !before(ack, receiver->td_end + 1))
 		return nf_tcp_store_invalid(ct, sender, log, NFCT_TCP_INVALID,
 					   NF_TCP_LOG_ACK_OVER, receiver->td_end + 1);
 
@@ -703,7 +717,8 @@ tcp_in_window(struct nf_conn *ct, enum ip_conntrack_dir dir,
 		return nf_tcp_store_invalid(ct, sender, log, NFCT_TCP_IGNORE,
 					   NF_TCP_LOG_SEQ_UNDER,
 					   sender->td_end - receiver->td_maxwin - 1);
-	if (!after(sack, receiver->td_end - MAXACKWINDOW(sender) - 1))
+	if (!after(sack, receiver->td_end - MAXACKWINDOW(sender) - 1) ||
+	    !after(ack, receiver->td_end - MAXACKWINDOW(sender) - 1))
 		return nf_tcp_store_invalid(ct, sender, log, NFCT_TCP_IGNORE,
 					   NF_TCP_LOG_ACK_UNDER,
 					   receiver->td_end - MAXACKWINDOW(sender) - 1);
@@ -713,7 +728,7 @@ tcp_in_window(struct nf_conn *ct, enum ip_conntrack_dir dir,
 		win <<= sender->td_scale;
 
 	/* Update sender data. */
-	swin = win + (sack - ack);
+	swin = after(sack, ack) ? tcp_maxwin_add(win, sack - ack) : win;
 	if (sender->td_maxwin < swin)
 		sender->td_maxwin = swin;
 	if (after(end, sender->td_end)) {
@@ -731,7 +746,8 @@ tcp_in_window(struct nf_conn *ct, enum ip_conntrack_dir dir,
 
 	/* Update receiver data. */
 	if (receiver->td_maxwin != 0 && after(end, sender->td_maxend))
-		receiver->td_maxwin += end - sender->td_maxend;
+		receiver->td_maxwin = tcp_maxwin_add(receiver->td_maxwin,
+						     end - sender->td_maxend);
 	if (after(sack + win, receiver->td_maxend - 1)) {
 		receiver->td_maxend = sack + win;
 		if (win == 0)

---
base-commit: 994089a3fa3882f27f4bed9fc5815ee7df502e88
change-id: 20261208-p7m1-conntrack-maxwin-87777e9cd959

Best regards,
--  
Zhouyan Deng <dengzhouyan@mail.nwpu.edu.cn>

