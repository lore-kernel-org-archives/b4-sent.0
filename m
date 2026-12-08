From: Gleb Pesin <dormancygrace@gmail.com>
Date: Tue, 08 Dec 2026 23:10:56 +0000
Subject: [PATCH RFC nf] netfilter: nft_flow_offload: invalidate flows on
 MAC address change
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mt7620-nf-flowtable-mac-submit-20261209-v1-1-6cc35ef76424@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NSw6CMBCGr2Jm7UQoBNCtiQdwa1xM61RqaCFtU
 RPC3W3V5f/8FgjsDQc4bBbw/DTBjC6JcrsB1ZO7M5pb0iAK0ZSi6NDGthEFOo16GF+R5MBoSWG
 YpTUR/7091qLuKsGialqC9DZ51ub9JV3gfDpmz2m4/qK0frCKmZQDSYFRenKqz5bjqM0Q2eM8h
 eiZ7M6ScbCuHyu/IDzAAAAA
X-Change-ID: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a
To: netfilter-devel@vger.kernel.org, 
 "David S. Miller" <davem@davemloft.net>
Cc: Pablo Neira Ayuso <pablo@netfilter.org>, 
 Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 coreteam@netfilter.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796771456; l=2396;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=+VkoH5U+4+C0JRr6U7FFnCq5t7jHjfoNWqHxwddUyQo=;
 b=X8eHsSvF0I7MLoeUA4EhJU/sIkDf56fwkO3A2BCAvM7afGP3oDBSY5YSZ7oLA5DM9PEsQVMF1
 1sDSN63Y3w9BekZJDRkFZC+uQgTjT2xU74ujT/YE4kt0GvrpYrtnm5O
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Flowtable hardware rules can carry the egress source MAC in their
Ethernet rewrite actions. Direct transmit paths also store it in the
flow tuple. Changing the port address while a TCP connection is
offloaded leaves existing rules transmitting with the previous MAC.

Run the existing device flow cleanup on NETDEV_CHANGEADDR as well as
NETDEV_DOWN. Subsequent packets can set up fresh forwarding state.

During MT7620 PPE development on a WE826-T2, changing the LAN MAC
during a bidirectional IPv4 NAT TCP transfer updated the switch FDB but
the bound reply entries kept the old Ethernet source. Updating the peer
neighbour and repeating the test with flow cleanup rebuilt both reply
entries with the new MAC. The TCP connections continued. This was
tested with the MT7620 driver under development. The netfilter kernel
selftests were not run.

Fixes: eeff3000f240 ("netfilter: flowtable: add offload support for xmit path types")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
The test exercised a standalone DSA port carrying IPv4 NAT traffic. The
cleanup matches the changed device against the two ingress ifindices.
On a stacked path the device supplying the source MAC can differ from
those devices. Is that match sufficient for a first fix, or should the
flowtable retain the device that supplied the rewrite address?

OpenAI Codex (GPT-6) assisted with diagnosing the stale source MAC,
preparing the change and comparing the hardware flow entries before
and after the address change.
---
 net/netfilter/nft_flow_offload.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/net/netfilter/nft_flow_offload.c b/net/netfilter/nft_flow_offload.c
index d3c5651dd699..79299b3a5691 100644
--- a/net/netfilter/nft_flow_offload.c
+++ b/net/netfilter/nft_flow_offload.c
@@ -245,7 +245,8 @@ static int flow_offload_netdev_event(struct notifier_block *this,
 {
 	struct net_device *dev = netdev_notifier_info_to_dev(ptr);
 
-	if (event != NETDEV_DOWN)
+	/* Direct transmit and hardware rules cache the source MAC. */
+	if (event != NETDEV_DOWN && event != NETDEV_CHANGEADDR)
 		return NOTIFY_DONE;
 
 	nf_flow_table_cleanup(dev);

---
base-commit: 6902a2bb708c4075d3de6ec18ab6a5864c4c1aa2
change-id: 20261208-mt7620-nf-flowtable-mac-submit-20261209-424832e2367a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

