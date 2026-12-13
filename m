From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:21 +0530
Subject: [PATCH 3/3] Input: mtk-pmic-keys - Add MT6363
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-keys-v1-3-1ba26a95e838@yahoo.com>
References: <20261213-aries-keys-v1-0-1ba26a95e838@yahoo.com>
In-Reply-To: <20261213-aries-keys-v1-0-1ba26a95e838@yahoo.com>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chen Zhong <chen.zhong@mediatek.com>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150858; l=2711;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=3JToCrNhfU7y8Uqz4e95JVke784i86SBmuf369Hdx9E=;
 b=dkzRBa6DHVaM6/8IPpG0Iz1TjSPh6LlHRRTfw4wkjZEL0amppAz/zvDalsRq9ui+tJ5vOU4jL
 xzureQL6xnBD8FfZVh+fM1GCbQTX2SBSqFuObbcRe5KICLBLkO8FTTY
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the keys of the MT6363 SPMI PMIC. Its parent is a plain regmap
device rather than an MT6397 MFD. The long press reset is configured by
the bootloader and left alone.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/input/keyboard/mtk-pmic-keys.c | 31 ++++++++++++++++++++++++++++++-
 1 file changed, 30 insertions(+), 1 deletion(-)

diff --git a/drivers/input/keyboard/mtk-pmic-keys.c b/drivers/input/keyboard/mtk-pmic-keys.c
index 401e7143185e..a2541851cb19 100644
--- a/drivers/input/keyboard/mtk-pmic-keys.c
+++ b/drivers/input/keyboard/mtk-pmic-keys.c
@@ -56,6 +56,7 @@ struct mtk_pmic_regs {
 	u32 pmic_rst_reg;
 	u32 rst_lprst_mask; /* Long-press reset timeout bitmask */
 	bool key_release_irq;
+	bool parent_regmap; /* the parent is a plain regmap device, not an MT6397 MFD */
 };
 
 static const struct mtk_pmic_regs mt6397_regs = {
@@ -134,6 +135,23 @@ static const struct mtk_pmic_regs mt6359_regs = {
 	.key_release_irq = true,
 };
 
+/*
+ * MT6363 (SPMI): long-press reset is configured by the bootloader in
+ * STRUP_CON11/12 and left alone (pmic_rst_reg = 0).
+ */
+#define MT6363_TOPSTATUS		0x1e
+
+static const struct mtk_pmic_regs mt6363_regs = {
+	.keys_regs[MTK_PMIC_PWRKEY_INDEX] =
+		MTK_PMIC_KEYS_REGS(MT6363_TOPSTATUS,
+				   0x2, 0, 0, 0),
+	.keys_regs[MTK_PMIC_HOMEKEY_INDEX] =
+		MTK_PMIC_KEYS_REGS(MT6363_TOPSTATUS,
+				   0x8, 0, 0, 0),
+	.key_release_irq = true,
+	.parent_regmap = true,
+};
+
 struct mtk_pmic_keys_info {
 	struct mtk_pmic_keys *keys;
 	const struct mtk_pmic_keys_regs *regs;
@@ -164,6 +182,9 @@ static void mtk_pmic_keys_lp_reset_setup(struct mtk_pmic_keys *keys,
 	u32 value, mask;
 	int error;
 
+	if (!regs->pmic_rst_reg)
+		return;
+
 	kregs_home = &regs->keys_regs[MTK_PMIC_HOMEKEY_INDEX];
 	kregs_pwr = &regs->keys_regs[MTK_PMIC_PWRKEY_INDEX];
 
@@ -306,6 +327,9 @@ static DEFINE_SIMPLE_DEV_PM_OPS(mtk_pmic_keys_pm_ops, mtk_pmic_keys_suspend,
 
 static const struct of_device_id of_mtk_pmic_keys_match_tbl[] = {
 	{
+		.compatible = "mediatek,mt6363-keys",
+		.data = &mt6363_regs,
+	}, {
 		.compatible = "mediatek,mt6397-keys",
 		.data = &mt6397_regs,
 	}, {
@@ -348,8 +372,13 @@ static int mtk_pmic_keys_probe(struct platform_device *pdev)
 		return -ENOMEM;
 
 	keys->dev = &pdev->dev;
-	keys->regmap = pmic_chip->regmap;
 	mtk_pmic_regs = of_id->data;
+	if (mtk_pmic_regs->parent_regmap)
+		keys->regmap = dev_get_regmap(pdev->dev.parent, NULL);
+	else
+		keys->regmap = pmic_chip->regmap;
+	if (!keys->regmap)
+		return -ENODEV;
 
 	keys->input_dev = input_dev = devm_input_allocate_device(keys->dev);
 	if (!input_dev) {

-- 
2.56.1

