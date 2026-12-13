From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:04:18 +0530
Subject: [PATCH 4/4] rtc: mt6397: Add MT6685
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-rtc-v1-4-f47b95696e4f@yahoo.com>
References: <20261213-aries-rtc-v1-0-f47b95696e4f@yahoo.com>
In-Reply-To: <20261213-aries-rtc-v1-0-f47b95696e4f@yahoo.com>
To: Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Eddie Huang <eddie.huang@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Lee Jones <lee@kernel.org>
Cc: linux-rtc@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150854; l=9402;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=orCHy+nJ7j4cOz8jLPydePuNUf9Wy+ioS/zgHlP5H4Q=;
 b=FYiZsmVtgEk3yAL0jy+4idNdVFmWBlYM8vV41tl+QXdXWl5TwtSQoSBK8zrxtGYJ0hceHC5+X
 T+2j15mQiSODsDGzQCIO+faVZd3VAL43xh8DqGlc0LhXn/fZ9B2aEh8
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RTC of the MT6685 SPMI PMIC. Its registers are 16 bit wide but
the SPMI bus is 8 bit: access them through a 16 bit regmap on top of the
one of the PMIC. The RTC block needs its main clock ungated to be
accessed.

Its battery backed storage is two fuel gauge bytes, each unlocked by its
own key sequence. The alarm interrupt is optional.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/rtc/Kconfig            |   2 +-
 drivers/rtc/rtc-mt6397.c       | 176 +++++++++++++++++++++++++++++++++++------
 include/linux/mfd/mt6397/rtc.h |   5 ++
 3 files changed, 160 insertions(+), 23 deletions(-)

diff --git a/drivers/rtc/Kconfig b/drivers/rtc/Kconfig
index 4e5faa3a0a03..9d4e9c21fbf2 100644
--- a/drivers/rtc/Kconfig
+++ b/drivers/rtc/Kconfig
@@ -1970,7 +1970,7 @@ config RTC_DRV_MT2712
 
 config RTC_DRV_MT6397
 	tristate "MediaTek PMIC based RTC"
-	depends on MFD_MT6397 || COMPILE_TEST
+	depends on MFD_MT6397 || MFD_MTK_SPMI_PMIC || COMPILE_TEST
 	select IRQ_DOMAIN
 	help
 	  This selects the MediaTek(R) RTC driver. RTC is part of MediaTek
diff --git a/drivers/rtc/rtc-mt6397.c b/drivers/rtc/rtc-mt6397.c
index 840617635640..ddebfdd7e64e 100644
--- a/drivers/rtc/rtc-mt6397.c
+++ b/drivers/rtc/rtc-mt6397.c
@@ -17,6 +17,12 @@
 #include <linux/rtc.h>
 #include <linux/mfd/mt6397/rtc.h>
 
+/* MT6685 top registers */
+#define MT6685_TOP_DIG_WPK		0x3a8
+#define MT6685_TOP_DIG_WPK_H		0x3a9
+#define MT6685_SCK_TOP_CKPDN_CON0_CLR	0x516
+#define MT6685_RTC_MCLK_PDN		BIT(4)
+
 static int mtk_rtc_write_trigger(struct mt6397_rtc *rtc)
 {
 	int ret;
@@ -275,6 +281,14 @@ static const struct mtk_rtc_spare mtk_rtc_alarm_spares[] = {
 	{ .reg = RTC_AL_MTH, .mask = RTC_SPARE_MASK },
 };
 
+/* Fuel gauge bytes of the MT6685, each unlocked by its own key sequence */
+static const struct mtk_rtc_spare mt6685_rtc_spares[] = {
+	{ .reg = RTC_RG_FG2_MT6685, .mask = GENMASK(7, 0),
+	  .key = { 0xaf, 0xaf, 0x5e } },
+	{ .reg = RTC_RG_FG3_MT6685, .mask = GENMASK(7, 0),
+	  .key = { 0x66, 0x66, 0xf1 } },
+};
+
 static const struct mtk_rtc_spare *mtk_rtc_spares(struct mt6397_rtc *rtc,
 						  unsigned int *num)
 {
@@ -370,10 +384,103 @@ static int mtk_rtc_nvram_write(void *priv, unsigned int offset, void *val,
 	return ret;
 }
 
+/*
+ * On PMICs connected over SPMI the RTC registers are 16 bit wide but the
+ * bus is 8 bit: access them through a 16 bit regmap on top of the one of
+ * the PMIC, covering only the RTC block.
+ */
+#define MTK_RTC_SPMI_MAX_REG	0x50
+
+struct mtk_rtc_spmi {
+	struct regmap *pmic;
+	u32 base;
+};
+
+static int mtk_rtc_spmi_reg_read(void *context, unsigned int reg,
+				 unsigned int *val)
+{
+	struct mtk_rtc_spmi *spmi = context;
+	u8 buf[2];
+	int ret;
+
+	ret = regmap_bulk_read(spmi->pmic, spmi->base + reg, buf, sizeof(buf));
+	if (ret)
+		return ret;
+
+	*val = buf[0] | buf[1] << 8;
+
+	return 0;
+}
+
+static int mtk_rtc_spmi_reg_write(void *context, unsigned int reg,
+				  unsigned int val)
+{
+	struct mtk_rtc_spmi *spmi = context;
+	u8 buf[2] = { val & 0xff, val >> 8 };
+
+	return regmap_bulk_write(spmi->pmic, spmi->base + reg, buf, sizeof(buf));
+}
+
+static const struct regmap_config mtk_rtc_spmi_regmap_config = {
+	.name = "rtc",
+	.reg_bits = 16,
+	.val_bits = 16,
+	.reg_stride = 2,
+	.max_register = MTK_RTC_SPMI_MAX_REG,
+	.reg_read = mtk_rtc_spmi_reg_read,
+	.reg_write = mtk_rtc_spmi_reg_write,
+};
+
+static int mtk_rtc_spmi_init(struct platform_device *pdev,
+			     struct mt6397_rtc *rtc)
+{
+	struct device *dev = &pdev->dev;
+	struct mtk_rtc_spmi *spmi;
+	struct regmap *pmic;
+	int ret;
+
+	spmi = devm_kzalloc(dev, sizeof(*spmi), GFP_KERNEL);
+	if (!spmi)
+		return -ENOMEM;
+
+	pmic = dev_get_regmap(dev->parent, NULL);
+	if (!pmic)
+		return -ENODEV;
+
+	ret = of_property_read_u32(dev->of_node, "reg", &spmi->base);
+	if (ret)
+		return ret;
+
+	spmi->pmic = pmic;
+	/* The regmap below is relative to the RTC block */
+	rtc->addr_base = 0;
+
+	/* The RTC needs its main clock to be accessed */
+	ret = regmap_write(pmic, MT6685_TOP_DIG_WPK, 0x15);
+	if (!ret)
+		ret = regmap_write(pmic, MT6685_TOP_DIG_WPK_H, 0x63);
+	if (!ret)
+		ret = regmap_write(pmic, MT6685_SCK_TOP_CKPDN_CON0_CLR,
+				   MT6685_RTC_MCLK_PDN);
+	if (ret)
+		return ret;
+
+	rtc->regmap = devm_regmap_init(dev, NULL, spmi,
+				       &mtk_rtc_spmi_regmap_config);
+	if (IS_ERR(rtc->regmap))
+		return PTR_ERR(rtc->regmap);
+
+	rtc->irq = platform_get_irq_optional(pdev, 0);
+	if (rtc->irq < 0 && rtc->irq != -ENXIO)
+		return rtc->irq;
+
+	return 0;
+}
+
 static int mtk_rtc_probe(struct platform_device *pdev)
 {
 	struct resource *res;
-	struct mt6397_chip *mt6397_chip = dev_get_drvdata(pdev->dev.parent);
+	struct mt6397_chip *mt6397_chip;
 	struct nvmem_config nvmem_cfg = {
 		.name = "mt6397_rtc_spare",
 		.word_size = 1,
@@ -390,18 +497,28 @@ static int mtk_rtc_probe(struct platform_device *pdev)
 	if (!rtc)
 		return -ENOMEM;
 
-	res = platform_get_resource(pdev, IORESOURCE_MEM, 0);
-	if (!res)
-		return -EINVAL;
-	rtc->addr_base = res->start;
-
 	rtc->data = of_device_get_match_data(&pdev->dev);
 
-	rtc->irq = platform_get_irq(pdev, 0);
-	if (rtc->irq < 0)
-		return rtc->irq;
+	if (rtc->data->spmi) {
+		ret = mtk_rtc_spmi_init(pdev, rtc);
+		if (ret)
+			return dev_err_probe(&pdev->dev, ret,
+					     "Failed to set up the SPMI RTC\n");
+	} else {
+		mt6397_chip = dev_get_drvdata(pdev->dev.parent);
+
+		res = platform_get_resource(pdev, IORESOURCE_MEM, 0);
+		if (!res)
+			return -EINVAL;
+		rtc->addr_base = res->start;
+
+		rtc->irq = platform_get_irq(pdev, 0);
+		if (rtc->irq < 0)
+			return rtc->irq;
+
+		rtc->regmap = mt6397_chip->regmap;
+	}
 
-	rtc->regmap = mt6397_chip->regmap;
 	mutex_init(&rtc->lock);
 
 	ret = mtk_rtc_reset_alarm_status(rtc);
@@ -414,19 +531,22 @@ static int mtk_rtc_probe(struct platform_device *pdev)
 	if (IS_ERR(rtc->rtc_dev))
 		return PTR_ERR(rtc->rtc_dev);
 
-	ret = devm_request_threaded_irq(&pdev->dev, rtc->irq, NULL,
-					mtk_rtc_irq_handler_thread,
-					IRQF_ONESHOT | IRQF_TRIGGER_HIGH,
-					"mt6397-rtc", rtc);
+	if (rtc->irq > 0) {
+		ret = devm_request_threaded_irq(&pdev->dev, rtc->irq, NULL,
+						mtk_rtc_irq_handler_thread,
+						IRQF_ONESHOT | IRQF_TRIGGER_HIGH,
+						"mt6397-rtc", rtc);
+		if (ret) {
+			dev_err(&pdev->dev, "Failed to request alarm IRQ: %d: %d\n",
+				rtc->irq, ret);
+			return ret;
+		}
 
-	if (ret) {
-		dev_err(&pdev->dev, "Failed to request alarm IRQ: %d: %d\n",
-			rtc->irq, ret);
-		return ret;
+		device_init_wakeup(&pdev->dev, true);
+	} else {
+		clear_bit(RTC_FEATURE_ALARM, rtc->rtc_dev->features);
 	}
 
-	device_init_wakeup(&pdev->dev, true);
-
 	rtc->rtc_dev->ops = &mtk_rtc_ops;
 	if (rtc->data->year_offset) {
 		/* 7 bit year counter starting in 1900 + year_offset */
@@ -457,7 +577,7 @@ static int mt6397_rtc_suspend(struct device *dev)
 {
 	struct mt6397_rtc *rtc = dev_get_drvdata(dev);
 
-	if (device_may_wakeup(dev))
+	if (rtc->irq > 0 && device_may_wakeup(dev))
 		enable_irq_wake(rtc->irq);
 
 	return 0;
@@ -467,7 +587,7 @@ static int mt6397_rtc_resume(struct device *dev)
 {
 	struct mt6397_rtc *rtc = dev_get_drvdata(dev);
 
-	if (device_may_wakeup(dev))
+	if (rtc->irq > 0 && device_may_wakeup(dev))
 		disable_irq_wake(rtc->irq);
 
 	return 0;
@@ -481,6 +601,17 @@ static const struct mtk_rtc_data mt6358_rtc_data = {
 	.wrtgr = RTC_WRTGR_MT6358,
 };
 
+static const struct mtk_rtc_data mt6685_rtc_data = {
+	.wrtgr = RTC_WRTGR_MT6358,
+	.spmi = true,
+	/* Same year 0 as the vendor kernel, which may share the RTC */
+	.year_offset = 68,
+	.reset_alarm_status = true,
+	.alarm_no_oneshot = true,
+	.spares = mt6685_rtc_spares,
+	.num_spares = ARRAY_SIZE(mt6685_rtc_spares),
+};
+
 static const struct mtk_rtc_data mt6397_rtc_data = {
 	.wrtgr = RTC_WRTGR_MT6397,
 };
@@ -490,6 +621,7 @@ static const struct of_device_id mt6397_rtc_of_match[] = {
 	{ .compatible = "mediatek,mt6357-rtc", .data = &mt6358_rtc_data },
 	{ .compatible = "mediatek,mt6358-rtc", .data = &mt6358_rtc_data },
 	{ .compatible = "mediatek,mt6397-rtc", .data = &mt6397_rtc_data },
+	{ .compatible = "mediatek,mt6685-rtc", .data = &mt6685_rtc_data },
 	{ }
 };
 MODULE_DEVICE_TABLE(of, mt6397_rtc_of_match);
diff --git a/include/linux/mfd/mt6397/rtc.h b/include/linux/mfd/mt6397/rtc.h
index 019e473d6b09..aa917761e4d6 100644
--- a/include/linux/mfd/mt6397/rtc.h
+++ b/include/linux/mfd/mt6397/rtc.h
@@ -58,6 +58,10 @@
 #define RTC_AL_MTH             0x0022
 #define RTC_SPARE_MASK         GENMASK(15, 8)
 
+/* MT6685 fuel gauge bytes (vendor RTC_RG_FG2/3, relative to BBPU) */
+#define RTC_RG_FG2_MT6685      0x004c
+#define RTC_RG_FG3_MT6685      0x004e
+
 #define RTC_AL_SEC_MASK        0x003f
 #define RTC_AL_MIN_MASK        0x003f
 #define RTC_AL_HOU_MASK        0x001f
@@ -82,6 +86,7 @@ struct mtk_rtc_spare {
 
 struct mtk_rtc_data {
 	u32                     wrtgr;
+	bool                    spmi;
 	/* Years between 1900 and the year 0 of the hardware, if not handled by the core */
 	int                     year_offset;
 	/* The alarm status in BBPU must be reset before the next alarm */

-- 
2.56.1

