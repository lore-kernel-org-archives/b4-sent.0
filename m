From: Maksim Kukuruza <cyeteam@proton.me>
Date: Sat, 12 Dec 2026 00:31:31 +0400
Subject: [PATCH net 8/9] net: wwan: t7xx: Set the MAC header of RX packets
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-t7xx-fm350-s1-v1-8-733ff4626976@proton.me>
References: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
In-Reply-To: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Maksim Kukuruza <cyeteam@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021083; l=2860;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=Il42rD2xeHYGIffUV9nAiMth4HeJBtEPy79JD7I61+I=;
 b=y/gC8M9b3hon5A8dujTMQ4MG+SENq4dd1R338h8/a5MwmoimHH2G/lsIwQBw6a4YuSx4OlMnP
 90NstyJ4qEoCAGK+myBMWDemsJ4OzqWILMfhI59SZoW8TtRPAiy2ekM
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

t7xx_ccmni_recv_skb() hands the skb to napi_gro_receive() without
setting the MAC header. Before commit 1e4033b53db4 ("net:
skb_reset_mac_len() must check if mac_header was set") the receive path
then computes mac_len from the unset offset. On Debian's 6.12.118 that
came out as 129. An ingress tc mirred redirect to an ifb device, the
usual setup for CAKE ingress shaping, then pushed 129 bytes in front of
skb->data, and the kernel panicked on the first received packet:

  skbuff: skb_under_panic: text:ffffffffc25dfe3b len:213 put:129
  head:ffff8c9605023000 data:ffff8c9605022fff tail:0xd4 end:0xec0
  dev:wwan0
  kernel BUG at net/core/skbuff.c:209!
  Call Trace:
   skb_push.cold+0x10/0x10
   tcf_mirred_to_dev+0x31b/0x4e0 [act_mirred]
   tcf_mirred_act+0x139/0x5e0 [act_mirred]
   __netif_receive_skb_core.constprop.0+0x6ce/0x10a0
   __netif_receive_skb_list_core+0x142/0x2e0
   t7xx_dpmaif_napi_rx_poll+0x5d7/0x810 [mtk_t7xx]

Since that commit skb_reset_mac_len() sets mac_len to 0 instead, and
with CONFIG_DEBUG_NET it warns, as skb_mac_header() does.
__netif_receive_skb_core() resets the network header before it calls
skb_reset_mac_len(), so setting the MAC header to skb->data gives
mac_len == 0 both before and after 1e4033b53db4.

wwan0 is a raw IP device, so reset the MAC header to the start of the IP
header, as qmi_wwan does in raw IP mode.

This was observed on a machine in real use. The panic happened during
boot after I moved the machine to Debian's 6.12, and the oops was saved
in EFI variables across the reboot. I traced it to this driver with an
AI assistant, Claude.

Claude Opus 5.5, running in Claude Code, wrote this patch and this
message.

Tested on an ASUS VivoBook S14 M433IA (Ryzen 5 4500U) with a Fibocom
FM350-GL (14c3:4d75, subsystem 1cf8:3502, firmware 29.23.30) that is the
5G uplink of a home router. The same change has run there out of tree
since 2026-12-02, on 6.12.118 and 6.12.121 with the same ingress
redirect, and the panic hasn't come back. This exact patch was only
build-tested on net, and no kernel selftests cover this driver.

Fixes: 05d19bf500f8 ("net: wwan: t7xx: Add WWAN network interface")
Cc: stable@vger.kernel.org
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_netdev.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/wwan/t7xx/t7xx_netdev.c b/drivers/net/wwan/t7xx/t7xx_netdev.c
index 2dcab76a6a49..a4419752c383 100644
--- a/drivers/net/wwan/t7xx/t7xx_netdev.c
+++ b/drivers/net/wwan/t7xx/t7xx_netdev.c
@@ -460,6 +460,7 @@ static void t7xx_ccmni_recv_skb(struct t7xx_ccmni_ctrl *ccmni_ctlb, struct sk_bu
 	else
 		skb->protocol = htons(ETH_P_IP);
 
+	skb_reset_mac_header(skb);
 	skb_len = skb->len;
 	napi_gro_receive(napi, skb);
 	net_dev->stats.rx_packets++;

-- 
2.56.1

