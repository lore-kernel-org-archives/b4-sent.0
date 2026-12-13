From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:46 +0530
Subject: [PATCH 4/6] pmdomain: mediatek: Allow optional bus protection
 blocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-pmdomain-v1-4-325880e0685d@yahoo.com>
References: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
In-Reply-To: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-pm@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150822; l=4024;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=cJQpehd2GAUO1H6dACwhmxlPjGbcbbrhKolKjpbRhBQ=;
 b=NBqpzarkBBsU5qyiZ5FJcBbX6sQ6fvQKnbgudh87SLd35Yp08TKr6mtTG1iSsOh8G1fjT/uBz
 UsS4hePIpXMC8Ho3B1KLJbe5NFLN4V7s03suvIs3ggKf+SNBpaKvt5D
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On MT6983 the bus protection registers of the VCP domain are in VLPCFG,
which is taken through the mediatek,vlpcfg phandle rather than
access-controllers (see the binding).

Let the SoC data declare a number of trailing bus protection blocks as
optional in access-controllers, fill a missing VLP block from the
mediatek,vlpcfg phandle, and check at domain creation that every block
a domain uses was found, instead of failing at its first power on.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/pmdomain/mediatek/mtk-pm-domains.c | 38 +++++++++++++++++++++++-------
 drivers/pmdomain/mediatek/mtk-pm-domains.h |  1 +
 2 files changed, 31 insertions(+), 8 deletions(-)

diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.c b/drivers/pmdomain/mediatek/mtk-pm-domains.c
index ae2119949e1d..663490a58b4d 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.c
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.c
@@ -926,6 +926,20 @@ generic_pm_domain *scpsys_add_one_domain(struct scpsys *scpsys, struct device_no
 	pd->hwv_data = hwv_domain_data;
 	pd->scpsys = scpsys;
 
+	if (domain_data && scpsys->soc_data->num_optional_bus_prot_blocks) {
+		for (i = 0; i < SPM_MAX_BUS_PROT_DATA; i++) {
+			const struct scpsys_bus_prot_data *bpd = &domain_data->bp_cfg[i];
+
+			if (!bpd->bus_prot_set_clr_mask)
+				break;
+			if (!scpsys_bus_protect_get_regmap(pd, bpd) ||
+			    !scpsys_bus_protect_get_sta_regmap(pd, bpd))
+				return dev_err_ptr_probe(scpsys->dev, -EINVAL,
+							 "%pOF: missing bus protection controller\n",
+							 node);
+		}
+	}
+
 	if (MTK_SCPD_CAPS(pd, MTK_SCPD_DOMAIN_SUPPLY)) {
 		pd->supply = devm_of_regulator_get_optional(scpsys->dev, node, "domain");
 		if (IS_ERR(pd->supply))
@@ -1269,32 +1283,40 @@ static int scpsys_get_bus_protection(struct device *dev, struct scpsys *scpsys)
 	int i, num_handles;
 
 	num_handles = of_count_phandle_with_args(np, "access-controllers", NULL);
-	if (num_handles < 0 || num_handles != soc->num_bus_prot_blocks)
+	if (num_handles < 0 ||
+	    num_handles < soc->num_bus_prot_blocks - soc->num_optional_bus_prot_blocks ||
+	    num_handles > soc->num_bus_prot_blocks)
 		return dev_err_probe(dev, -EINVAL,
 				     "Cannot get access controllers: expected %u, got %d\n",
 				     soc->num_bus_prot_blocks, num_handles);
 
-	scpsys->bus_prot = devm_kmalloc_objs(dev, *scpsys->bus_prot,
+	scpsys->bus_prot = devm_kzalloc_objs(dev, *scpsys->bus_prot,
 					     soc->num_bus_prot_blocks);
 	if (!scpsys->bus_prot)
 		return -ENOMEM;
 
 	for (i = 0; i < soc->num_bus_prot_blocks; i++) {
-		enum scpsys_bus_prot_block bp_type;
+		enum scpsys_bus_prot_block bp_type = soc->bus_prot_blocks[i];
 		struct device_node *node;
 
-		node = of_parse_phandle(np, "access-controllers", i);
-		if (!node)
-			return -EINVAL;
-
 		/*
 		 * Index the bus protection regmaps so that we don't have to
 		 * find the right one by type with a loop at every execution
 		 * of power sequence(s).
 		 */
-		bp_type = soc->bus_prot_blocks[i];
 		scpsys->bus_prot_index[bp_type] = i;
+		if (i < num_handles)
+			node = of_parse_phandle(np, "access-controllers", i);
+		else if (bp_type == BUS_PROT_BLOCK_VLP)
+			node = of_parse_phandle(np, "mediatek,vlpcfg", 0);
+		else
+			continue;
 
+		if (!node) {
+			if (i < num_handles)
+				return -EINVAL;
+			continue;
+		}
 		scpsys->bus_prot[i] = device_node_to_regmap(node);
 		of_node_put(node);
 		if (IS_ERR_OR_NULL(scpsys->bus_prot[i]))
diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.h b/drivers/pmdomain/mediatek/mtk-pm-domains.h
index a6ea5b343bf7..1abc49a9bab5 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.h
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.h
@@ -219,6 +219,7 @@ struct scpsys_soc_data {
 	int num_hwv_domains;
 	enum scpsys_bus_prot_block *bus_prot_blocks;
 	int num_bus_prot_blocks;
+	int num_optional_bus_prot_blocks;
 	enum scpsys_mtcmos_type type;
 };
 

-- 
2.56.1

