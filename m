From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sun, 13 Dec 2026 00:17:57 +0000
Subject: [PATCH RFC net-next v5 1/6] net: ethernet: mtk_eth_soc: honour the
 RX checksum feature flag
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt7620-ethernet-rfc-20261208-v5-1-a301d5ab45d2@gmail.com>
References: <20261213-mt7620-ethernet-rfc-20261208-v5-0-a301d5ab45d2@gmail.com>
In-Reply-To: <20261213-mt7620-ethernet-rfc-20261208-v5-0-a301d5ab45d2@gmail.com>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Russell King <linux@armlinux.org.uk>, Sean Wang <sean.wang@mediatek.com>
Cc: netdev@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, 
 Nelson Chang <nelson.chang@mediatek.com>, Ho Jie Feng <hjf3108@gmail.com>, 
 Alex Guo <alexguo1023@gmail.com>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797121085; l=3284;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=Cyv5cxsP3V0tSs9JrMh4voXtbcH+IUIvYPjPgmxaxFw=;
 b=isXX7Mk53aGp4zUEcrCAZh8cYBJiGOomMKywgh7DFehxWDlVP+tTHeXB4sHpBjvQtMgr+q2S9
 nEbgsrlmhzrApO81gePJiaJZwM1AYoqmsDT/jRrNbMjDaoxotgl0CZ3
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_poll_rx() marks a frame CHECKSUM_UNNECESSARY whenever the receive
descriptor reports a valid L4 checksum, including after the user has
cleared NETIF_F_RXCSUM. NETIF_F_RXCSUM is part of hw_features on every
supported SoC, so it can be toggled, but turning it off has no effect.

Only trust the descriptor bit while the feature is enabled. HW LRO
relies on the transport checksum result for aggregated frames. Keep
both features enabled while a flow is programmed. Otherwise clear LRO
when RX checksumming is disabled and only accept new rules when LRO
is active. Deleting a rule remains possible.

The checksum issue was found by code inspection with OpenAI Codex.
Sashiko pointed out the LRO dependency. A host test exercised the
extracted feature and rule callbacks with and without active rules.
On a ZBT WE826-T2 (MT7620A) with the rest of the series and DSA, I
toggled RX checksumming with ethtool. In each mode a UDP socket
received three valid IPv4 datagrams and none of three with a bad
checksum.

In a separate instrumented build on the same board I sampled eight
descriptors with the L4-valid bit set per mode before GRO. All eight
frames had CHECKSUM_UNNECESSARY with RX checksumming on and none
had it with RX checksumming off. No pre-fix packet loss was
reproduced. No HW LRO or kernel selftest was run.

Fixes: ee40681037c0 ("net: ethernet: mediatek: add HW LRO functions of PDMA RX rings")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 19 +++++++++----------
 1 file changed, 9 insertions(+), 10 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index ba0ba0e89309..37c68311a7f4 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -2387,7 +2387,8 @@ static int mtk_poll_rx(struct napi_struct *napi, int budget,
 			rxdcsum = &trxd.rxd4;
 		}
 
-		if (*rxdcsum & eth->soc->rx.dma_l4_valid)
+		if ((READ_ONCE(netdev->features) & NETIF_F_RXCSUM) &&
+		    (*rxdcsum & eth->soc->rx.dma_l4_valid))
 			skb->ip_summed = CHECKSUM_UNNECESSARY;
 		else
 			skb_checksum_none_assert(skb);
@@ -3227,16 +3228,14 @@ static int mtk_hwlro_get_fdir_all(struct net_device *dev,
 static netdev_features_t mtk_fix_features(struct net_device *dev,
 					  netdev_features_t features)
 {
-	if (!(features & NETIF_F_LRO)) {
-		struct mtk_mac *mac = netdev_priv(dev);
-		int ip_cnt = mtk_hwlro_get_ip_cnt(mac);
+	struct mtk_mac *mac = netdev_priv(dev);
 
-		if (ip_cnt) {
-			netdev_info(dev, "RX flow is programmed, LRO should keep on\n");
+	/* Aggregated frames rely on the hardware checksum result. */
+	if (mac->hwlro_ip_cnt)
+		return features | NETIF_F_LRO | NETIF_F_RXCSUM;
 
-			features |= NETIF_F_LRO;
-		}
-	}
+	if (!(features & NETIF_F_RXCSUM))
+		features &= ~NETIF_F_LRO;
 
 	return features;
 }
@@ -4750,7 +4749,7 @@ static int mtk_set_rxnfc(struct net_device *dev, struct ethtool_rxnfc *cmd)
 
 	switch (cmd->cmd) {
 	case ETHTOOL_SRXCLSRLINS:
-		if (dev->hw_features & NETIF_F_LRO)
+		if (dev->features & NETIF_F_LRO)
 			ret = mtk_hwlro_add_ipaddr(dev, cmd);
 		break;
 	case ETHTOOL_SRXCLSRLDEL:

-- 
2.53.0

