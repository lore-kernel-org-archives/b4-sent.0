From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 30 Dec 2026 15:01:38 +0000
Subject: [PATCH net 1/2] net/sched: em_meta: do not read the VLAN tag from
 the network header
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-tc-vlan-ingress-v1-1-80bb9c34e2b4@jamessawyer.co.uk>
References: <20261230-tc-vlan-ingress-v1-0-80bb9c34e2b4@jamessawyer.co.uk>
In-Reply-To: <20261230-tc-vlan-ingress-v1-0-80bb9c34e2b4@jamessawyer.co.uk>
To: Jamal Hadi Salim <jhs@mojatatu.com>, Jiri Pirko <jiri@resnulli.us>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>
Cc: Simon Horman <horms@kernel.org>, 
 Stephen Hemminger <stephen@networkplumber.org>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642901; l=3209;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=2LAkk+XVUhTV4oXYefU67DCSL8CTFOwYnkH9LSDWbxs=;
 b=I7IGBVjG/TumDUhwdRTb5CQeZLAL9jWd6pF/gTqTMa+TNkzCWlUM9pWMdaLccBNAtSdAl8bth
 6aqW1bBue7DCScnI0kNFAfwuUHDv9H0bfG5b80AtYXwK5HNYFmBAtUI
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
Otherwise it requires a VLAN skb->protocol, as the flow dissector does,
and reads the tag at the MAC header with a length check.

A frame with a VLAN header in the payload but another skb->protocol no
longer matches. Only a packet socket that sets the wrong protocol should
produce that.

Tested on net/main with veth, tun and a routed sender.
Untagged packets and frames shorter than 18 bytes no longer match, and
frames with a real tag still match, on ingress and egress.
A reproducer is available to maintainers on request.

The bug was found, and the fix and this text were written, with AI
assistance (Claude).

Fixes: 3113e88c3cb3 ("[PKT_SCHED]: vlan tag match")
Cc: stable@vger.kernel.org

Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 include/net/pkt_cls.h | 24 ++++++++++++++++++++++++
 net/sched/em_meta.c   |  6 ++----
 2 files changed, 26 insertions(+), 4 deletions(-)

diff --git a/include/net/pkt_cls.h b/include/net/pkt_cls.h
index 68ea87271c4c..a4abdd115c9d 100644
--- a/include/net/pkt_cls.h
+++ b/include/net/pkt_cls.h
@@ -2,6 +2,7 @@
 #ifndef __NET_PKT_CLS_H
 #define __NET_PKT_CLS_H
 
+#include <linux/if_vlan.h>
 #include <linux/pkt_cls.h>
 #include <linux/workqueue.h>
 #include <net/sch_generic.h>
@@ -13,6 +14,29 @@
 
 /* Basic packet classifier frontend definitions. */
 
+/* skb->data is the network header on ingress and on devices without an
+ * Ethernet header, so __vlan_get_tag() must not be used by classifiers.
+ */
+static inline int tcf_vlan_get_tag(const struct sk_buff *skb, u16 *vlan_tci)
+{
+	const struct vlan_ethhdr *veth;
+	struct vlan_ethhdr _veth;
+
+	if (!__vlan_hwaccel_get_tag(skb, vlan_tci))
+		return 0;
+
+	if (!eth_type_vlan(skb->protocol))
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

