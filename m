From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 23 Dec 2026 00:34:11 +0000
Subject: [PATCH net v3 2/8] net: ethernet: mtk_eth_soc: track DMA ownership
 per MAC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mtk-eth-resource-fixes-v3-2-1d01af3e6104@gmail.com>
References: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
In-Reply-To: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Russell King <linux@armlinux.org.uk>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>, Sean Wang <sean.wang@mediatek.com>
Cc: Frank Wunderlich <frank-w@public-files.de>, 
 =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 John Crispin <john@phrozen.org>, Michael Lee <igvtee@gmail.com>, 
 Stefan Roese <sr@denx.de>, bpf@vger.kernel.org, 
 Piotr Kubik <piotr@kubik.pl>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797986055; l=3348;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=eGrirOh00YaCrfURFlEWRMRulmi+iDkcBsBlGpu/kPo=;
 b=fUU4Z0JXXIoB23gX7r6pBxI0MMtKR7SdusHtZm4bfA5R204URmw+YqfZeStRe0Zatp6lS6D3W
 TyjRIUWaMnhDiLU4WDqAd7RwN3BCg6hp0RC692f/UDZtJQsjYpT7oQm
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

During reset, mtk_pending_work() stops the running MACs directly,
leaving IFF_UP set. When a reopen fails, dev_close() calls ndo_stop
again. A second stop can underflow dma_refcnt or stop the shared
engine underneath another MAC that has already reopened.

Record each MAC's reference after the last fallible step of open.
Check it before stopping phylink or dropping the reference. The
global count alone cannot identify the owner. The guard also covers a
close after a failed XDP reopen and an interface already stopped
during driver removal.

For stable backports, this patch requires the preceding patch,
"net: ethernet: mtk_eth_soc: allocate DSA metadata before
starting DMA", on trees containing c6d96df9fa2c. That commit
allocates DSA metadata after acquiring the DMA reference. Without
the prerequisite, an allocation failure can still leak the
reference even with per-MAC ownership tracking.

An independent review with Claude Opus 5.5 identified the extra stop.
With OpenAI Codex (GPT-6) I reproduced it in a host harness using
the driver's open and stop functions with stubbed PHY and DMA
operations. Failing the second PHY connection after reopening the
first MAC disabled both NAPI instances. With this change the first
MAC keeps its reference and NAPI until its own close. I did not
test the failure on multi-MAC hardware or run kernel selftests.

Tested-by: Piotr Kubik <piotr@kubik.pl>
Fixes: 656e705243fd ("net-next: mediatek: add support for MT7623 ethernet")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 8 ++++++++
 drivers/net/ethernet/mediatek/mtk_eth_soc.h | 2 ++
 2 files changed, 10 insertions(+)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 31f056ff75ee..8880416632ec 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -3718,6 +3718,7 @@ static int mtk_open(struct net_device *dev)
 		refcount_inc(&eth->dma_refcnt);
 	}
 
+	mac->dma_user = true;
 	phylink_start(mac->phylink);
 	netif_tx_start_all_queues(dev);
 
@@ -3768,6 +3769,13 @@ static int mtk_stop(struct net_device *dev)
 	struct mtk_eth *eth = mac->hw;
 	int i;
 
+	/* Recovery can close a MAC after a failed reopen. Removal
+	 * can also stop a MAC that is already down.
+	 */
+	if (!mac->dma_user)
+		return 0;
+
+	mac->dma_user = false;
 	phylink_stop(mac->phylink);
 
 	netif_tx_disable(dev);
diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.h b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
index 88a9b3b23bea..2778bceeb577 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.h
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.h
@@ -1362,6 +1362,7 @@ struct mtk_eth {
  *			SoC
  * @id:			The number of the MAC
  * @interface:		Interface mode kept for detecting change in hw settings
+ * @dma_user:		This MAC holds a reference to the shared DMA engine
  * @of_node:		Our devicetree node
  * @hw:			Backpointer to our main datastruture
  * @hw_stats:		Packet statistics counter
@@ -1370,6 +1371,7 @@ struct mtk_mac {
 	int				id;
 	phy_interface_t			interface;
 	u8				ppe_idx;
+	bool				dma_user;
 	int				speed;
 	struct device_node		*of_node;
 	struct phylink			*phylink;

-- 
2.53.0

