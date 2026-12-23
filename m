From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 23 Dec 2026 08:51:52 +0000
Subject: [PATCH net 3/3] net: ethernet: mtk_eth_soc: release PPE tables and
 debugfs on removal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mtk-ppe-fixes-v1-3-a77496249fd8@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798015914; l=3437;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=Lx8NER4TW20DOWem9790buzZTjDJ8q6FCUI2w5wtjNE=;
 b=anFq4Rqdtms8irl9RgOLkJC5L53L4whTxx85T7e1PB5arDwXeKZYIxrhahm6wcF4EsaeJO8nA
 GKxgUWOROF6Ci8g390DMQ4tX32eHNrjEnAS7zn1rs4ILi0dd0CGglYm
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Normal removal skips the PPE cleanup used by probe failure. The
debugfs directories survive both paths and can prevent a new PPE
instance from registering its files on rebind.

Keep the directory dentry in the PPE, remove the directory before
destroying the L2 table and invoke the same cleanup after netdev
and NAPI teardown on removal.

OpenAI Codex (GPT-6) assisted with the change and testing.

Fixes: ba37b7caf1ed ("net: ethernet: mtk_eth_soc: add support for initializing the PPE")
Fixes: 33fc42de3327 ("net: ethernet: mtk_eth_soc: support creating mac address based offload entries")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c     | 1 +
 drivers/net/ethernet/mediatek/mtk_ppe.c         | 2 ++
 drivers/net/ethernet/mediatek/mtk_ppe.h         | 2 +-
 drivers/net/ethernet/mediatek/mtk_ppe_debugfs.c | 6 ++++--
 4 files changed, 8 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 191791221789..2a53c63fad8e 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -5476,6 +5476,7 @@ static void mtk_remove(struct platform_device *pdev)
 	mtk_free_dev(eth);
 	mtk_sgmii_destroy(eth);
 	free_netdev(eth->dummy_dev);
+	mtk_ppe_deinit(eth);
 	mtk_mdio_cleanup(eth);
 	mtk_hw_deinit(eth);
 }
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index 5f9021c3adea..5e1cada8ceaf 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -1,6 +1,7 @@
 // SPDX-License-Identifier: GPL-2.0-only
 /* Copyright (C) 2020 Felix Fietkau <nbd@nbd.name> */
 
+#include <linux/debugfs.h>
 #include <linux/kernel.h>
 #include <linux/io.h>
 #include <linux/iopoll.h>
@@ -948,6 +949,7 @@ void mtk_ppe_deinit(struct mtk_eth *eth)
 	for (i = 0; i < ARRAY_SIZE(eth->ppe); i++) {
 		if (!eth->ppe[i])
 			return;
+		debugfs_remove(eth->ppe[i]->debugfs_dir);
 		rhashtable_destroy(&eth->ppe[i]->l2_flows);
 	}
 }
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.h b/drivers/net/ethernet/mediatek/mtk_ppe.h
index ba85e39a155b..f3eb9632e17a 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.h
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.h
@@ -326,7 +326,7 @@ struct mtk_ppe {
 	struct device *dev;
 	void __iomem *base;
 	int version;
-	char dirname[5];
+	struct dentry *debugfs_dir;
 	bool accounting;
 
 	void *foe_table;
diff --git a/drivers/net/ethernet/mediatek/mtk_ppe_debugfs.c b/drivers/net/ethernet/mediatek/mtk_ppe_debugfs.c
index 570ebf91f693..88be8145ca48 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe_debugfs.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe_debugfs.c
@@ -184,10 +184,12 @@ DEFINE_SHOW_ATTRIBUTE(mtk_ppe_debugfs_foe_bind);
 int mtk_ppe_debugfs_init(struct mtk_ppe *ppe, int index)
 {
 	struct dentry *root;
+	char dirname[5];
 
-	snprintf(ppe->dirname, sizeof(ppe->dirname), "ppe%d", index);
+	snprintf(dirname, sizeof(dirname), "ppe%d", index);
 
-	root = debugfs_create_dir(ppe->dirname, NULL);
+	root = debugfs_create_dir(dirname, NULL);
+	ppe->debugfs_dir = root;
 	debugfs_create_file("entries", S_IRUGO, root, ppe, &mtk_ppe_debugfs_foe_all_fops);
 	debugfs_create_file("bind", S_IRUGO, root, ppe, &mtk_ppe_debugfs_foe_bind_fops);
 

-- 
2.53.0

