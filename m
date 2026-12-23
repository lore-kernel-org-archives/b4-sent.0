From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 23 Dec 2026 08:51:51 +0000
Subject: [PATCH net 2/3] net: ethernet: mtk_eth_soc: manage the flow cookie
 table once per device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mtk-ppe-fixes-v1-2-a77496249fd8@gmail.com>
References: <20261223-mtk-ppe-fixes-v1-0-a77496249fd8@gmail.com>
In-Reply-To: <20261223-mtk-ppe-fixes-v1-0-a77496249fd8@gmail.com>
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Pablo Neira Ayuso <pablo@netfilter.org>, Elad Yifee <eladwf@gmail.com>
Cc: netdev@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798015914; l=1798;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=t54tpsERbJkG7bKBk7K9fOfArH6kA/ZH8TFBzyEKcgs=;
 b=9+S6WLB7yLOMudTA2svkmZt1Zt6mra6BvHxKFMD0+OtB/vxO0BEpjLQ7u3RncpWoGyBGfucT8
 TamVrXfKXSFArkKdAUu/sg/rFFslgfWKuVZcBwGpb1b4niZax9yalGN
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The probe loop initializes one PPE at a time but the flow cookie
table belongs to the Ethernet device. Reinitializing it for the
next PPE loses the previous allocation. There is also no matching
destruction on remove or after later probe failures.

Initialize the table for the first PPE only and register a managed
cleanup action before probe can publish the net devices.

OpenAI Codex (GPT-6) assisted with the change and testing.

Fixes: 502e84e2382d ("net: ethernet: mtk_eth_soc: add flow offloading support")
Fixes: dee4dd10c79a ("net: ethernet: mtk_eth_soc: ppe: add support for multiple PPEs")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe_offload.c | 18 ++++++++++++++++--
 1 file changed, 16 insertions(+), 2 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
index 8ca694bb5e1b..c9897443d291 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe_offload.c
@@ -688,9 +688,23 @@ int mtk_eth_setup_tc(struct net_device *dev, enum tc_setup_type type,
 	}
 }
 
+static void mtk_eth_offload_destroy(void *data)
+{
+	rhashtable_destroy(data);
+}
+
 int mtk_eth_offload_init(struct mtk_eth *eth, u8 id)
 {
-	if (!eth->ppe[id] || !eth->ppe[id]->foe_table)
+	int err;
+
+	/* The flow cookie table is shared by all PPEs on this device. */
+	if (id || !eth->ppe[id] || !eth->ppe[id]->foe_table)
 		return 0;
-	return rhashtable_init(&eth->flow_table, &mtk_flow_ht_params);
+
+	err = rhashtable_init(&eth->flow_table, &mtk_flow_ht_params);
+	if (err)
+		return err;
+
+	return devm_add_action_or_reset(eth->dev, mtk_eth_offload_destroy,
+					&eth->flow_table);
 }

-- 
2.53.0

