From: Felix Marti <felixmarti@microsoft.com>
Date: Sat, 12 Dec 2026 10:33:19 +0100
Subject: [PATCH 2/2] i2c: aspeed: unregister adapter and free IRQ before
 asserting reset
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-i2c-aspeed-v1-2-eb797754ee51@microsoft.com>
References: <20261212-i2c-aspeed-v1-0-eb797754ee51@microsoft.com>
In-Reply-To: <20261212-i2c-aspeed-v1-0-eb797754ee51@microsoft.com>
To: Ryan Chen <ryan_chen@aspeedtech.com>, 
 Benjamin Herrenschmidt <benh@kernel.crashing.org>, 
 Joel Stanley <joel@jms.id.au>, Andi Shyti <andi.shyti@kernel.org>, 
 Andrew Jeffery <andrew@codeconstruct.com.au>, 
 Billy Tsai <billy_tsai@aspeedtech.com>
Cc: Brendan Higgins <brendan.higgins@linux.dev>, 
 Tommy Huang <tommy_huang@aspeedtech.com>, linux-i2c@vger.kernel.org, 
 openbmc@lists.ozlabs.org, linux-arm-kernel@lists.infradead.org, 
 linux-aspeed@lists.ozlabs.org, linux-kernel@vger.kernel.org, 
 Felix Marti <felixmarti@microsoft.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797068000; l=5436;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=ozQvJLKXe4RCoeavNa5s9lbwps1YylOfhiOok3TS7wI=;
 b=2WaWHDpQef40/61u/e6t28gU4+qbq2+TTcwO/vUpKZpKGIIyPQoAKi0/g7P8Jf+7d9nPG3kiy
 VrF3+bv58Q1CwLP6UQm1fGbs7VtojddBtzMB8PzCGVTVNC1AnG2RG7G
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aspeed_i2c_remove_bus() asserts bus->rst before calling
i2c_del_adapter(&bus->adap) and relies on devm_request_irq() teardown
after .remove() returns. Upper-layer client .remove() callbacks invoked
inside i2c_del_adapter() or a late interrupt can therefore access MMIO
registers while the controller is held in reset. In addition, bus->rst
is acquired via devm_reset_control_get_shared(), so probe failure after
aspeed_i2c_init() leaves FUN_CTRL_REG and INTR_CTRL_REG enabled when
sibling buses keep the shared reset deasserted.

Unregister the adapter before disabling the controller, ack any latched
interrupt status, synchronize and free the IRQ via explicit
request_irq()/free_irq() before asserting bus->rst, check
reset_control_deassert() and irq_of_parse_and_map() errors in probe, and
quiesce FUN_CTRL_REG / INTR_CTRL_REG / INTR_STS_REG before asserting
bus->rst on probe failure.

Discovered by an AI code review agent and drafted with assistance from
GitHub Copilot (Claude Opus 5.5) while auditing Aspeed I2C bus teardown;
the unbind-under-reset race was not triggered directly, and the patch
was compile-tested (W=1) on i2c/i2c-fixes and regression-tested across
repeated sysfs unbind/bind cycles on 1e78a080.i2c under 2-SMP
qemu-system-arm (-M ast2600-evb, CONFIG_PROVE_LOCKING=y; no physical
AST2400/AST2500/AST2600 silicon attached).

Fixes: f327c686d3ba ("i2c: aspeed: added driver for Aspeed I2C")
Fixes: edd20e95bca4 ("i2c: aspeed: Deassert reset in probe")
Cc: stable@vger.kernel.org
Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
 drivers/i2c/busses/i2c-aspeed.c | 61 +++++++++++++++++++++++++++++++++--------
 1 file changed, 50 insertions(+), 11 deletions(-)

diff --git a/drivers/i2c/busses/i2c-aspeed.c b/drivers/i2c/busses/i2c-aspeed.c
index 22732409c658..e03b806bc234 100644
--- a/drivers/i2c/busses/i2c-aspeed.c
+++ b/drivers/i2c/busses/i2c-aspeed.c
@@ -142,6 +142,7 @@ struct aspeed_i2c_bus {
 	struct i2c_adapter		adap;
 	struct device			*dev;
 	void __iomem			*base;
+	int				irq;
 	struct reset_control		*rst;
 	/* Synchronizes I/O mem access to base. */
 	spinlock_t			lock;
@@ -1020,11 +1021,20 @@ static const struct of_device_id aspeed_i2c_bus_of_table[] = {
 };
 MODULE_DEVICE_TABLE(of, aspeed_i2c_bus_of_table);
 
+static void aspeed_i2c_quiesce_hw(struct aspeed_i2c_bus *bus)
+{
+	writel(0, bus->base + ASPEED_I2C_FUN_CTRL_REG);
+	writel(0, bus->base + ASPEED_I2C_INTR_CTRL_REG);
+	writel(0xffffffff, bus->base + ASPEED_I2C_INTR_STS_REG);
+	readl(bus->base + ASPEED_I2C_INTR_STS_REG);
+}
+
 static int aspeed_i2c_probe_bus(struct platform_device *pdev)
 {
 	const struct of_device_id *match;
 	struct aspeed_i2c_bus *bus;
 	struct clk *parent_clk;
+	unsigned long flags;
 	int irq, ret;
 
 	bus = devm_kzalloc_obj(&pdev->dev, *bus);
@@ -1048,7 +1058,9 @@ static int aspeed_i2c_probe_bus(struct platform_device *pdev)
 			"missing or invalid reset controller device tree entry\n");
 		return PTR_ERR(bus->rst);
 	}
-	reset_control_deassert(bus->rst);
+	ret = reset_control_deassert(bus->rst);
+	if (ret)
+		return ret;
 
 	ret = of_property_read_u32(pdev->dev.of_node,
 				   "bus-frequency", &bus->bus_frequency);
@@ -1087,17 +1099,23 @@ static int aspeed_i2c_probe_bus(struct platform_device *pdev)
 	 */
 	ret = aspeed_i2c_init(bus, pdev);
 	if (ret < 0)
-		return ret;
+		goto err_assert_reset;
 
 	irq = irq_of_parse_and_map(pdev->dev.of_node, 0);
-	ret = devm_request_irq(&pdev->dev, irq, aspeed_i2c_bus_irq,
-			       0, dev_name(&pdev->dev), bus);
+	if (!irq) {
+		ret = -EINVAL;
+		goto err_quiesce_hw;
+	}
+	bus->irq = irq;
+
+	ret = request_irq(irq, aspeed_i2c_bus_irq, 0, dev_name(&pdev->dev),
+			  bus);
 	if (ret < 0)
-		return ret;
+		goto err_quiesce_hw;
 
 	ret = i2c_add_adapter(&bus->adap);
 	if (ret < 0)
-		return ret;
+		goto err_free_irq;
 
 	platform_set_drvdata(pdev, bus);
 
@@ -1105,6 +1123,19 @@ static int aspeed_i2c_probe_bus(struct platform_device *pdev)
 		 bus->adap.nr, irq);
 
 	return 0;
+
+err_free_irq:
+	spin_lock_irqsave(&bus->lock, flags);
+	aspeed_i2c_quiesce_hw(bus);
+	spin_unlock_irqrestore(&bus->lock, flags);
+	free_irq(bus->irq, bus);
+	goto err_assert_reset;
+
+err_quiesce_hw:
+	aspeed_i2c_quiesce_hw(bus);
+err_assert_reset:
+	reset_control_assert(bus->rst);
+	return ret;
 }
 
 static void aspeed_i2c_remove_bus(struct platform_device *pdev)
@@ -1112,17 +1143,25 @@ static void aspeed_i2c_remove_bus(struct platform_device *pdev)
 	struct aspeed_i2c_bus *bus = platform_get_drvdata(pdev);
 	unsigned long flags;
 
+	i2c_del_adapter(&bus->adap);
+
 	spin_lock_irqsave(&bus->lock, flags);
 
-	/* Disable everything. */
-	writel(0, bus->base + ASPEED_I2C_FUN_CTRL_REG);
-	writel(0, bus->base + ASPEED_I2C_INTR_CTRL_REG);
+	/* Disable everything and clear any latched interrupt status. */
+	aspeed_i2c_quiesce_hw(bus);
+	bus->msgs = NULL;
+	bus->msgs_index = 0;
+	bus->msgs_count = 0;
+	bus->master_state = ASPEED_I2C_MASTER_INACTIVE;
+#if IS_ENABLED(CONFIG_I2C_SLAVE)
+	bus->slave_state = ASPEED_I2C_SLAVE_INACTIVE;
+#endif
 
 	spin_unlock_irqrestore(&bus->lock, flags);
 
-	reset_control_assert(bus->rst);
+	free_irq(bus->irq, bus);
 
-	i2c_del_adapter(&bus->adap);
+	reset_control_assert(bus->rst);
 }
 
 static struct platform_driver aspeed_i2c_bus_driver = {

-- 
Git-157)

