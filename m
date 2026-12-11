From: Fil Dunsky <filipp.dunsky@gmail.com>
Date: Fri, 11 Dec 2026 17:35:11 +0300
Subject: [PATCH net-next v9 2/3] net: mdio: Add Cortina CS7542 bus
 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-cs7542-mdio-v9-2-a51569316896@gmail.com>
References: <20261211-b4-cs7542-mdio-v9-0-a51569316896@gmail.com>
In-Reply-To: <20261211-b4-cs7542-mdio-v9-0-a51569316896@gmail.com>
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andrew Lunn <andrew@lunn.ch>, 
 Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, Andrew Lunn <andrew+netdev@lunn.ch>
Cc: Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796999710; l=9299;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=xRjYF7m/LqFMjnA2/9wnx2mHYQk2M2SFm+XuxKYi3iA=;
 b=0mJLjLpTG9exGmoZmbinlxyrtvVE6kKzEdOqDlF0YWjsRut3pjqWS/YDnYhUizBtuesX6bkuk
 UH4uJnWuihhCMYhPi+dF+gCLxubVgW0g8YQWdlSbU0YpsAaUm7iIhSo
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Register a Clause 22 MDIO bus clocked from APB. Set MDC from
clock-frequency when supplied and retain a nonzero divider from
firmware otherwise. Scale the poll timeout for slow MDC rates.
Read the result before acknowledging DONE. Use one bounded poll per
transaction and return any timeout to the caller.

Require firmware to leave the controller in manual mode. On Almond+
switching from active auto-poll stalled subsequent manual transfers,
including after the slot maps were disabled.

Serialize system sleep and transfers with the MDIO bus lock. Reject
access while suspended. On resume restore the divider if the
controller retained manual mode. If manual mode was lost, report the
error and keep the bus unavailable.

Link: https://lore.kernel.org/all/09627779-b27f-40e1-b93a-6092d267e3ab@lunn.ch/
Link: https://lore.kernel.org/all/sashiko-outbox-261883@kernel.org/

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
 drivers/net/mdio/Kconfig       |  12 +++
 drivers/net/mdio/Makefile      |   1 +
 drivers/net/mdio/mdio-cs75xx.c | 221 +++++++++++++++++++++++++++++++++++++++++
 3 files changed, 234 insertions(+)

diff --git a/drivers/net/mdio/Kconfig b/drivers/net/mdio/Kconfig
index 6f272fae4bb5..3fd35d6be760 100644
--- a/drivers/net/mdio/Kconfig
+++ b/drivers/net/mdio/Kconfig
@@ -87,6 +87,18 @@ config MDIO_BCM_UNIMAC
 config MDIO_CAVIUM
 	tristate
 
+config MDIO_CS75XX
+	tristate "Cortina Systems CS7542 MDIO controller"
+	depends on OF_MDIO && HAS_IOMEM
+	help
+	  Support Clause 22 PHY register access through the CS7542 MDIO
+	  controller, retaining the prescaler configured by platform firmware.
+	  Transactions use bounded polling.
+	  Device Tree describes the PHYs sharing this management bus.
+
+	  To compile this driver as a module, choose M here: the module
+	  will be called mdio-cs75xx.
+
 config MDIO_GPIO
 	tristate "GPIO lib-based bitbanged MDIO buses"
 	depends on MDIO_BITBANG
diff --git a/drivers/net/mdio/Makefile b/drivers/net/mdio/Makefile
index e02c66a02545..3680c781c806 100644
--- a/drivers/net/mdio/Makefile
+++ b/drivers/net/mdio/Makefile
@@ -11,6 +11,7 @@ obj-$(CONFIG_MDIO_BCM_IPROC)		+= mdio-bcm-iproc.o
 obj-$(CONFIG_MDIO_BCM_UNIMAC)		+= mdio-bcm-unimac.o
 obj-$(CONFIG_MDIO_BITBANG)		+= mdio-bitbang.o
 obj-$(CONFIG_MDIO_CAVIUM)		+= mdio-cavium.o
+obj-$(CONFIG_MDIO_CS75XX)		+= mdio-cs75xx.o
 obj-$(CONFIG_MDIO_GPIO)			+= mdio-gpio.o
 obj-$(CONFIG_MDIO_I2C)			+= mdio-i2c.o
 obj-$(CONFIG_MDIO_IPQ4019)		+= mdio-ipq4019.o
diff --git a/drivers/net/mdio/mdio-cs75xx.c b/drivers/net/mdio/mdio-cs75xx.c
new file mode 100644
index 000000000000..3865b42a59d1
--- /dev/null
+++ b/drivers/net/mdio/mdio-cs75xx.c
@@ -0,0 +1,221 @@
+// SPDX-License-Identifier: GPL-2.0
+#include <linux/bitfield.h>
+#include <linux/bits.h>
+#include <linux/clk.h>
+#include <linux/delay.h>
+#include <linux/io.h>
+#include <linux/iopoll.h>
+#include <linux/math64.h>
+#include <linux/module.h>
+#include <linux/of.h>
+#include <linux/of_mdio.h>
+#include <linux/phy.h>
+#include <linux/platform_device.h>
+#include <linux/pm.h>
+#include <linux/property.h>
+
+#define PER_MDIO_CFG			0x00
+#define   MDIO_CFG_MANUAL		BIT(0)
+#define   MDIO_CFG_DIVIDER		GENMASK(31, 16)
+#define PER_MDIO_ADDR			0x04
+#define   MDIO_ADDR_PHY			GENMASK(4, 0)
+#define   MDIO_ADDR_REG			GENMASK(12, 8)
+#define   MDIO_ADDR_READ		BIT(15)
+#define PER_MDIO_WRDATA			0x08
+#define PER_MDIO_RDDATA			0x0c
+#define PER_MDIO_CTRL			0x10
+#define   MDIO_CTRL_DONE		BIT(0)
+#define   MDIO_CTRL_START		BIT(7)
+
+#define CS75XX_MDIO_POLL_US		20
+#define CS75XX_MDIO_TIMEOUT_US		10000
+#define CS75XX_MDIO_DEFAULT_HZ		2500000
+#define CS75XX_MDIO_FRAME_CYCLES		80
+
+struct cs75xx_mdio {
+	void __iomem *base;
+	unsigned long apb_rate;
+	unsigned int timeout_us;
+	u16 divider;
+	bool suspended;
+};
+
+static u64 cs75xx_mdio_frame_us(struct cs75xx_mdio *priv, u32 divider)
+{
+	/* Allow for frame overhead in addition to the 64 Clause 22 bits. */
+	return DIV64_U64_ROUND_UP(2ULL * divider * CS75XX_MDIO_FRAME_CYCLES *
+				  USEC_PER_SEC, priv->apb_rate);
+}
+
+static int cs75xx_mdio_configure(struct cs75xx_mdio *priv)
+{
+	u32 cfg = readl(priv->base + PER_MDIO_CFG);
+	u32 previous = FIELD_GET(MDIO_CFG_DIVIDER, cfg);
+
+	/* Switching from active automatic polling can stall the engine. */
+	if (!(cfg & MDIO_CFG_MANUAL))
+		return -EOPNOTSUPP;
+
+	/* Finish any outstanding manual frame at its original MDC rate. */
+	fsleep(cs75xx_mdio_frame_us(priv, previous ?: U16_MAX + 1U));
+	cfg &= ~MDIO_CFG_DIVIDER;
+	cfg |= FIELD_PREP(MDIO_CFG_DIVIDER, priv->divider);
+	writel(cfg, priv->base + PER_MDIO_CFG);
+	writel(MDIO_CTRL_DONE, priv->base + PER_MDIO_CTRL);
+	return 0;
+}
+
+static int cs75xx_mdio_wait(struct cs75xx_mdio *priv)
+{
+	u32 val;
+
+	return readl_poll_timeout(priv->base + PER_MDIO_CTRL, val,
+				  val & MDIO_CTRL_DONE, CS75XX_MDIO_POLL_US,
+				  priv->timeout_us);
+}
+
+static int cs75xx_mdio_xfer(struct mii_bus *bus, u32 addr, u16 data)
+{
+	struct cs75xx_mdio *priv = bus->priv;
+	int ret;
+
+	if (priv->suspended)
+		return -EHOSTDOWN;
+
+	writel(MDIO_CTRL_DONE, priv->base + PER_MDIO_CTRL);
+	writel(addr, priv->base + PER_MDIO_ADDR);
+	if (!(addr & MDIO_ADDR_READ))
+		writel(data, priv->base + PER_MDIO_WRDATA);
+	writel(MDIO_CTRL_START, priv->base + PER_MDIO_CTRL);
+
+	ret = cs75xx_mdio_wait(priv);
+	if (ret)
+		return ret;
+
+	if (addr & MDIO_ADDR_READ)
+		ret = readl(priv->base + PER_MDIO_RDDATA) & 0xffff;
+	writel(MDIO_CTRL_DONE, priv->base + PER_MDIO_CTRL);
+
+	return ret;
+}
+
+static int cs75xx_mdio_read(struct mii_bus *bus, int phy, int reg)
+{
+	return cs75xx_mdio_xfer(bus, MDIO_ADDR_READ |
+			       FIELD_PREP(MDIO_ADDR_REG, reg) |
+			       FIELD_PREP(MDIO_ADDR_PHY, phy), 0);
+}
+
+static int cs75xx_mdio_write(struct mii_bus *bus, int phy, int reg, u16 val)
+{
+	return cs75xx_mdio_xfer(bus, FIELD_PREP(MDIO_ADDR_REG, reg) |
+			       FIELD_PREP(MDIO_ADDR_PHY, phy), val);
+}
+
+static int cs75xx_mdio_probe(struct platform_device *pdev)
+{
+	struct device *dev = &pdev->dev;
+	struct cs75xx_mdio *priv;
+	struct mii_bus *bus;
+	struct clk *clk;
+	u64 divider;
+	u32 freq;
+	int ret;
+
+	bus = devm_mdiobus_alloc_size(dev, sizeof(*priv));
+	if (!bus)
+		return -ENOMEM;
+
+	priv = bus->priv;
+	priv->base = devm_platform_ioremap_resource(pdev, 0);
+	if (IS_ERR(priv->base))
+		return PTR_ERR(priv->base);
+
+	clk = devm_clk_get_enabled(dev, NULL);
+	if (IS_ERR(clk))
+		return dev_err_probe(dev, PTR_ERR(clk),
+				     "failed to enable APB clock\n");
+
+	priv->apb_rate = clk_get_rate(clk);
+	if (!priv->apb_rate ||
+	    cs75xx_mdio_frame_us(priv, U16_MAX + 1U) > UINT_MAX / 2)
+		return dev_err_probe(dev, -EINVAL, "invalid APB clock rate\n");
+
+	divider = FIELD_GET(MDIO_CFG_DIVIDER, readl(priv->base + PER_MDIO_CFG));
+	if (device_property_present(dev, "clock-frequency")) {
+		ret = device_property_read_u32(dev, "clock-frequency", &freq);
+		if (ret || !freq)
+			return dev_err_probe(dev, -EINVAL, "invalid MDC clock rate\n");
+		divider = DIV64_U64_ROUND_UP(priv->apb_rate, 2ULL * freq);
+	} else if (!divider) {
+		divider = DIV64_U64_ROUND_UP(priv->apb_rate,
+					     2 * CS75XX_MDIO_DEFAULT_HZ);
+	}
+	if (divider > U16_MAX)
+		return dev_err_probe(dev, -ERANGE, "MDC clock rate too low\n");
+
+	priv->divider = divider;
+	priv->timeout_us = max_t(u64, CS75XX_MDIO_TIMEOUT_US,
+				 2 * cs75xx_mdio_frame_us(priv, divider));
+	ret = cs75xx_mdio_configure(priv);
+	if (ret)
+		return dev_err_probe(dev, ret, "firmware left automatic MDIO polling active\n");
+	platform_set_drvdata(pdev, bus);
+
+	bus->name = "cs75xx-mdio";
+	bus->read = cs75xx_mdio_read;
+	bus->write = cs75xx_mdio_write;
+	bus->parent = dev;
+	snprintf(bus->id, MII_BUS_ID_SIZE, "%s", dev_name(dev));
+
+	return devm_of_mdiobus_register(dev, bus, dev->of_node);
+}
+
+static int cs75xx_mdio_suspend(struct device *dev)
+{
+	struct mii_bus *bus = dev_get_drvdata(dev);
+	struct cs75xx_mdio *priv = bus->priv;
+
+	guard(mutex)(&bus->mdio_lock);
+	priv->suspended = true;
+	return 0;
+}
+
+static int cs75xx_mdio_resume(struct device *dev)
+{
+	struct mii_bus *bus = dev_get_drvdata(dev);
+	struct cs75xx_mdio *priv = bus->priv;
+	int ret;
+
+	guard(mutex)(&bus->mdio_lock);
+	ret = cs75xx_mdio_configure(priv);
+	if (ret) {
+		dev_err(dev, "manual MDIO mode was lost during sleep\n");
+		return ret;
+	}
+
+	priv->suspended = false;
+	return 0;
+}
+
+static DEFINE_SIMPLE_DEV_PM_OPS(cs75xx_mdio_pm_ops, cs75xx_mdio_suspend,
+				cs75xx_mdio_resume);
+
+static const struct of_device_id cs75xx_mdio_of_match[] = {
+	{ .compatible = "cortina,cs7542-mdio" },
+	{ }
+};
+MODULE_DEVICE_TABLE(of, cs75xx_mdio_of_match);
+
+static struct platform_driver cs75xx_mdio_driver = {
+	.probe = cs75xx_mdio_probe,
+	.driver = {
+		.name = "cs75xx-mdio",
+		.of_match_table = cs75xx_mdio_of_match,
+		.pm = pm_sleep_ptr(&cs75xx_mdio_pm_ops),
+	},
+};
+module_platform_driver(cs75xx_mdio_driver);
+
+MODULE_DESCRIPTION("Cortina CS75xx MDIO bus driver");
+MODULE_LICENSE("GPL");

-- 
2.53.0

