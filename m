From: Roman Vivchar <rva333@protonmail.com>
Date: Wed, 02 Dec 2026 20:11:48 +0200
Subject: [PATCH 3/3] memory: mtk-smi: add mt6797 SMI common support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-6797-smi-v1-3-993ac3c36b8e@protonmail.com>
References: <20261202-6797-smi-v1-0-993ac3c36b8e@protonmail.com>
In-Reply-To: <20261202-6797-smi-v1-0-993ac3c36b8e@protonmail.com>
To: Yong Wu <yong.wu@mediatek.com>, Krzysztof Kozlowski <krzk@kernel.org>, 
 Rob Herring <robh@kernel.org>, Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Roman Vivchar <rva333@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796235251; l=2102;
 i=rva333@protonmail.com; s=20260510; h=from:subject:message-id;
 bh=trGCl7G2PHpIcrm7sI4sXEY4xQPXAH5QeCnwNSBjh2k=;
 b=rI0NgqDRNLS+hpQDnqBV9gqSQ3x6I583PNJ9VJTw7B+ak95aIAXSsxtZWAjpBbCxvusNs0fyK
 h51nHJLukS/AlmxgnxngAcJYQCsLxrSver1EfyRXy5e0ZoPEi2uwYk7
X-Developer-Key: i=rva333@protonmail.com; a=ed25519;
 pk=zww/nWjBGoQ4POXCG0BV6fx2iuXK6jx77rsKPA5YK5Y=
X-Endpoint-Received: by B4 Relay for rva333@protonmail.com/20260510 with auth_id=777
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add platform data and initialization settings for the mt6797 SMI common.

Signed-off-by: Roman Vivchar <rva333@protonmail.com>
---
 drivers/memory/mtk-smi.c | 16 ++++++++++++++++
 1 file changed, 16 insertions(+)

diff --git a/drivers/memory/mtk-smi.c b/drivers/memory/mtk-smi.c
index fac6d8c64876..d748c59254fb 100644
--- a/drivers/memory/mtk-smi.c
+++ b/drivers/memory/mtk-smi.c
@@ -915,6 +915,14 @@ static const struct mtk_smi_reg_pair mtk_smi_common_mt6795_init[SMI_COMMON_INIT_
 	{SMI_READ_FIFO_TH, 0x191f},
 };
 
+static const struct mtk_smi_reg_pair mtk_smi_common_mt6797_init[SMI_COMMON_INIT_REGS_NR] = {
+	{SMI_L1LEN, 0xb},
+	{SMI_READ_FIFO_TH, 0x747f},
+	{SMI_M4U_TH, 0xf7e19085},
+	{SMI_FIFO_TH1, 0x43214e8},
+	{SMI_DCM, 0x403},
+};
+
 static const struct mtk_smi_reg_pair mtk_smi_common_mt8195_init[SMI_COMMON_INIT_REGS_NR] = {
 	{SMI_L1LEN, 0xb},
 	{SMI_M4U_TH, 0xe100e10},
@@ -945,6 +953,13 @@ static const struct mtk_smi_common_plat mtk_smi_common_mt6795 = {
 	.init     = mtk_smi_common_mt6795_init,
 };
 
+static const struct mtk_smi_common_plat mtk_smi_common_mt6797 = {
+	.type     = MTK_SMI_GEN2,
+	.bus_sel  = F_MMU1_LARB(1) | F_MMU1_LARB(2) | F_MMU1_LARB(3) |
+		    F_MMU1_LARB(4) | F_MMU1_LARB(5) | F_MMU1_LARB(6),
+	.init     = mtk_smi_common_mt6797_init,
+};
+
 static const struct mtk_smi_common_plat mtk_smi_common_mt6893 = {
 	.type     = MTK_SMI_GEN2,
 	.has_gals = true,
@@ -1030,6 +1045,7 @@ static const struct of_device_id mtk_smi_common_of_ids[] = {
 	{.compatible = "mediatek,mt2712-smi-common", .data = &mtk_smi_common_gen2},
 	{.compatible = "mediatek,mt6779-smi-common", .data = &mtk_smi_common_mt6779},
 	{.compatible = "mediatek,mt6795-smi-common", .data = &mtk_smi_common_mt6795},
+	{.compatible = "mediatek,mt6797-smi-common", .data = &mtk_smi_common_mt6797},
 	{.compatible = "mediatek,mt6893-smi-common", .data = &mtk_smi_common_mt6893},
 	{.compatible = "mediatek,mt8167-smi-common", .data = &mtk_smi_common_gen2},
 	{.compatible = "mediatek,mt8173-smi-common", .data = &mtk_smi_common_gen2},

-- 
2.56.1

