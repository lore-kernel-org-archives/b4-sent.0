From: Miguel Angel Nubla <miguelangel.nubla@gmail.com>
Date: Fri, 11 Dec 2026 14:11:53 +0100
Subject: [PATCH nf] netfilter: flowtable: do not transmit to an unresolved
 neighbour
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-flowtable-neigh-zero-mac-v1-1-46bf5738021e@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJj2G2sC/yWM2wrCMBAFf6WcZxdMKiL+iviQy267UhNJ6gVL/
 92ojzMws6ByUa44dgsKP7RqTg3MpkMYXRqYNDaG3dq9scaQTPk5Oz8xJdZhpDeXTFcXyEp0h34
 nvo8RLb8VFn391ickwfnv6t1fOMzfJ9b1A2V8E5mAAAAA
X-Change-ID: 20261211-flowtable-neigh-zero-mac-2fda834fb3dd
To: netfilter-devel@vger.kernel.org
Cc: pablo@netfilter.org, fw@strlen.de, phil@nwl.cc, 
 Miguel Angel Nubla <miguelangel.nubla@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796994728; l=4980;
 i=miguelangel.nubla@gmail.com; s=20261211; h=from:subject:message-id;
 bh=DSzxckDM6J4fsdrv7K3JXsnvrSdPMZk9dD9yyJLIL84=;
 b=6EZ3n9MFJEX8SC4C10ZJh58ex6GCx6UMBTax3a2nD2p4bb14h1/NwuG4ZXAJF3CAeOZFji2fK
 wQTXWpSsQOcBHwvhzCWTtqoTbdp4u+dGPsVMmNIp6XwAfZWKX+d0fpK
X-Developer-Key: i=miguelangel.nubla@gmail.com; a=ed25519;
 pk=jtRWwBGMuampfDZzeEAURpbT5CC+9FAdBC3orZ/C8YA=
X-Endpoint-Received: by B4 Relay for miguelangel.nubla@gmail.com/20261211 with auth_id=1839
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit b5964aac51e0 ("netfilter: flowtable: consolidate xmit
path"), FLOW_OFFLOAD_XMIT_NEIGH no longer goes through neigh_xmit().
nf_flow_queue_xmit4() and nf_flow_queue_xmit6() look the next hop up
with ip_neigh_gw4() / ip_neigh_gw6(), which create a new entry when
there is none, and build the link-layer header from neigh->ha without
looking at the state of the entry. This has two effects:

 - If the next hop's entry is gone (removed by the periodic GC, or by
   "ip neigh del" or "ip neigh flush"), the lookup creates a NUD_NONE
   entry whose address is all zeroes. Every packet of the flow is then
   sent to 00:00:00:00:00:00. Nothing starts resolution, so this lasts
   until traffic on the classic path resolves the address, or until the
   flow ends.

 - The fast path never calls neigh_event_send(). neigh->used is not
   updated and STALE entries are never probed again, so an entry used
   only by offloaded flows looks idle to the periodic GC. Once the table
   holds gc_thresh1 entries (128 by default), the GC removes it, and the
   first effect follows while the flow is busy.

Seen on a router with a software flowtable on 7.3.7. Its LAN hosts
reach it through a VRRP macvlan, so their ARP requests refresh the
entries on the macvlan, while the route back to them uses the entries of
the lower device. Once the ARP table went over 128 entries, the GC
removed 35 of the ~40 entries on the lower device in one pass, and the
router then sent 282 frames to the all-zeroes address, for ~40 hosts,
within 35 seconds. A WireGuard peer behind it lost every handshake
response for minutes at a time, as its own sniffer showed them arrive
for the all-zeroes address.

Call neigh_event_send() before using the address, as
neigh_resolve_output() does on the classic path. It marks the entry
used, starts resolution or probing, and returns non-zero while the
address is not valid, in which case the packet is dropped.

Reproducer (veth namespaces cl - rt - sv, a UDP flow in both directions
at 10 packets/s offloaded to a software flowtable on rt, then
"ip -n rt neigh del" of cl's address, cl's veth captured for 5 s):

  7.3.7:              48 frames to 00:00:00:00:00:00, entry never resolved
  7.3.7 + this patch: 47 frames to cl's address, entry REACHABLE again
  7.3.7, no flowtable: 57 frames to cl's address

The bug was found, and this patch and its changelog were written, with
the help of an AI coding assistant (Claude, Anthropic), working from
packet captures and neighbour-table logs taken on the router, and from
the kernel sources. The fix was tested as described above, in an
emulated arm64 VM, with nf_flow_table rebuilt out of tree for 7.3.7.

Fixes: b5964aac51e0 ("netfilter: flowtable: consolidate xmit path")
Signed-off-by: Miguel Angel Nubla <miguelangel.nubla@gmail.com>
---
Not done: the IPv6 path has the same change but was not exercised by the
reproducer; no hardware offload setup was tested; the GC trigger was
seen on the router but not reproduced in the VM (deleting the entry by
hand stands in for it); no selftest is added (nft_flowtable.sh could
grow one along the lines of the reproducer).

Built against nf (6902a2bb70) with W=1: no warnings. checkpatch
--strict is clean.

Packets are dropped while an address is being resolved. Queuing them
with neigh_event_send(neigh, skb), as the classic path does, did not
look safe here: by this point the packet has been NATed, and the device
it would be queued for is rt->dst.dev, not the real device in
xmit.outdev that the inline vlan/pppoe encapsulation expects.
---
 net/netfilter/nf_flow_table_ip.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/net/netfilter/nf_flow_table_ip.c b/net/netfilter/nf_flow_table_ip.c
index 19cafae748..c69feaf155 100644
--- a/net/netfilter/nf_flow_table_ip.c
+++ b/net/netfilter/nf_flow_table_ip.c
@@ -877,6 +877,11 @@ static int nf_flow_queue_xmit4(struct sk_buff *skb,
 			flow_offload_teardown(flow);
 			return NF_DROP;
 		}
+		/* Refresh the entry and resolve it, as neigh_resolve_output()
+		 * does: an entry the lookup has just created has no address.
+		 */
+		if (unlikely(neigh_event_send(neigh, NULL)))
+			return NF_DROP;
 		xmit.dest = neigh->ha;
 		skb_dst_drop(skb);
 		skb_dst_set_noref(skb, &rt->dst);
@@ -1206,6 +1211,11 @@ static int nf_flow_queue_xmit6(struct sk_buff *skb,
 			flow_offload_teardown(flow);
 			return NF_DROP;
 		}
+		/* Refresh the entry and resolve it, as neigh_resolve_output()
+		 * does: an entry the lookup has just created has no address.
+		 */
+		if (unlikely(neigh_event_send(neigh, NULL)))
+			return NF_DROP;
 		xmit.dest = neigh->ha;
 		skb_dst_drop(skb);
 		skb_dst_set_noref(skb, &rt->dst);

---
base-commit: 6902a2bb708c4075d3de6ec18ab6a5864c4c1aa2
change-id: 20261211-flowtable-neigh-zero-mac-2fda834fb3dd

Best regards,
--  
Miguel Angel Nubla <miguelangel.nubla@gmail.com>

