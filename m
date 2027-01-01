From: James Sawyer <james@jamessawyer.co.uk>
Date: Fri, 01 Jan 2027 01:04:22 +0000
Subject: [PATCH net v2 2/2] net/sched: cls_flow: fix reading of the VLAN
 tag
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-tc-vlan-ingress-v2-2-5f32b2606252@jamessawyer.co.uk>
References: <20270101-tc-vlan-ingress-v2-0-5f32b2606252@jamessawyer.co.uk>
In-Reply-To: <20270101-tc-vlan-ingress-v2-0-5f32b2606252@jamessawyer.co.uk>
To: Jamal Hadi Salim <jhs@mojatatu.com>, Jiri Pirko <jiri@resnulli.us>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>
Cc: Simon Horman <horms@kernel.org>, 
 Vineet Thakran <vineet789thakran@gmail.com>, 
 Stephen Hemminger <stephen@networkplumber.org>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, 
 syzbot+433fcdf30a7bbd08fe2f@syzkaller.appspotmail.com, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798765464; l=1997;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=7MCpxLvS7foQtsLJeK1Fd3NH+3G6WVF1aO1A8f7AGHs=;
 b=czo2srih6VImXIwLVi3T22CcirXsNfB50Ga2vtMqN327/m13I2+TVjFV22qziz1rlYWyD+Icq
 g+l1jlwfwJ3BAvRHmml3sadfGYoGYd6XGJHSEYPozbi4c6TBtrlQ9XL
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

flow_get_vlan_tag() uses vlan_get_tag(), which is wrong for a classifier
in two ways.

If the device has NETIF_F_HW_VLAN_CTAG_TX, a tag in the payload is
ignored. On a veth device with default features, a frame that a packet
socket sends with VLAN ID 100 is classified as VLAN 0.

If the device does not have that feature, an accelerated tag is ignored
and skb->data is read as a VLAN Ethernet header without a length check.
On ingress skb->data is the network header. syzbot reported the missing
length check:

  BUG: KMSAN: uninit-value in __vlan_get_tag include/linux/if_vlan.h:567
   flow_get_vlan_tag net/sched/cls_flow.c:236 [inline]
   flow_classify+0x1b5c/0x2ed0 net/sched/cls_flow.c:326

Use tcf_vlan_get_tag(), which handles all of these.

Tested in a VM on net/main of 30 December. With TX VLAN offload on,
10 of 10 frames with VLAN ID 100 from a packet socket are classified as
VLAN 0 before this patch and as VLAN 100 after it. With the offload off,
the class is correct before and after. The syzbot reproducer was not run.

The bug was found, and the fix and this text were written, with AI
assistance (Claude).

Fixes: 9ec138101f8a ("[NET_SCHED]: cls_flow: support classification based on VLAN tag")
Cc: stable@vger.kernel.org # needs the previous patch for tcf_vlan_get_tag()
Reported-by: syzbot+433fcdf30a7bbd08fe2f@syzkaller.appspotmail.com
Closes: https://lore.kernel.org/all/6b2fbdf1.61d2ff64.2be1a.0016.GAE@google.com/
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
 net/sched/cls_flow.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/sched/cls_flow.c b/net/sched/cls_flow.c
index 2e1825f09ea1..e3661fa72fca 100644
--- a/net/sched/cls_flow.c
+++ b/net/sched/cls_flow.c
@@ -233,7 +233,7 @@ static u32 flow_get_vlan_tag(const struct sk_buff *skb)
 {
 	u16 tag;
 
-	if (vlan_get_tag(skb, &tag) < 0)
+	if (tcf_vlan_get_tag(skb, &tag))
 		return 0;
 	return tag & VLAN_VID_MASK;
 }

-- 
2.98.0

