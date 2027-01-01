From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 01:04:21 +0000
Subject: [PATCH net v2 1/2] net/sched: em_meta: do not read the VLAN tag
 from the network header
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-tc-vlan-ingress-v2-1-5f32b2606252@jamessawyer.co.uk>
References: <20270101-tc-vlan-ingress-v2-0-5f32b2606252@jamessawyer.co.uk>
In-Reply-To: <20270101-tc-vlan-ingress-v2-0-5f32b2606252@jamessawyer.co.uk>
To: Jamal Hadi Salim <jhs@mojatatu.com>, Jiri Pirko <jiri@resnulli.us>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>
Cc: Simon Horman <horms@kernel.org>, 
 Vineet Thakran <vineet789thakran@gmail.com>, 
 Stephen Hemminger <stephen@networkplumber.org>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798765464; l=3783;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=q1o67T77nQBGrT8T1MGwEvmq7a3wG+D7COugPRc2Djk=;
 b=L7xSvWIMBfUltINxOhdVVv9lmgeIBnt2JMTW4Zb5AKGw6/ZdCsLs1eUjgG9i8ptAnm9KY1pDu
 T7c5N7aoBAUD6ay+D1JChdECIpNaRAF77TyttTGsXKnW5EeJnQ9WfCa
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If a packet has no hardware accelerated VLAN tag, meta(vlan) calls
__vlan_get_tag(). That helper is for the transmit path: it reads
skb->data as a VLAN Ethernet header. On ingress, and on egress of a
device without an Ethernet header, skb->data is the network header.
Address bytes of an untagged packet can then be used as the VLAN tag, and
the packet matches a filter for a VLAN that it does not belong to.
Filters with 'protocol 802.1Q' are not affected, because they do not see
untagged packets.

The helper also does not check the length, so it can read past the end of
a short frame.

Add tcf_vlan_get_tag(). It uses the accelerated tag if there is one.
Otherwise, on a device with an Ethernet header, it reads the tag at the
MAC header with a length check. On other devices there is no tag to read.

The helper does not look at skb->protocol. On egress a frame can have a
tag in the payload and the protocol of the inner packet, for example from
the DSA tag_8021q taggers or from a packet socket.

Tested in a VM on net/main of 30 December, with TX VLAN offload on and
off. Frames with VLAN ID 100 from a packet socket, on loopback, from a
VLAN device with reorder_hdr off, and with a QinQ inner tag match before
and after this patch. Untagged packets from 129.0.0.100, on ingress and
on a tun device, match VLAN 100 before this patch and do not match after
it. Frames of 14 to 17 bytes with a truncated tag also stop matching. The
DSA case was not tested.

The bug was found, and the fix and this text were written, with AI
assistance (Claude).

Fixes: 3113e88c3cb3 ("[PKT_SCHED]: vlan tag match")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 include/net/pkt_cls.h | 31 +++++++++++++++++++++++++++++++
 net/sched/em_meta.c   |  6 ++----
 2 files changed, 33 insertions(+), 4 deletions(-)

diff --git a/include/net/pkt_cls.h b/include/net/pkt_cls.h
index 68ea87271c4c..79917ee560d5 100644
--- a/include/net/pkt_cls.h
+++ b/include/net/pkt_cls.h
@@ -2,6 +2,8 @@
 #ifndef __NET_PKT_CLS_H
 #define __NET_PKT_CLS_H
 
+#include <linux/if_arp.h>
+#include <linux/if_vlan.h>
 #include <linux/pkt_cls.h>
 #include <linux/workqueue.h>
 #include <net/sch_generic.h>
@@ -13,6 +15,35 @@
 
 /* Basic packet classifier frontend definitions. */
 
+/* Get the VLAN tag of a packet on ingress or egress. __vlan_get_tag() reads
+ * skb->data, which is the network header on ingress and on devices without an
+ * Ethernet header. Do not check skb->protocol: DSA taggers and packet sockets
+ * can send a tagged frame with the protocol of its payload.
+ */
+static inline int tcf_vlan_get_tag(const struct sk_buff *skb, u16 *vlan_tci)
+{
+	const struct vlan_ethhdr *veth;
+	struct vlan_ethhdr _veth;
+
+	if (!__vlan_hwaccel_get_tag(skb, vlan_tci))
+		return 0;
+
+	if (skb->dev->type != ARPHRD_ETHER &&
+	    skb->dev->type != ARPHRD_LOOPBACK)
+		return -ENODATA;
+
+	if (!skb_mac_header_was_set(skb))
+		return -ENODATA;
+
+	veth = skb_header_pointer(skb, skb_mac_offset(skb), sizeof(_veth),
+				  &_veth);
+	if (!veth || !eth_type_vlan(veth->h_vlan_proto))
+		return -ENODATA;
+
+	*vlan_tci = ntohs(veth->h_vlan_TCI);
+	return 0;
+}
+
 struct tcf_walker {
 	int	stop;
 	int	skip;
diff --git a/net/sched/em_meta.c b/net/sched/em_meta.c
index 48bdd77df0a3..89236c56567f 100644
--- a/net/sched/em_meta.c
+++ b/net/sched/em_meta.c
@@ -171,11 +171,9 @@ META_COLLECTOR(var_dev)
 
 META_COLLECTOR(int_vlan_tag)
 {
-	unsigned short tag;
+	u16 tag;
 
-	if (skb_vlan_tag_present(skb))
-		dst->value = skb_vlan_tag_get(skb);
-	else if (!__vlan_get_tag(skb, &tag))
+	if (!tcf_vlan_get_tag(skb, &tag))
 		dst->value = tag;
 	else
 		*err = -1;

-- 
2.98.0

