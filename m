From: Maksim Kukuruza <cyeteam@proton.me>
Date: Thu, 17 Dec 2026 10:14:12 +0400
Subject: [PATCH RFC net-next] r8169: release RX descriptors before calling
 napi_gro_receive()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-r8169-rx-batch-rearm-v1-1-c1cc687b7a1d@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBBFf6XM2oEmQn1sBT/ArXQxSaZ2BGOZx
 BIo/XdTXZ7LPWeBxCqc4NwsoDxLknesYHYN+JHig1FCZbCt7Yw1B9Sj6U6oBR1lP6Iy6QtNoNa
 5PYWBPVR1Uh6k/LJ3uF0v2xY5Y+SSof8f0sc92ectDuv6BR2Ea5OJAAAA
X-Change-ID: 20261217-r8169-rx-batch-rearm-1da0bb3adfec
To: Heiner Kallweit <hkallweit1@gmail.com>, nic_swsd@realtek.com, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Maksim Kukuruza <cyeteam@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797488051; l=4478;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=aLFnJKb3nFv6xvBRFJFLSsmYU4w4R11ogFoX/rNBN7Q=;
 b=tzz12wQqXRAg7f4SmoIBPkaPjvDY3gmDzjThJNDe+N6Ub70SgXkLRripT1qv43LorVKMHj9/P
 +9PFu7uOFmRD5S3ZAXzrboUInUynfpxGuMUm1+jU5JI5Vmt7GMv+TYc
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Under sustained full-duplex 1GbE TCP traffic (iperf3 -P 64), RTL8168H /
RTL8111H (XID 541, PCI rev 15) suffers hardware RX FIFO overruns
(ethtool -S rx_missed increments and raw IntrStatus latches RxFIFOOver
0x0040, observed even without RxOverflow 0x0010). This was reproduced
across four x86_64 platforms (Intel B660 PCH, Intel H410 PCH, AMD
Phoenix CPU-direct, AMD Zen 2 Hudson FCH) on kernels 6.12 through
untainted mainline 7.4.0-rc7, as well as with out-of-tree vendor r8168
8.057.00.

Currently rtl_rx() copies the frame, syncs DMA back to the device, reads
the VLAN tag, and calls napi_gro_receive() before rtl8169_mark_to_asic().
Synchronous GRO flushes (gro_normal_one() ->
netif_receive_skb_list_internal() -> bridge/TCP/egress) can keep rtl_rx()
inside the network stack for 115-350 us before returning descriptors and
draining remaining ready RX entries.

Collect received skbs on a local LIST_HEAD(rx_list) and rearm each
descriptor immediately via rtl8169_mark_to_asic(), then pass the drained
batch to napi_gro_receive() after the loop. This preserves FIFO RX
order, error paths, NAPI budget (64), and default PCIe MRRS and IRQ
coalescing settings.

Measurements on Intel Core i5-10500T / H410 PCH (RTL8168H XID 541,
rtl8168h-2_0.0.2, fq, bbr TX / cubic peer, 15s full-duplex -P 64,
default gro_flush_timeout=20000 / napi_defer_hard_irqs=1, ~1.34M RX
packets per 15s window):

1) Untainted Linux 7.4.0-rc7 (tainted=0, ethtool -A eth0 rx off tx off,
   peer Pause negotiated off; note: switch link partner still negotiated
   Pause on the test host under 7.4.0-rc7, while earlier 7.0.14 runs
   with switch Pause physically off showed the same overruns at higher
   counts):
   - SG/TSO ON, MRRS=4096: +19 (14.2/1M RX), +18 (13.4/1M RX) at
     934.8 / 908.4 Mbps TCP.
   - SG/TSO OFF, MRRS=4096: +51 (38.1/1M RX) at 932.8 / 912.8 Mbps TCP.
   - TBF 815M + fq (BBR/BBR3): MRRS=4096 +39 (28.7/1M RX) vs MRRS=512 +0
     at 773.8 / 914.1 vs 773.7 / 910.0 Mbps TCP.

2) 2x2 interleaved A/B/A on Linux 7.4.0-rc7 (SG/TSO ON, 20 us, two 15s
   runs per cell):
   - stock   + MRRS=4096: +13 (9.6/1M),  +88 (65.3/1M), sum 101,
     934.6-934.7 Mbps TX, IRQ +565/+682
   - batched + MRRS=4096: +29 (21.6/1M), +16 (11.9/1M), sum 45 (-55%),
     934.6-934.7 Mbps TX, IRQ +546/+621
   - stock   + MRRS=2048: +86 (64.0/1M), +29 (21.5/1M), sum 115,
     934.7 Mbps TX, IRQ +1187/+632
   - batched + MRRS=2048: +23 (17.1/1M), +6  (4.5/1M),  sum 29 (-75%),
     934.7-934.8 Mbps TX, IRQ +577/+1422

3) Earlier A/B/A with switch Pause physically disabled (7.0.14,
   MRRS=4096, 12s, ~1.26-1.29M RX packets per run):
   - TBF 815M + fq: stock +603 -> batched +273 (-55%) -> stock +545
   - SG/TSO ON:     stock +146 -> batched +73 (-50%)

Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/ethernet/realtek/r8169_main.c | 11 ++++++++---
 1 file changed, 8 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/realtek/r8169_main.c b/drivers/net/ethernet/realtek/r8169_main.c
index 0d51ac912..2e6112ff7 100644
--- a/drivers/net/ethernet/realtek/r8169_main.c
+++ b/drivers/net/ethernet/realtek/r8169_main.c
@@ -5374,12 +5374,13 @@ static int rtl_rx(struct net_device *dev, struct rtl8169_private *tp,
 		  struct napi_struct *napi)
 {
 	struct device *d = tp_to_dev(tp);
+	struct sk_buff *skb, *next;
+	LIST_HEAD(rx_list);
 	int count;
 
 	for (count = 0; count < budget; count++, ring->cur_rx++) {
 		unsigned int pkt_size, entry = ring->cur_rx % NUM_RX_DESC;
 		struct RxDesc *desc = ring->rx_desc_array + entry;
-		struct sk_buff *skb;
 		const void *rx_buf;
 		dma_addr_t addr;
 		u32 status;
@@ -5466,15 +5467,19 @@ static int rtl_rx(struct net_device *dev, struct rtl8169_private *tp,
 			u64_stats_update_end(&ring->stats.syncp);
 		}
 
-		napi_gro_receive(napi, skb);
-
 		dev_sw_netstats_rx_add(dev, pkt_size);
+		list_add_tail(&skb->list, &rx_list);
 release_descriptor:
 		if (tp->init_rx_desc_type == RX_DESC_TYPE_RSS)
 			desc->rss_addr = cpu_to_le64(ring->rx_buf_dma_addr[entry]);
 		rtl8169_mark_to_asic(tp, desc);
 	}
 
+	list_for_each_entry_safe(skb, next, &rx_list, list) {
+		skb_list_del_init(skb);
+		napi_gro_receive(napi, skb);
+	}
+
 	return count;
 }
 

---
base-commit: 21abd13cee92d1d86ae6f12867de1ecbb38f1897
change-id: 20261217-r8169-rx-batch-rearm-1da0bb3adfec

Best regards,
--  
Maksim Kukuruza <cyeteam@proton.me>

