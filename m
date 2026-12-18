From: Gleb Pesin <dormancygrace@gmail.com>
Date: Fri, 18 Dec 2026 16:21:26 +0000
Subject: [PATCH net-next v7] net: phy: mediatek: support the MT7620
 embedded PHYs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-mt7620-fe-phy-v7-1-0321d629b44c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/12NQQ6CMBBFr0Jm7Zi2QhFX3sOwgDLAGCmkrQRCu
 LuArlz+9/LyF/DkmDzcogUcjey5t9tITxEMjmqeDvcASwEtTQHyr/Hv8kkmbA5gI6YtbEPI1Q6
 UUFoqGWMXUq0E1oRDO6MQiaqlrIQss71p2Yfezcf1qI+XX5n8laNGiTqpxDU1l0yp+N50Bb/Op
 u8gX9f1Az84GArGAAAA
X-Change-ID: 20261214-mt7620-fe-phy-0052f11d01b9
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Joris Vaisvila <joey@tinyisr.com>, Felix Fietkau <nbd@nbd.name>, 
 Daniel Golle <daniel@makrotopia.org>, Ahmed Naseef <naseefkm@gmail.com>, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797610891; l=10525;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=IIqcuWW3H3lKZ2YPrc6rKCoR4OkTe6MSWF6CA6yUh9U=;
 b=7b7bxeHRvI6LvoQKWc3ZoAeM2S06eZMJwaE7GRlY1CaFsYd/UvyE4nzej30Y1Hbc5qyLq8xZx
 mmaxtLEr6u/B5ekHH0VdJtgvKNj/iIHuepnwgjaOVMWtfP76snPGwaG
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The five Fast Ethernet PHYs in MT7620 share analog registers at
PHY address 1. Several tuning values differ between the MT7620A
and MT7620N packages. Select them using the Ralink SoC bus ID.

The switch sets GPC1.PHY_BASE to zero before resetting the PHYs,
so MDIO addresses 0 through 4 select the per-port tuning values.

Serialize phy_package_init_once() and the shared tuning with the
package lock. The helper sets its flag before the register writes,
so a concurrent probe could otherwise start a port too early.
Keep the result in the package so that all probes sharing it see
the same MDIO error. Hold the bus lock across page selection,
tuning and page restoration. Program the per-port registers in
config_init() on each initialization.

Share the page accessors and module with MT7628. Keep its exact ID
match and initialization sequence. MT7620 has a separate model ID.

The tuning values come from the Ralink initialization sequence used
by OpenWrt's gsw_mt7620.c (John Crispin, Felix Fietkau and Michael Lee).

Sashiko flagged the probe race in v6. I reproduced it in a host
test with two threads and stubbed MDIO operations. Pausing the
first probe before it locked the bus let the second succeed before
any shared writes. With this change, the second probe waited and
got the same result even when I injected an MDIO error.

OpenAI Codex (GPT-6) assisted with the implementation, tests and
changelog.

Link: https://lore.kernel.org/r/af1e2928-07e2-4963-a326-8254076cd265@lunn.ch
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
The MT7620 switch driver proposed in the DSA RFC registers the MDIO
bus for these PHYs [1]. The PHY driver builds on net-next by itself.

[1] https://lore.kernel.org/r/20261213-mt7620-dsa-rfc-draft-20261208-v5-8-04f79bebed10@gmail.com

Tested on a ZBT WE826-T2 (MT7620A ECO 6) using a RAM kernel with
the separate Ethernet, switch and board patches. All five PHYs
(0x03a2940d) attached at boot and after rebinding the switch and
Ethernet drivers. WAN and LAN1 negotiated 100 Mbps full duplex
and passed bidirectional ping tests before and after the rebind.

I tested concurrent probes and MDIO failures in a host harness
with the driver functions and mocked hardware. In a separate local
KUnit test in QEMU, I used a virtual MDIO bus and supplied the SoC
match in the driver. I injected an error at each of the 34 bus
operations for both packages. A second PHY got the same error.
After both devices were released a fresh probe succeeded.

I did not force these failures on the board, test MT7620N or MT7628
hardware or run networking selftests for this patch.

Changes in v7:
- Hold the package lock across phy_package_init_once() and tuning
  so a second probe waits for the shared registers (Sashiko).
- Share the result of tuning with all probes of the same package.
- Link to v6: https://lore.kernel.org/r/20261215-mt7620-fe-phy-v6-1-65d087c39224@gmail.com

Changes in v6:
- Split out DSA RFC v5 patch 1/8 for independent testing on net-next.
- Extend the existing MediaTek Fast Ethernet PHY driver and use
  the Ralink SoC bus ID to select the package tuning.
- Use phy_package_init_once() in probe instead of a private flag
  and package lock, as suggested by Andrew Lunn.
- Report shared tuning failures at probe time.
- Link to v5: https://lore.kernel.org/r/20261213-mt7620-dsa-rfc-draft-20261208-v5-1-04f79bebed10@gmail.com
---
 drivers/net/phy/mediatek/Kconfig      |   9 +-
 drivers/net/phy/mediatek/mtk-fe-soc.c | 149 ++++++++++++++++++++++++++++++++--
 2 files changed, 149 insertions(+), 9 deletions(-)

diff --git a/drivers/net/phy/mediatek/Kconfig b/drivers/net/phy/mediatek/Kconfig
index 3b9cf82c0cb2..bc3ac348e1fc 100644
--- a/drivers/net/phy/mediatek/Kconfig
+++ b/drivers/net/phy/mediatek/Kconfig
@@ -24,11 +24,12 @@ config MEDIATEK_GE_PHY
 config MEDIATEK_FE_SOC_PHY
 	tristate "MediaTek SoC Fast Ethernet PHYs"
 	depends on SOC_MT7620 || COMPILE_TEST
+	select PHY_PACKAGE
 	help
-	  Support for MediaTek MT7628 built-in Fast Ethernet PHYs.
-	  This driver only sets an initialization bit required for the PHY
-	  to establish 100 Mbps links. All other PHY operations are handled
-	  by the kernel's generic PHY code.
+	  Support for MediaTek MT7620 and MT7628 built-in Fast Ethernet
+	  PHYs. The MT7620 uses package-specific analog tuning selected
+	  using the SoC bus attributes. The MT7628 needs an initialization
+	  bit to establish 100 Mbps links.
 
 config MEDIATEK_GE_SOC_PHY
 	tristate "MediaTek SoC Gigabit Ethernet PHYs"
diff --git a/drivers/net/phy/mediatek/mtk-fe-soc.c b/drivers/net/phy/mediatek/mtk-fe-soc.c
index 0b0d6c1fefbd..f36da18aebc3 100644
--- a/drivers/net/phy/mediatek/mtk-fe-soc.c
+++ b/drivers/net/phy/mediatek/mtk-fe-soc.c
@@ -1,23 +1,150 @@
 // SPDX-License-Identifier: GPL-2.0-only
 /*
- * Driver for MT7628 Embedded Switch internal Fast Ethernet PHYs
+ * MediaTek SoC Fast Ethernet PHYs
  */
 #include <linux/module.h>
 #include <linux/phy.h>
+#include <linux/sys_soc.h>
 
+#include "../phylib.h"
+
+#define MTK_FPHY_ID_MT7620	0x03a29400
 #define MTK_FPHY_ID_MT7628	0x03a29410
 #define MTK_EXT_PAGE_ACCESS	0x1f
 
-static int mt7628_phy_read_page(struct phy_device *phydev)
+static int mtk_fe_phy_read_page(struct phy_device *phydev)
 {
 	return __phy_read(phydev, MTK_EXT_PAGE_ACCESS);
 }
 
-static int mt7628_phy_write_page(struct phy_device *phydev, int page)
+static int mtk_fe_phy_write_page(struct phy_device *phydev, int page)
 {
 	return __phy_write(phydev, MTK_EXT_PAGE_ACCESS, page);
 }
 
+/* Tuning values from the Ralink initialization sequence used by
+ * OpenWrt gsw_mt7620.c (John Crispin, Felix Fietkau and Michael Lee).
+ */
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
+static int mt7620_ephy_init_shared(struct phy_device *phydev, bool bga)
+{
+	int i, oldpage, ret, restore;
+
+	/* Global analog registers are accessed through PHY address 1. Keep
+	 * the bus locked across page selection, tuning and page restoration.
+	 */
+	phy_lock_mdio_bus(phydev);
+	oldpage = __phy_package_read(phydev, 1, MTK_EXT_PAGE_ACCESS);
+	if (oldpage < 0) {
+		ret = oldpage;
+		goto unlock;
+	}
+
+	for (i = 0; i < ARRAY_SIZE(mt7620_ephy_tuning); i++) {
+		u16 val = bga ? mt7620_ephy_tuning[i].bga :
+				mt7620_ephy_tuning[i].qfn;
+
+		ret = __phy_package_write(phydev, 1, MTK_EXT_PAGE_ACCESS,
+					  mt7620_ephy_tuning[i].page);
+		if (ret)
+			break;
+		ret = __phy_package_write(phydev, 1,
+					  mt7620_ephy_tuning[i].reg, val);
+		if (ret)
+			break;
+	}
+
+	restore = __phy_package_write(phydev, 1, MTK_EXT_PAGE_ACCESS, oldpage);
+	if (!ret)
+		ret = restore;
+unlock:
+	phy_unlock_mdio_bus(phydev);
+	return ret;
+}
+
+static int mt7620_ephy_config_init(struct phy_device *phydev)
+{
+	int addr = phydev->mdio.addr;
+	int ret;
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
+	int *init_err;
+	int ret;
+
+	/* The switch sets GPC1.PHY_BASE to zero, so MDIO addresses 0-4
+	 * index the per-port tuning table directly.
+	 */
+	if (phydev->mdio.addr >= ARRAY_SIZE(mt7620_ephy_local))
+		return -EINVAL;
+
+	soc = soc_device_match(mt7620_ephy_soc_match);
+	if (!soc)
+		return dev_err_probe(&phydev->mdio.dev, -ENODEV,
+				     "MT7620 SoC identification unavailable\n");
+
+	ret = devm_phy_package_join(&phydev->mdio.dev, phydev, 0,
+				    sizeof(*init_err));
+	if (ret)
+		return ret;
+
+	/* The once flag is set before tuning starts. Make sibling probes
+	 * wait for the result and propagate any shared MDIO error.
+	 */
+	init_err = phy_package_get_priv(phydev);
+	phy_package_lock(phydev);
+	if (phy_package_init_once(phydev))
+		*init_err = mt7620_ephy_init_shared(phydev, !!soc->data);
+	ret = *init_err;
+	phy_package_unlock(phydev);
+	if (ret)
+		return dev_err_probe(&phydev->mdio.dev, ret,
+				     "Failed to tune shared PHY registers\n");
+
+	return 0;
+}
+
 static int mt7628_phy_config_init(struct phy_device *phydev)
 {
 	/*
@@ -28,12 +155,23 @@ static int mt7628_phy_config_init(struct phy_device *phydev)
 }
 
 static struct phy_driver mtk_soc_fe_phy_driver[] = {
+	{
+		PHY_ID_MATCH_MODEL(MTK_FPHY_ID_MT7620),
+		.name		= "MediaTek MT7620 PHY",
+		.flags		= PHY_IS_INTERNAL,
+		.probe		= mt7620_ephy_probe,
+		.config_init	= mt7620_ephy_config_init,
+		.read_page	= mtk_fe_phy_read_page,
+		.write_page	= mtk_fe_phy_write_page,
+		.suspend	= genphy_suspend,
+		.resume		= genphy_resume,
+	},
 	{
 		PHY_ID_MATCH_EXACT(MTK_FPHY_ID_MT7628),
 		.name		= "MediaTek MT7628 PHY",
 		.config_init	= mt7628_phy_config_init,
-		.read_page	= mt7628_phy_read_page,
-		.write_page	= mt7628_phy_write_page,
+		.read_page	= mtk_fe_phy_read_page,
+		.write_page	= mtk_fe_phy_write_page,
 		.suspend	= genphy_suspend,
 		.resume		= genphy_resume,
 	},
@@ -41,6 +179,7 @@ static struct phy_driver mtk_soc_fe_phy_driver[] = {
 
 module_phy_driver(mtk_soc_fe_phy_driver);
 static const struct mdio_device_id __maybe_unused mtk_soc_fe_phy_tbl[] = {
+	{ PHY_ID_MATCH_MODEL(MTK_FPHY_ID_MT7620) },
 	{ PHY_ID_MATCH_EXACT(MTK_FPHY_ID_MT7628) },
 	{ }
 };

---
base-commit: b4853ec057b3ca0a5e63e585eaf4f46b9b653e47
change-id: 20261214-mt7620-fe-phy-0052f11d01b9

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

