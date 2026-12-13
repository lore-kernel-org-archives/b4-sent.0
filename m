From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:55 +0530
Subject: [PATCH 2/2] i2c: mt65xx: Add MT6983 SCP I2C controller support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-i2c-v1-2-2fb1592c46cc@yahoo.com>
References: <20261213-aries-i2c-v1-0-2fb1592c46cc@yahoo.com>
In-Reply-To: <20261213-aries-i2c-v1-0-2fb1592c46cc@yahoo.com>
To: Qii Wang <qii.wang@mediatek.com>, Andi Shyti <andi.shyti@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-i2c@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150833; l=10609;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=tNh5JS0+4UqD8O/VfWm9uF1EkHuZZXI1PyJ7eoK7b7Q=;
 b=RXXL1FHWILxfcOZAlIkczHtSG5KxLpG73zcHt3yt/xVrA5IoH/fLotSNq+AdlGCCUL/721oyL
 z8wfq11lM5BDMhlzqfwf3GYZkP2vpRk1g6Fs7jrsyRJeKRma7pmFAfW
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The I2C controllers of the MT6983 SCP subsystem are shared between the
SCP and the application processor. The AP channel registers are at
offset 0x200, with the MT8188 (v3) layout. There is no DMA engine: data
goes through a 16 byte FIFO, written before starting the transfer for a
write and read after the completion interrupt for a read. The AP also
has to route the controller interrupt to itself, and resume the
arbitration with the SCP after a timeout or a NACK.

On the OnePlus Pad, the MT6338 audio codec is on such a controller.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/i2c/busses/i2c-mt65xx.c | 142 ++++++++++++++++++++++++++++++++++++----
 1 file changed, 130 insertions(+), 12 deletions(-)

diff --git a/drivers/i2c/busses/i2c-mt65xx.c b/drivers/i2c/busses/i2c-mt65xx.c
index 45d0d7156d6e..2556cd32b3d1 100644
--- a/drivers/i2c/busses/i2c-mt65xx.c
+++ b/drivers/i2c/busses/i2c-mt65xx.c
@@ -33,14 +33,17 @@
 #define I2C_ACKERR			(1 << 1)
 #define I2C_TRANSAC_COMP		(1 << 0)
 #define I2C_TRANSAC_START		(1 << 0)
+#define I2C_RESUME_ARBIT			BIT(1)
 #define I2C_RS_MUL_CNFG			(1 << 15)
 #define I2C_RS_MUL_TRIG			(1 << 14)
 #define I2C_DCM_DISABLE			0x0000
 #define I2C_IO_CONFIG_OPEN_DRAIN	0x0003
 #define I2C_IO_CONFIG_PUSH_PULL		0x0000
 #define I2C_SOFT_RST			0x0001
+#define I2C_FSM_RST			BIT(2)
 #define I2C_HANDSHAKE_RST		0x0020
 #define I2C_FIFO_ADDR_CLR		0x0001
+#define I2C_FIFO_ADDR_CLR_MCH		BIT(2)
 #define I2C_DELAY_LEN			0x0002
 #define I2C_ST_START_CON		0x8001
 #define I2C_FS_START_CON		0x1800
@@ -53,6 +56,11 @@
 #define I2C_RELIABILITY		0x0010
 #define I2C_DMAACK_ENABLE		0x0008
 
+#define I2C_SCP_CHANNEL_OFFSET		0x200
+#define I2C_SCP_AP_IRQ			BIT(1)
+#define I2C_SCP_FIFO_SIZE		16
+#define I2C_SCP_FIFO_LEVEL		GENMASK(4, 0)
+
 #define I2C_DMA_CON_TX			0x0000
 #define I2C_DMA_CON_RX			0x0001
 #define I2C_DMA_ASYNC_MODE		0x0004
@@ -148,6 +156,7 @@ enum I2C_REGS_OFFSET {
 	OFFSET_FIFO_THRESH,
 	OFFSET_FIFO_ADDR_CLR,
 	OFFSET_IO_CONFIG,
+	OFFSET_MCU_INTR,
 	OFFSET_RSV_DEBUG,
 	OFFSET_HS,
 	OFFSET_SOFTRESET,
@@ -245,6 +254,7 @@ static const u16 mt_i2c_regs_v3[] = {
 	[OFFSET_IO_CONFIG] = 0x34,
 	[OFFSET_FIFO_ADDR_CLR] = 0x38,
 	[OFFSET_SDA_TIMING] = 0x3c,
+	[OFFSET_MCU_INTR] = 0x40,
 	[OFFSET_TRANSFER_LEN_AUX] = 0x44,
 	[OFFSET_CLOCK_DIV] = 0x48,
 	[OFFSET_SOFTRESET] = 0x50,
@@ -269,6 +279,7 @@ struct mtk_i2c_compatible {
 	unsigned char dma_sync: 1;
 	unsigned char ltiming_adjust: 1;
 	unsigned char apdma_sync: 1;
+	bool scp_channel;
 	unsigned char max_dma_support;
 };
 
@@ -509,6 +520,24 @@ static const struct mtk_i2c_compatible mt8188_compat = {
 	.max_dma_support = 36,
 };
 
+static const struct i2c_adapter_quirks mt6983_scp_i2c_quirks = {
+	.flags = I2C_AQ_COMB_WRITE_THEN_READ | I2C_AQ_NO_ZERO_LEN,
+	.max_num_msgs = 1,
+	.max_read_len = I2C_SCP_FIFO_SIZE,
+	.max_write_len = I2C_SCP_FIFO_SIZE,
+	.max_comb_1st_msg_len = I2C_SCP_FIFO_SIZE,
+	.max_comb_2nd_msg_len = I2C_SCP_FIFO_SIZE,
+};
+
+static const struct mtk_i2c_compatible mt6983_scp_i2c_compat = {
+	.quirks = &mt6983_scp_i2c_quirks,
+	.regs = mt_i2c_regs_v3,
+	.aux_len_reg = 1,
+	.timing_adjust = 1,
+	.ltiming_adjust = 1,
+	.scp_channel = true,
+};
+
 static const struct mtk_i2c_compatible mt8192_compat = {
 	.quirks = &mt8183_i2c_quirks,
 	.regs = mt_i2c_regs_v2,
@@ -527,6 +556,7 @@ static const struct of_device_id mtk_i2c_of_match[] = {
 	{ .compatible = "mediatek,mt2712-i2c", .data = &mt2712_compat },
 	{ .compatible = "mediatek,mt6577-i2c", .data = &mt6577_compat },
 	{ .compatible = "mediatek,mt6589-i2c", .data = &mt6589_compat },
+	{ .compatible = "mediatek,mt6983-scp-i2c", .data = &mt6983_scp_i2c_compat },
 	{ .compatible = "mediatek,mt7622-i2c", .data = &mt7622_compat },
 	{ .compatible = "mediatek,mt7981-i2c", .data = &mt7981_compat },
 	{ .compatible = "mediatek,mt7986-i2c", .data = &mt7986_compat },
@@ -542,13 +572,17 @@ MODULE_DEVICE_TABLE(of, mtk_i2c_of_match);
 
 static u16 mtk_i2c_readw(struct mtk_i2c *i2c, enum I2C_REGS_OFFSET reg)
 {
-	return readw(i2c->base + i2c->dev_comp->regs[reg]);
+	unsigned int channel = i2c->dev_comp->scp_channel ? I2C_SCP_CHANNEL_OFFSET : 0;
+
+	return readw(i2c->base + channel + i2c->dev_comp->regs[reg]);
 }
 
 static void mtk_i2c_writew(struct mtk_i2c *i2c, u16 val,
 			   enum I2C_REGS_OFFSET reg)
 {
-	writew(val, i2c->base + i2c->dev_comp->regs[reg]);
+	unsigned int channel = i2c->dev_comp->scp_channel ? I2C_SCP_CHANNEL_OFFSET : 0;
+
+	writew(val, i2c->base + channel + i2c->dev_comp->regs[reg]);
 }
 
 static void mtk_i2c_init_hw(struct mtk_i2c *i2c)
@@ -561,7 +595,10 @@ static void mtk_i2c_init_hw(struct mtk_i2c *i2c)
 	intr_stat_reg = mtk_i2c_readw(i2c, OFFSET_INTR_STAT);
 	mtk_i2c_writew(i2c, intr_stat_reg, OFFSET_INTR_STAT);
 
-	if (i2c->dev_comp->apdma_sync) {
+	if (i2c->dev_comp->scp_channel) {
+		mtk_i2c_writew(i2c, I2C_SOFT_RST, OFFSET_SOFTRESET);
+		mtk_i2c_writew(i2c, I2C_SCP_AP_IRQ, OFFSET_MCU_INTR);
+	} else if (i2c->dev_comp->apdma_sync) {
 		writel(I2C_DMA_WARM_RST, i2c->pdmabase + OFFSET_RST);
 		udelay(10);
 		writel(I2C_DMA_CLR_FLAG, i2c->pdmabase + OFFSET_RST);
@@ -632,7 +669,9 @@ static void mtk_i2c_init_hw(struct mtk_i2c *i2c)
 		mtk_i2c_writew(i2c, I2C_CONTROL_WRAPPER, OFFSET_PATH_DIR);
 
 	control_reg = I2C_CONTROL_ACKERR_DET_EN |
-		      I2C_CONTROL_CLK_EXT_EN | I2C_CONTROL_DMA_EN;
+		      I2C_CONTROL_CLK_EXT_EN;
+	if (!i2c->dev_comp->scp_channel)
+		control_reg |= I2C_CONTROL_DMA_EN;
 	if (i2c->dev_comp->dma_sync)
 		control_reg |= I2C_CONTROL_DMAACK_EN | I2C_CONTROL_ASYNC_MODE;
 
@@ -993,6 +1032,80 @@ static void i2c_dump_register(struct mtk_i2c *i2c)
 		readl(i2c->pdmabase + OFFSET_RX_4G_MODE));
 }
 
+static int mtk_i2c_scp_transfer(struct mtk_i2c *i2c, struct i2c_msg *msgs)
+{
+	const u16 mask = I2C_HS_NACKERR | I2C_ACKERR |
+			 I2C_ARB_LOST | I2C_TRANSAC_COMP;
+	struct i2c_msg *rx = NULL;
+	void __iomem *channel = i2c->base + I2C_SCP_CHANNEL_OFFSET;
+	u16 control = I2C_CONTROL_ACKERR_DET_EN | I2C_CONTROL_CLK_EXT_EN;
+	u16 transactions = 1;
+	u16 value, start;
+	int byte, ret;
+
+	if (i2c->op == I2C_MASTER_RD) {
+		rx = msgs;
+	} else if (i2c->op == I2C_MASTER_WRRD) {
+		rx = msgs + 1;
+		control |= I2C_CONTROL_DIR_CHANGE | I2C_CONTROL_RS;
+		transactions = I2C_WRRD_TRANAC_VALUE;
+		mtk_i2c_writew(i2c, rx->len, OFFSET_TRANSFER_LEN_AUX);
+	}
+
+	i2c->irq_stat = 0;
+	reinit_completion(&i2c->msg_complete);
+	mtk_i2c_writew(i2c, control, OFFSET_CONTROL);
+	mtk_i2c_writew(i2c, i2c_8bit_addr_from_msg(msgs), OFFSET_SLAVE_ADDR);
+	mtk_i2c_writew(i2c, mask, OFFSET_INTR_STAT);
+	mtk_i2c_writew(i2c, I2C_FIFO_ADDR_CLR_MCH | I2C_FIFO_ADDR_CLR,
+		       OFFSET_FIFO_ADDR_CLR);
+	mtk_i2c_writew(i2c, msgs->len, OFFSET_TRANSFER_LEN);
+	mtk_i2c_writew(i2c, transactions, OFFSET_TRANSAC_LEN);
+
+	if (rx != msgs) {
+		for (byte = 0; byte < msgs->len; byte++)
+			writeb(msgs->buf[byte], channel + i2c->dev_comp->regs[OFFSET_DATA_PORT]);
+		ret = readw_poll_timeout(channel + i2c->dev_comp->regs[OFFSET_FIFO_STAT],
+					 value, (value & I2C_SCP_FIFO_LEVEL) == msgs->len,
+					 1, 40);
+		if (ret) {
+			dev_err_ratelimited(i2c->dev, "SCP I2C transmit FIFO did not fill\n");
+			mtk_i2c_init_hw(i2c);
+			return ret;
+		}
+	}
+
+	mtk_i2c_writew(i2c, mask, OFFSET_INTR_MASK);
+	mtk_i2c_writew(i2c, I2C_TRANSAC_START, OFFSET_START);
+	ret = wait_for_completion_timeout(&i2c->msg_complete, i2c->adap.timeout);
+	mtk_i2c_writew(i2c, 0, OFFSET_INTR_MASK);
+
+	if (!ret) {
+		start = mtk_i2c_readw(i2c, OFFSET_START);
+		writew(I2C_FSM_RST | I2C_SOFT_RST,
+		       i2c->base + i2c->dev_comp->regs[OFFSET_SOFTRESET]);
+		mtk_i2c_init_hw(i2c);
+		if (start & I2C_RESUME_ARBIT)
+			writew(I2C_RESUME_ARBIT, i2c->base + i2c->dev_comp->regs[OFFSET_START]);
+		dev_dbg(i2c->dev, "SCP I2C address %#x timed out\n", msgs->addr);
+		return -ETIMEDOUT;
+	}
+
+	if (i2c->irq_stat & I2C_ARB_LOST)
+		return -EAGAIN;
+	if (i2c->irq_stat & (I2C_HS_NACKERR | I2C_ACKERR)) {
+		mtk_i2c_init_hw(i2c);
+		writew(I2C_RESUME_ARBIT, i2c->base + i2c->dev_comp->regs[OFFSET_START]);
+		return -ENXIO;
+	}
+
+	if (rx)
+		for (byte = 0; byte < rx->len; byte++)
+			rx->buf[byte] = readb(channel + i2c->dev_comp->regs[OFFSET_DATA_PORT]);
+
+	return 0;
+}
+
 static int mtk_i2c_do_transfer(struct mtk_i2c *i2c, struct i2c_msg *msgs,
 			       int num, int left_num)
 {
@@ -1293,8 +1406,10 @@ static int mtk_i2c_transfer(struct i2c_adapter *adap,
 			left_num--;
 		}
 
-		/* always use DMA mode. */
-		ret = mtk_i2c_do_transfer(i2c, msgs, num, left_num);
+		if (i2c->dev_comp->scp_channel)
+			ret = mtk_i2c_scp_transfer(i2c, msgs);
+		else
+			ret = mtk_i2c_do_transfer(i2c, msgs, num, left_num);
 		if (ret < 0)
 			goto err_exit;
 
@@ -1337,7 +1452,8 @@ static irqreturn_t mtk_i2c_irq(int irqno, void *dev_id)
 		mtk_i2c_writew(i2c, I2C_RS_MUL_CNFG | I2C_RS_MUL_TRIG |
 				    I2C_TRANSAC_START, OFFSET_START);
 	} else {
-		if (i2c->irq_stat & (I2C_TRANSAC_COMP | restart_flag))
+		if ((i2c->irq_stat & (I2C_TRANSAC_COMP | restart_flag)) ||
+		    (i2c->dev_comp->scp_channel && (i2c->irq_stat & I2C_ARB_LOST)))
 			complete(&i2c->msg_complete);
 	}
 
@@ -1396,9 +1512,12 @@ static int mtk_i2c_probe(struct platform_device *pdev)
 	if (IS_ERR(i2c->base))
 		return PTR_ERR(i2c->base);
 
-	i2c->pdmabase = devm_platform_get_and_ioremap_resource(pdev, 1, NULL);
-	if (IS_ERR(i2c->pdmabase))
-		return PTR_ERR(i2c->pdmabase);
+	i2c->dev_comp = of_device_get_match_data(&pdev->dev);
+	if (!i2c->dev_comp->scp_channel) {
+		i2c->pdmabase = devm_platform_get_and_ioremap_resource(pdev, 1, NULL);
+		if (IS_ERR(i2c->pdmabase))
+			return PTR_ERR(i2c->pdmabase);
+	}
 
 	irq = platform_get_irq(pdev, 0);
 	if (irq < 0)
@@ -1406,14 +1525,13 @@ static int mtk_i2c_probe(struct platform_device *pdev)
 
 	init_completion(&i2c->msg_complete);
 
-	i2c->dev_comp = of_device_get_match_data(&pdev->dev);
 	i2c->adap.dev.of_node = pdev->dev.of_node;
 	i2c->dev = &pdev->dev;
 	i2c->adap.dev.parent = &pdev->dev;
 	i2c->adap.owner = THIS_MODULE;
 	i2c->adap.algo = &mtk_i2c_algorithm;
 	i2c->adap.quirks = i2c->dev_comp->quirks;
-	i2c->adap.timeout = 2 * HZ;
+	i2c->adap.timeout = i2c->dev_comp->scp_channel ? msecs_to_jiffies(50) : 2 * HZ;
 	i2c->adap.retries = 1;
 	i2c->adap.bus_regulator = devm_regulator_get_optional(&pdev->dev, "vbus");
 	if (IS_ERR(i2c->adap.bus_regulator)) {

-- 
2.56.1

