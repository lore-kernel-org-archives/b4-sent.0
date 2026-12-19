From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sat, 19 Dec 2026 12:05:13 +0000
Subject: [PATCH net v2 4/8] net: ethernet: mtk_eth_soc: drain reset work
 before teardown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-mtk-eth-resource-fixes-v2-4-0723d5df86db@gmail.com>
References: <20261219-mtk-eth-resource-fixes-v2-0-0723d5df86db@gmail.com>
In-Reply-To: <20261219-mtk-eth-resource-fixes-v2-0-0723d5df86db@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797681915; l=2950;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=PoExLSUMz3vraPiq7dD5scnQdrZfa9AsUEZK8VJw86c=;
 b=XsFLOkGoFhZuzKo70BTeku3hIQ8NvPYEhXMKTF8lOyTpOCVtvV8rf5R23SjA5hmY1TESSReB4
 0sYh7fjOa9MB3NCN0axr6GjpQh69ZAaAAee+n/+dXISBthtkHyoBAoP
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The DMA monitor rearms itself and can queue pending_work. The TX
watchdog can also queue pending_work. mtk_cleanup() currently frees
the netdevs before draining either work item. A queued reset can
then reach freed netdevs or run after the clocks are disabled.

Disable and drain the monitor first, then the reset worker, before
unregistration in both remove and failed-probe paths. Drain outside
RTNL because the reset worker takes that lock.

An AI code review agent identified the teardown race. OpenAI
Codex (GPT-6) assisted with the fix and tests. A KUnit test with
real workqueues held both jobs running, then checked the drain
order and rejected new scheduling. The test used test-only work
callbacks, not Mediatek hardware. It passed 16 iterations in
QEMU with lockdep. Kernel selftests did not cover this path.
The fix was not tested on a NETSYS v2/v3 device.

Fixes: 7c78b4ad9bbd ("net: mediatek: move the pending_work struct to the device generic struct")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 19 ++++++++++++-------
 1 file changed, 12 insertions(+), 7 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 71d1e05d4bc5..455235ce3c83 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -4529,6 +4529,15 @@ static int mtk_free_dev(struct mtk_eth *eth)
 	return 0;
 }
 
+static void mtk_stop_reset_work(struct mtk_eth *eth)
+{
+	/* The monitor rearms itself and the TX watchdog can still queue
+	 * a reset. Drain both before taking RTNL, which the reset needs.
+	 */
+	disable_delayed_work_sync(&eth->reset.monitor_work);
+	disable_work_sync(&eth->pending_work);
+}
+
 static int mtk_unreg_dev(struct mtk_eth *eth)
 {
 	int i;
@@ -4563,8 +4572,6 @@ static int mtk_cleanup(struct mtk_eth *eth)
 	mtk_sgmii_destroy(eth);
 	mtk_unreg_dev(eth);
 	mtk_free_dev(eth);
-	cancel_work_sync(&eth->pending_work);
-	cancel_delayed_work_sync(&eth->reset.monitor_work);
 
 	return 0;
 }
@@ -5407,13 +5414,9 @@ static int mtk_probe(struct platform_device *pdev)
 	return 0;
 
 err_unreg_netdev:
+	mtk_stop_reset_work(eth);
 	mtk_unreg_dev(eth);
 err_deinit_ppe:
-	/* A netdev opened while probe was still registering can have queued
-	 * the frame-engine reset worker, which takes rtnl and drives the
-	 * hardware; cancel it before anything below is torn down.
-	 */
-	cancel_work_sync(&eth->pending_work);
 	if (eth->dummy_dev) {
 		netif_napi_del(&eth->tx_napi);
 		netif_napi_del(&eth->rx_napi);
@@ -5439,6 +5442,8 @@ static void mtk_remove(struct platform_device *pdev)
 	struct mtk_mac *mac;
 	int i;
 
+	mtk_stop_reset_work(eth);
+
 	/* stop all devices to make sure that dma is properly shut down */
 	for (i = 0; i < MTK_MAX_DEVS; i++) {
 		if (!eth->netdev[i])

-- 
2.53.0

