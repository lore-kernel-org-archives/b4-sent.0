From: Maksim Kukuruza <cyeteam@proton.me>
Date: Tue, 29 Dec 2026 12:54:15 +0400
Subject: [PATCH net v2 2/2] net: wwan: t7xx: Set the MAC header of RX
 packets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-t7xx-fm350-s1-v2-2-ec45ade0692a@proton.me>
References: <20261229-b4-t7xx-fm350-s1-v2-0-ec45ade0692a@proton.me>
In-Reply-To: <20261229-b4-t7xx-fm350-s1-v2-0-ec45ade0692a@proton.me>
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Willem de Bruijn <willemb@google.com>, 
 Ilpo Jarvinen <ilpo.jarvinen@linux.intel.com>, 
 Maksim Kukuruza <cyeteam@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798534453; l=1994;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=HWosOQu0WQVFohIM3/13Z0dcn702wQYybQdvNYu3xLM=;
 b=W3O2/aAjqHiPOaiyCDsO9gxFWMYxk15y9CA3MkBCYyGnt9GvlLSNdf3tgPr4pSKdetE0yu7vl
 bsz6sT9jxfvB4CAMMQCMscXgORJiY2TKqpm2zXwAB7cBGIbLZ76aac1
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

t7xx_ccmni_recv_skb() hands raw IP packets to napi_gro_receive() with the
MAC header unset. On Debian 6.12.118, redirecting ingress traffic from
wwan0 to an IFB produced a bogus MAC length of 129 and panicked on the
first packet:

  skbuff: skb_under_panic: ... len:213 put:129 ... dev:wwan0
  skb_push.cold
  tcf_mirred_to_dev
  tcf_mirred_act
  __netif_receive_skb_core
  t7xx_dpmaif_napi_rx_poll

Since commit 1e4033b53db4 ("net: skb_reset_mac_len() must check if
mac_header was set"), the core sets mac_len to zero here and warns when
CONFIG_DEBUG_NET is on. Reset the MAC header to the start of the IP packet
so it lines up with the network header.

I hit this crash on an ASUS VivoBook S14 M433IA with a Fibocom FM350-GL.
Claude traced it from the saved crash log and wrote the fix, and the same
change then ran with ingress redirection inside a larger out-of-tree driver
on Debian 6.12.118 and 6.12.121 without panicking again.

Codex revised this message and tested the receive callback in QEMU with a
local KUnit hook at the GRO call (on 38541e187605). The MAC offset was
unset before the fix and matched the start of data afterward for both IPv4
and IPv6, and the net_core KUnit tests passed. I also build-tested this
rebased patch with GCC and Clang at W=1.

Fixes: 05d19bf500f8 ("net: wwan: t7xx: Add WWAN network interface")
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_netdev.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/wwan/t7xx/t7xx_netdev.c b/drivers/net/wwan/t7xx/t7xx_netdev.c
index ddafc1111..37504c71c 100644
--- a/drivers/net/wwan/t7xx/t7xx_netdev.c
+++ b/drivers/net/wwan/t7xx/t7xx_netdev.c
@@ -438,6 +438,7 @@ static void t7xx_ccmni_recv_skb(struct t7xx_ccmni_ctrl *ccmni_ctlb, struct sk_bu
 	else
 		skb->protocol = htons(ETH_P_IP);
 
+	skb_reset_mac_header(skb);
 	skb_len = skb->len;
 	napi_gro_receive(napi, skb);
 	net_dev->stats.rx_packets++;

-- 
2.98.0

