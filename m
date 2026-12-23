From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 23 Dec 2026 00:34:14 +0000
Subject: [PATCH net v3 5/8] net: ethernet: mtk_eth_soc: unregister MACs
 together on removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mtk-eth-resource-fixes-v3-5-1d01af3e6104@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797986055; l=3609;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=IMOi5qmG7V7nkViNfPqHz3TuHDhHOMo9p0yQFcqIbmY=;
 b=3zanSq4mj/+OPdgYXRoLUazKiVvW9xsGd/e9VqIXHRL+tCOEk+KmaswKJn607qB9fylKH8Aec
 r9Y/Ba8FtfUBm/VX8ygAKH1pCcx5mb6JBJRdH5N3GWXUT62ExrTV7uv
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_remove() directly calls mtk_stop() and
phylink_disconnect_phy() without RTNL, then unregisters each MAC.
The first unregister runs ndo_uninit() while a sibling may still
be using shared DMA and IRQs. A concurrent reset or userspace
link change can also overlap the direct stop.

Drain reset work before teardown. Collect the registered MACs
and unregister them under RTNL in one batch. The netdev core
closes every MAC before running ndo_uninit() on the first one.

An AI code review agent found the race. OpenAI Codex (GPT-6)
assisted with the fix and tests. A KUnit test registered one
to three synthetic MACs with every combination of active ports
and checked that all were stopped under RTNL before the first
ndo_uninit. The test ran in QEMU and used mock MAC operations.
A ZBT WE826-T2 test exercised unbind and rebind with a RAM
kernel, but this board has only one frame-engine MAC. No
NETSYS v2/v3 board or active WED client was tested.

Fixes: 79e9a4143852 ("net: ethernet: mediatek: fix issue of driver removal with interface is up")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 46 ++++++++---------------------
 1 file changed, 13 insertions(+), 33 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index a9926a29e062..5fb4631b2a4d 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -4563,21 +4563,21 @@ static void mtk_stop_reset_work(struct mtk_eth *eth)
 	disable_work_sync(&eth->pending_work);
 }
 
-static int mtk_unreg_dev(struct mtk_eth *eth)
+static void mtk_unreg_dev(struct mtk_eth *eth)
 {
+	LIST_HEAD(unreg_list);
 	int i;
 
+	/* All MACs must stop before ndo_uninit masks shared IRQs. */
+	rtnl_lock();
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
-			continue;
-
-		if (eth->netdev[i]->reg_state != NETREG_REGISTERED)
-			continue;
+		struct net_device *dev = eth->netdev[i];
 
-		unregister_netdev(eth->netdev[i]);
+		if (dev && dev->reg_state == NETREG_REGISTERED)
+			unregister_netdevice_queue(dev, &unreg_list);
 	}
-
-	return 0;
+	unregister_netdevice_many(&unreg_list);
+	rtnl_unlock();
 }
 
 static void mtk_sgmii_destroy(struct mtk_eth *eth)
@@ -4588,15 +4588,6 @@ static void mtk_sgmii_destroy(struct mtk_eth *eth)
 		mtk_pcs_lynxi_destroy(eth->sgmii_pcs[i]);
 }
 
-static int mtk_cleanup(struct mtk_eth *eth)
-{
-	mtk_sgmii_destroy(eth);
-	mtk_unreg_dev(eth);
-	mtk_free_dev(eth);
-
-	return 0;
-}
-
 static int mtk_get_link_ksettings(struct net_device *ndev,
 				  struct ethtool_link_ksettings *cmd)
 {
@@ -5461,28 +5452,17 @@ static int mtk_probe(struct platform_device *pdev)
 static void mtk_remove(struct platform_device *pdev)
 {
 	struct mtk_eth *eth = platform_get_drvdata(pdev);
-	struct mtk_mac *mac;
-	int i;
 
 	mtk_stop_reset_work(eth);
-
-	/* stop all devices to make sure that dma is properly shut down */
-	for (i = 0; i < MTK_MAX_DEVS; i++) {
-		if (!eth->netdev[i])
-			continue;
-		mtk_stop(eth->netdev[i]);
-		mac = netdev_priv(eth->netdev[i]);
-		phylink_disconnect_phy(mac->phylink);
-	}
-
+	mtk_unreg_dev(eth);
 	mtk_wed_exit();
-	mtk_hw_deinit(eth);
-
 	netif_napi_del(&eth->tx_napi);
 	netif_napi_del(&eth->rx_napi);
-	mtk_cleanup(eth);
+	mtk_free_dev(eth);
+	mtk_sgmii_destroy(eth);
 	free_netdev(eth->dummy_dev);
 	mtk_mdio_cleanup(eth);
+	mtk_hw_deinit(eth);
 }
 
 static const struct mtk_soc_data mt2701_data = {

-- 
2.53.0

