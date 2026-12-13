From: Gleb Pesin <dormancygrace@gmail.com>
Date: Sun, 13 Dec 2026 23:44:50 +0000
Subject: [PATCH RFC net-next v5 1/8] net: phy: add a driver for the MT7620
 embedded PHYs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-mt7620-dsa-rfc-draft-20261208-v5-1-04f79bebed10@gmail.com>
References: <20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com>
In-Reply-To: <20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com>
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Daniel Golle <daniel@makrotopia.org>, Qingfang Deng <dqfext@gmail.com>, 
 SkyLake Huang <SkyLake.Huang@mediatek.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Vladimir Oltean <olteanv@gmail.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>, 
 "Chester A. Unal" <chester.a.unal@arinc9.com>, Felix Fietkau <nbd@nbd.name>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 Landen Chao <Landen.Chao@mediatek.com>, Sean Wang <sean.wang@mediatek.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 devicetree@vger.kernel.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205491; l=7964;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=RqvgC1+wGCZteWxSFJAHUJ9JCK9eb+xmLwT2QTtprzQ=;
 b=/8GiXCn2kNXdk+vseG1JzuNs/IJxsw8PQGNufK44Qf25zGIcL9eaEvC7ERpH5GPvO/SLYRw0H
 Ajwr277Hq+uCD0wGWeu+gVAV5N9w7IerXBKlnMV9en1AITW963LOu5n
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The five Fast Ethernet PHYs embedded in MT7620 need a set of analog
tuning values that depends on the SoC package, written partly to global
registers behind PHY address 1 and partly to each PHY.

Serialize package tuning with the package lock and mark it complete
only after successful programming. A later initialization can retry
after an MDIO error. Hold the bus lock across page selection, tuning
and restoration. Use phylib paged accessors for the per-port settings
and identify the package from the SoC information.

The tuning values come from the Ralink initialisation sequence used by
OpenWrt's gsw_mt7620.c (John Crispin, Felix Fietkau and Michael Lee).

The ID matches the PHYs observed on an MT7620A ECO 6; other revisions
have not been verified.

OpenAI Codex (GPT-6) assisted with the implementation, tests and
changelog in response to Sashiko review.

Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 MAINTAINERS                            |   1 +
 drivers/net/phy/mediatek/Kconfig       |  10 ++
 drivers/net/phy/mediatek/Makefile      |   1 +
 drivers/net/phy/mediatek/mt7620-ephy.c | 173 +++++++++++++++++++++++++++++++++
 4 files changed, 185 insertions(+)

diff --git a/MAINTAINERS b/MAINTAINERS
index c2ea536541a3..1ac12680208d 100644
--- a/MAINTAINERS
+++ b/MAINTAINERS
@@ -17054,6 +17054,7 @@ M:	Qingfang Deng <dqfext@gmail.com>
 M:	SkyLake Huang <SkyLake.Huang@mediatek.com>
 L:	netdev@vger.kernel.org
 S:	Maintained
+F:	drivers/net/phy/mediatek/mt7620-ephy.c
 F:	drivers/net/phy/mediatek/mtk-2p5ge.c
 F:	drivers/net/phy/mediatek/mtk-ge-soc.c
 F:	drivers/net/phy/mediatek/mtk-phy-lib.c
diff --git a/drivers/net/phy/mediatek/Kconfig b/drivers/net/phy/mediatek/Kconfig
index 3b9cf82c0cb2..5bec73ec6491 100644
--- a/drivers/net/phy/mediatek/Kconfig
+++ b/drivers/net/phy/mediatek/Kconfig
@@ -21,6 +21,16 @@ config MEDIATEK_GE_PHY
 	  common operations with MediaTek SoC built-in Gigabit
 	  Ethernet PHYs.
 
+config MT7620_EPHY
+	tristate "MediaTek MT7620 Fast Ethernet PHYs"
+	depends on SOC_MT7620 || COMPILE_TEST
+	select PHY_PACKAGE
+	help
+	  Support for the five integrated Fast Ethernet PHYs in MT7620.
+	  The driver configures shared analog registers and per-port tuning,
+	  selected by the SoC package reported by the MT7620 SoC information
+	  driver.
+
 config MEDIATEK_FE_SOC_PHY
 	tristate "MediaTek SoC Fast Ethernet PHYs"
 	depends on SOC_MT7620 || COMPILE_TEST
diff --git a/drivers/net/phy/mediatek/Makefile b/drivers/net/phy/mediatek/Makefile
index 6f9cacf7f906..4980f085ab9c 100644
--- a/drivers/net/phy/mediatek/Makefile
+++ b/drivers/net/phy/mediatek/Makefile
@@ -3,4 +3,5 @@ obj-$(CONFIG_MEDIATEK_2P5GE_PHY)	+= mtk-2p5ge.o
 obj-$(CONFIG_MEDIATEK_FE_SOC_PHY)	+= mtk-fe-soc.o
 obj-$(CONFIG_MEDIATEK_GE_PHY)		+= mtk-ge.o
 obj-$(CONFIG_MEDIATEK_GE_SOC_PHY)	+= mtk-ge-soc.o
+obj-$(CONFIG_MT7620_EPHY)		+= mt7620-ephy.o
 obj-$(CONFIG_MTK_NET_PHYLIB)		+= mtk-phy-lib.o
diff --git a/drivers/net/phy/mediatek/mt7620-ephy.c b/drivers/net/phy/mediatek/mt7620-ephy.c
new file mode 100644
index 000000000000..bc1e84ad0bed
--- /dev/null
+++ b/drivers/net/phy/mediatek/mt7620-ephy.c
@@ -0,0 +1,173 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * MediaTek MT7620 integrated Fast Ethernet PHYs.
+ * Tuning values from the Ralink initialization sequence used by OpenWrt
+ * gsw_mt7620.c (John Crispin, Felix Fietkau and Michael Lee).
+ */
+#include <linux/module.h>
+#include <linux/phy.h>
+#include <linux/sys_soc.h>
+
+#include "../phylib.h"
+
+#define MT7620_PHY_ID		0x03a29400
+#define MT7620_PHY_PAGE		0x1f
+
+struct mt7620_ephy_shared {
+	bool bga;
+	bool init_done;
+};
+
+static const struct {
+	u16 page;
+	u8 reg;
+	u16 bga;
+	u16 qfn;
+} mt7620_ephy_tuning[] = {
+	{ 0x4000, 17, 0x7444, 0x7444 },
+	{ 0x4000, 19, 0x0114, 0x0117 },
+	{ 0x4000, 22, 0x10cf, 0x10cf },
+	{ 0x4000, 25, 0x6212, 0x6212 },
+	{ 0x4000, 26, 0x0777, 0x0777 },
+	{ 0x4000, 29, 0x4000, 0x4000 },
+	{ 0x4000, 28, 0xc077, 0xc077 },
+	{ 0x4000, 24, 0x0000, 0x0000 },
+	{ 0x3000, 17, 0x4838, 0x4838 },
+	{ 0x2000, 21, 0x0515, 0x0517 },
+	{ 0x2000, 22, 0x0053, 0x0fd2 },
+	{ 0x2000, 23, 0x00bf, 0x00bf },
+	{ 0x2000, 24, 0x0aaf, 0x0aab },
+	{ 0x2000, 25, 0x0fad, 0x00ae },
+	{ 0x2000, 26, 0x0fc1, 0x0fff },
+	{ 0x1000, 17, 0xe7f8, 0xe7f8 },
+};
+
+static const u16 mt7620_ephy_local[] = {
+	0x1111, 0x1010, 0x1515, 0x0f0f, 0x1313,
+};
+
+static int mt7620_ephy_read_page(struct phy_device *phydev)
+{
+	return __phy_read(phydev, MT7620_PHY_PAGE);
+}
+
+static int mt7620_ephy_write_page(struct phy_device *phydev, int page)
+{
+	return __phy_write(phydev, MT7620_PHY_PAGE, page);
+}
+
+static int mt7620_ephy_init_shared(struct phy_device *phydev)
+{
+	struct mt7620_ephy_shared *shared = phy_package_get_priv(phydev);
+	int i, oldpage, ret, restore;
+
+	/* Global analog registers are accessed through PHY address 1. Keep
+	 * the bus locked across page selection, tuning and page restoration.
+	 */
+	phy_lock_mdio_bus(phydev);
+	oldpage = __phy_package_read(phydev, 1, MT7620_PHY_PAGE);
+	if (oldpage < 0) {
+		ret = oldpage;
+		goto unlock;
+	}
+
+	for (i = 0; i < ARRAY_SIZE(mt7620_ephy_tuning); i++) {
+		ret = __phy_package_write(phydev, 1, MT7620_PHY_PAGE,
+					  mt7620_ephy_tuning[i].page);
+		if (ret)
+			break;
+		ret = __phy_package_write(phydev, 1, mt7620_ephy_tuning[i].reg,
+					  shared->bga ? mt7620_ephy_tuning[i].bga :
+					  mt7620_ephy_tuning[i].qfn);
+		if (ret)
+			break;
+	}
+
+	restore = __phy_package_write(phydev, 1, MT7620_PHY_PAGE, oldpage);
+	if (!ret)
+		ret = restore;
+unlock:
+	phy_unlock_mdio_bus(phydev);
+	return ret;
+}
+
+static int mt7620_ephy_config_init(struct phy_device *phydev)
+{
+	struct mt7620_ephy_shared *shared = phy_package_get_priv(phydev);
+	int addr = phydev->mdio.addr;
+	int ret = 0;
+
+	if (addr >= ARRAY_SIZE(mt7620_ephy_local))
+		return -EINVAL;
+
+	/* Leave shared tuning retryable after an MDIO error. */
+	phy_package_lock(phydev);
+	if (!shared->init_done) {
+		ret = mt7620_ephy_init_shared(phydev);
+		if (!ret)
+			shared->init_done = true;
+	}
+	phy_package_unlock(phydev);
+	if (ret)
+		return ret;
+
+	ret = phy_write_paged(phydev, 0x8000, 30, 0xa000);
+	if (ret)
+		return ret;
+
+	return phy_write_paged(phydev, 0xa000, 16, mt7620_ephy_local[addr]);
+}
+
+static const struct soc_device_attribute mt7620_ephy_soc_match[] = {
+	{ .family = "Ralink", .soc_id = "mt7620a", .data = (void *)1UL },
+	{ .family = "Ralink", .soc_id = "mt7620n" },
+	{ }
+};
+
+static int mt7620_ephy_probe(struct phy_device *phydev)
+{
+	const struct soc_device_attribute *soc;
+	struct mt7620_ephy_shared *shared;
+	int ret;
+
+	soc = soc_device_match(mt7620_ephy_soc_match);
+	if (!soc)
+		return dev_err_probe(&phydev->mdio.dev, -ENODEV,
+				     "MT7620 SoC identification unavailable\n");
+
+	ret = devm_phy_package_join(&phydev->mdio.dev, phydev, 0,
+				    sizeof(*shared));
+	if (ret)
+		return ret;
+
+	shared = phy_package_get_priv(phydev);
+	phy_package_lock(phydev);
+	shared->bga = !!soc->data;
+	phy_package_unlock(phydev);
+
+	return 0;
+}
+
+static struct phy_driver mt7620_ephy_drivers[] = {
+	{
+		PHY_ID_MATCH_MODEL(MT7620_PHY_ID),
+		.name		= "MediaTek MT7620 PHY",
+		.flags		= PHY_IS_INTERNAL,
+		.probe		= mt7620_ephy_probe,
+		.config_init	= mt7620_ephy_config_init,
+		.read_page	= mt7620_ephy_read_page,
+		.write_page	= mt7620_ephy_write_page,
+		.suspend	= genphy_suspend,
+		.resume		= genphy_resume,
+	},
+};
+module_phy_driver(mt7620_ephy_drivers);
+
+static const struct mdio_device_id mt7620_ephy_tbl[] = {
+	{ PHY_ID_MATCH_MODEL(MT7620_PHY_ID) },
+	{ }
+};
+MODULE_DEVICE_TABLE(mdio, mt7620_ephy_tbl);
+
+MODULE_DESCRIPTION("MediaTek MT7620 Fast Ethernet PHY driver");
+MODULE_LICENSE("GPL");

-- 
2.53.0

