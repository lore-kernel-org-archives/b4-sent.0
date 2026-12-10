From: Gleb Pesin <dormancygrace@gmail.com>
Date: Thu, 10 Dec 2026 16:27:11 +0000
Subject: [PATCH RFC net-next v2 5/8] net: dsa: mt7530: describe register
 and frame format differences in chip data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-mt7620-dsa-rfc-draft-20261208-v2-5-18fc0c79bd05@gmail.com>
References: <20261210-mt7620-dsa-rfc-draft-20261208-v2-0-18fc0c79bd05@gmail.com>
In-Reply-To: <20261210-mt7620-dsa-rfc-draft-20261208-v2-0-18fc0c79bd05@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796920027; l=15030;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=zDzaLj9wSUjTITXgsE/LyV3XoAhaQYCEx8Ju6k2ay80=;
 b=WaJ0BOrvmn35F2aqOANH+LL9hCQVrbtKiSkwQ9riV5NLjCBPNArQrW/O/8CqS/nx4VdXjv+Dd
 XA12H6jn4WFA9dKzAKXgB3I639b8ZuAItY9N6r8j3uPqyFwVoBzdpH5
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver hard-codes a few properties that are the same for every
switch it supports today: the indirect PHY access and receive length
registers, the maximum MTU, the frame length accepted in the shortest
receive length mode, the tag protocol and its length, the VLAN egress
mode of the CPU port and the speeds with LPI support.

Move them into struct mt753x_info so that a family member which
differs in these points can be described without model checks in the
shared code. All existing entries get the values that were hard-coded,
and EN7528 gets no LPI capabilities, which replaces the explicit model
check in mt753x_phylink_get_caps().

No functional change intended.

Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/dsa/mt7530.c | 120 ++++++++++++++++++++++++++++++++++-------------
 drivers/net/dsa/mt7530.h |  18 ++++++-
 2 files changed, 104 insertions(+), 34 deletions(-)

diff --git a/drivers/net/dsa/mt7530.c b/drivers/net/dsa/mt7530.c
index d5a199293f78..f7f799ee2dc9 100644
--- a/drivers/net/dsa/mt7530.c
+++ b/drivers/net/dsa/mt7530.c
@@ -5,6 +5,7 @@
  */
 #include <linux/etherdevice.h>
 #include <linux/if_bridge.h>
+#include <linux/if_vlan.h>
 #include <linux/iopoll.h>
 #include <linux/mdio.h>
 #include <linux/mfd/syscon.h>
@@ -490,7 +491,7 @@ mt7531_ind_c45_phy_read(struct mt7530_priv *priv, int port, int devad,
 
 	mutex_lock(&priv->reg_mutex);
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -499,12 +500,12 @@ mt7531_ind_c45_phy_read(struct mt7530_priv *priv, int port, int devad,
 
 	reg = MT7531_MDIO_CL45_ADDR | MT7531_MDIO_PHY_ADDR(port) |
 	      MT7531_MDIO_DEV_ADDR(devad) | regnum;
-	ret = regmap_write(priv->regmap, MT7531_PHY_IAC,
+	ret = regmap_write(priv->regmap, priv->info->phy_iac,
 			   reg | MT7531_PHY_ACS_ST);
 	if (ret < 0)
 		goto out;
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -513,12 +514,12 @@ mt7531_ind_c45_phy_read(struct mt7530_priv *priv, int port, int devad,
 
 	reg = MT7531_MDIO_CL45_READ | MT7531_MDIO_PHY_ADDR(port) |
 	      MT7531_MDIO_DEV_ADDR(devad);
-	ret = regmap_write(priv->regmap, MT7531_PHY_IAC,
+	ret = regmap_write(priv->regmap, priv->info->phy_iac,
 			   reg | MT7531_PHY_ACS_ST);
 	if (ret < 0)
 		goto out;
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -541,7 +542,7 @@ mt7531_ind_c45_phy_write(struct mt7530_priv *priv, int port, int devad,
 
 	mutex_lock(&priv->reg_mutex);
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -550,12 +551,12 @@ mt7531_ind_c45_phy_write(struct mt7530_priv *priv, int port, int devad,
 
 	reg = MT7531_MDIO_CL45_ADDR | MT7531_MDIO_PHY_ADDR(port) |
 	      MT7531_MDIO_DEV_ADDR(devad) | regnum;
-	ret = regmap_write(priv->regmap, MT7531_PHY_IAC,
+	ret = regmap_write(priv->regmap, priv->info->phy_iac,
 			   reg | MT7531_PHY_ACS_ST);
 	if (ret < 0)
 		goto out;
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -564,12 +565,12 @@ mt7531_ind_c45_phy_write(struct mt7530_priv *priv, int port, int devad,
 
 	reg = MT7531_MDIO_CL45_WRITE | MT7531_MDIO_PHY_ADDR(port) |
 	      MT7531_MDIO_DEV_ADDR(devad) | data;
-	ret = regmap_write(priv->regmap, MT7531_PHY_IAC,
+	ret = regmap_write(priv->regmap, priv->info->phy_iac,
 			   reg | MT7531_PHY_ACS_ST);
 	if (ret < 0)
 		goto out;
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -590,7 +591,7 @@ mt7531_ind_c22_phy_read(struct mt7530_priv *priv, int port, int regnum)
 
 	mutex_lock(&priv->reg_mutex);
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -600,12 +601,12 @@ mt7531_ind_c22_phy_read(struct mt7530_priv *priv, int port, int regnum)
 	val = MT7531_MDIO_CL22_READ | MT7531_MDIO_PHY_ADDR(port) |
 	      MT7531_MDIO_REG_ADDR(regnum);
 
-	ret = regmap_write(priv->regmap, MT7531_PHY_IAC,
+	ret = regmap_write(priv->regmap, priv->info->phy_iac,
 			   val | MT7531_PHY_ACS_ST);
 	if (ret < 0)
 		goto out;
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, val,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, val,
 				       !(val & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -628,7 +629,7 @@ mt7531_ind_c22_phy_write(struct mt7530_priv *priv, int port, int regnum,
 
 	mutex_lock(&priv->reg_mutex);
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, reg,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, reg,
 				       !(reg & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -638,12 +639,12 @@ mt7531_ind_c22_phy_write(struct mt7530_priv *priv, int port, int regnum,
 	reg = MT7531_MDIO_CL22_WRITE | MT7531_MDIO_PHY_ADDR(port) |
 	      MT7531_MDIO_REG_ADDR(regnum) | data;
 
-	ret = regmap_write(priv->regmap, MT7531_PHY_IAC,
+	ret = regmap_write(priv->regmap, priv->info->phy_iac,
 			   reg | MT7531_PHY_ACS_ST);
 	if (ret < 0)
 		goto out;
 
-	ret = regmap_read_poll_timeout(priv->regmap, MT7531_PHY_IAC, reg,
+	ret = regmap_read_poll_timeout(priv->regmap, priv->info->phy_iac, reg,
 				       !(reg & MT7531_PHY_ACS_ST), 20, 100000);
 	if (ret < 0) {
 		dev_err(priv->dev, "poll timeout\n");
@@ -1378,6 +1379,7 @@ static int
 mt7530_port_change_mtu(struct dsa_switch *ds, int port, int new_mtu)
 {
 	struct mt7530_priv *priv = ds->priv;
+	u32 reg = priv->info->gmaccr;
 	int length;
 	u32 val;
 
@@ -1388,12 +1390,12 @@ mt7530_port_change_mtu(struct dsa_switch *ds, int port, int new_mtu)
 	if (!dsa_is_cpu_port(ds, port))
 		return 0;
 
-	regmap_read(priv->regmap, MT7530_GMACCR, &val);
+	regmap_read(priv->regmap, reg, &val);
 	val &= ~MAX_RX_PKT_LEN_MASK;
 
-	/* RX length also includes Ethernet header, MTK tag, and FCS length */
-	length = new_mtu + ETH_HLEN + MTK_HDR_LEN + ETH_FCS_LEN;
-	if (length <= 1522) {
+	/* Include the Ethernet header, any in-band CPU tag, and FCS. */
+	length = new_mtu + ETH_HLEN + priv->info->tag_len + ETH_FCS_LEN;
+	if (length <= priv->info->max_rx_pkt_len0) {
 		val |= MAX_RX_PKT_LEN_1522;
 	} else if (length <= 1536) {
 		val |= MAX_RX_PKT_LEN_1536;
@@ -1405,7 +1407,7 @@ mt7530_port_change_mtu(struct dsa_switch *ds, int port, int new_mtu)
 		val |= MAX_RX_PKT_LEN_JUMBO;
 	}
 
-	regmap_write(priv->regmap, MT7530_GMACCR, val);
+	regmap_write(priv->regmap, reg, val);
 
 	return 0;
 }
@@ -1413,7 +1415,9 @@ mt7530_port_change_mtu(struct dsa_switch *ds, int port, int new_mtu)
 static int
 mt7530_port_max_mtu(struct dsa_switch *ds, int port)
 {
-	return MT7530_MAX_MTU;
+	struct mt7530_priv *priv = ds->priv;
+
+	return priv->info->max_mtu;
 }
 
 static void
@@ -1890,15 +1894,11 @@ mt7530_hw_vlan_add(struct mt7530_priv *priv,
 	      VLAN_VALID;
 	regmap_write(priv->regmap, MT7530_VAWD1, val);
 
-	/* Decide whether adding tag or not for those outgoing packets from the
-	 * port inside the VLAN.
-	 * CPU port is always taken as a tagged port for serving more than one
-	 * VLANs across and also being applied with egress type stack mode for
-	 * that VLAN tags would be appended after hardware special tag used as
-	 * DSA tag.
+	/* CPU ports carry tagged VLANs. Switches with an in-band DSA tag
+	 * use stack mode to insert the VLAN header after the special tag.
 	 */
 	if (dsa_port_is_cpu(dp))
-		val = MT7530_VLAN_EGRESS_STACK;
+		val = priv->info->cpu_vlan_egress;
 	else if (entry->untagged)
 		val = MT7530_VLAN_EGRESS_UNTAG;
 	else
@@ -2115,7 +2115,9 @@ static enum dsa_tag_protocol
 mtk_get_tag_protocol(struct dsa_switch *ds, int port,
 		     enum dsa_tag_protocol mp)
 {
-	return DSA_TAG_PROTO_MTK;
+	struct mt7530_priv *priv = ds->priv;
+
+	return priv->info->tag_protocol;
 }
 
 #ifdef CONFIG_GPIOLIB
@@ -3106,15 +3108,14 @@ static void mt753x_phylink_get_caps(struct dsa_switch *ds, int port,
 	 * phylink disables EEE on these PHYs and refuses to enable it from
 	 * userspace.
 	 */
-	if (priv->id != ID_EN7528 &&
-	    config->mac_capabilities & (MAC_100FD | MAC_1000FD)) {
+	if (config->mac_capabilities & priv->info->lpi_capabilities) {
 		u32 eeecr;
 
 		regmap_read(priv->regmap, MT753X_PMEEECR_P(port), &eeecr);
 
 		/* LPI above 1 Gbps is not supported */
 		config->lpi_capabilities = config->mac_capabilities &
-					   (MAC_100FD | MAC_1000FD);
+					   priv->info->lpi_capabilities;
 		phy_interface_copy(config->lpi_interfaces,
 				   config->supported_interfaces);
 		__clear_bit(PHY_INTERFACE_MODE_2500BASEX,
@@ -3453,6 +3454,13 @@ static const struct phylink_mac_ops mt753x_phylink_mac_ops = {
 const struct mt753x_info mt753x_table[] = {
 	[ID_MT7621] = {
 		.id = ID_MT7621,
+		.lpi_capabilities = MAC_100FD | MAC_1000FD,
+		.gmaccr = MT7530_GMACCR,
+		.max_mtu = MT7530_MAX_MTU,
+		.max_rx_pkt_len0 = VLAN_ETH_FRAME_LEN + ETH_FCS_LEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK,
+		.tag_len = MTK_HDR_LEN,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_STACK,
 		.pcs_ops = &mt7530_pcs_ops,
 		.sw_setup = mt7530_setup,
 		.phy_read_c22 = mt7530_phy_read_c22,
@@ -3464,6 +3472,13 @@ const struct mt753x_info mt753x_table[] = {
 	},
 	[ID_MT7530] = {
 		.id = ID_MT7530,
+		.lpi_capabilities = MAC_100FD | MAC_1000FD,
+		.gmaccr = MT7530_GMACCR,
+		.max_mtu = MT7530_MAX_MTU,
+		.max_rx_pkt_len0 = VLAN_ETH_FRAME_LEN + ETH_FCS_LEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK,
+		.tag_len = MTK_HDR_LEN,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_STACK,
 		.pcs_ops = &mt7530_pcs_ops,
 		.sw_setup = mt7530_setup,
 		.phy_read_c22 = mt7530_phy_read_c22,
@@ -3475,6 +3490,14 @@ const struct mt753x_info mt753x_table[] = {
 	},
 	[ID_MT7531] = {
 		.id = ID_MT7531,
+		.lpi_capabilities = MAC_100FD | MAC_1000FD,
+		.phy_iac = MT7531_PHY_IAC,
+		.gmaccr = MT7530_GMACCR,
+		.max_mtu = MT7530_MAX_MTU,
+		.max_rx_pkt_len0 = VLAN_ETH_FRAME_LEN + ETH_FCS_LEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK,
+		.tag_len = MTK_HDR_LEN,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_STACK,
 		.pcs_ops = &mt7530_pcs_ops,
 		.sw_setup = mt7531_setup,
 		.phy_read_c22 = mt7531_ind_c22_phy_read,
@@ -3486,6 +3509,14 @@ const struct mt753x_info mt753x_table[] = {
 	},
 	[ID_MT7988] = {
 		.id = ID_MT7988,
+		.lpi_capabilities = MAC_100FD | MAC_1000FD,
+		.phy_iac = MT7531_PHY_IAC,
+		.gmaccr = MT7530_GMACCR,
+		.max_mtu = MT7530_MAX_MTU,
+		.max_rx_pkt_len0 = VLAN_ETH_FRAME_LEN + ETH_FCS_LEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK,
+		.tag_len = MTK_HDR_LEN,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_STACK,
 		.pcs_ops = &mt7530_pcs_ops,
 		.sw_setup = mt7988_setup,
 		.phy_read_c22 = mt7531_ind_c22_phy_read,
@@ -3496,6 +3527,14 @@ const struct mt753x_info mt753x_table[] = {
 	},
 	[ID_EN7581] = {
 		.id = ID_EN7581,
+		.lpi_capabilities = MAC_100FD | MAC_1000FD,
+		.phy_iac = MT7531_PHY_IAC,
+		.gmaccr = MT7530_GMACCR,
+		.max_mtu = MT7530_MAX_MTU,
+		.max_rx_pkt_len0 = VLAN_ETH_FRAME_LEN + ETH_FCS_LEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK,
+		.tag_len = MTK_HDR_LEN,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_STACK,
 		.pcs_ops = &mt7530_pcs_ops,
 		.sw_setup = mt7988_setup,
 		.phy_read_c22 = mt7531_ind_c22_phy_read,
@@ -3506,6 +3545,14 @@ const struct mt753x_info mt753x_table[] = {
 	},
 	[ID_AN7583] = {
 		.id = ID_AN7583,
+		.lpi_capabilities = MAC_100FD | MAC_1000FD,
+		.phy_iac = MT7531_PHY_IAC,
+		.gmaccr = MT7530_GMACCR,
+		.max_mtu = MT7530_MAX_MTU,
+		.max_rx_pkt_len0 = VLAN_ETH_FRAME_LEN + ETH_FCS_LEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK,
+		.tag_len = MTK_HDR_LEN,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_STACK,
 		.pcs_ops = &mt7530_pcs_ops,
 		.sw_setup = mt7988_setup,
 		.phy_read_c22 = mt7531_ind_c22_phy_read,
@@ -3516,6 +3563,13 @@ const struct mt753x_info mt753x_table[] = {
 	},
 	[ID_EN7528] = {
 		.id = ID_EN7528,
+		.phy_iac = MT7531_PHY_IAC,
+		.gmaccr = MT7530_GMACCR,
+		.max_mtu = MT7530_MAX_MTU,
+		.max_rx_pkt_len0 = VLAN_ETH_FRAME_LEN + ETH_FCS_LEN,
+		.tag_protocol = DSA_TAG_PROTO_MTK,
+		.tag_len = MTK_HDR_LEN,
+		.cpu_vlan_egress = MT7530_VLAN_EGRESS_STACK,
 		.pcs_ops = &mt7530_pcs_ops,
 		.sw_setup = mt7988_setup,
 		.phy_read_c22 = mt7531_ind_c22_phy_read,
diff --git a/drivers/net/dsa/mt7530.h b/drivers/net/dsa/mt7530.h
index 2bbbe617b52e..f326ca936f24 100644
--- a/drivers/net/dsa/mt7530.h
+++ b/drivers/net/dsa/mt7530.h
@@ -851,6 +851,14 @@ struct mt753x_pcs {
 /* struct mt753x_info -	This is the main data structure for holding the specific
  *			part for each supported device
  * @id:			Holding the identifier to a switch model
+ * @phy_iac:		Indirect PHY access register
+ * @gmaccr:		Global receive frame length register
+ * @max_mtu:		Maximum supported IP MTU
+ * @max_rx_pkt_len0:	Frame length threshold for RX length mode zero
+ * @tag_protocol:	CPU port tagging protocol
+ * @tag_len:		In-band CPU port tag length
+ * @cpu_vlan_egress:	VLAN egress mode of the CPU port
+ * @lpi_capabilities:	Speeds with supported transmit LPI
  * @pcs_ops:		Holding the pointer to the MAC PCS operations structure
  * @sw_setup:		Holding the handler to a device initialization
  * @phy_read_c22:	Holding the way reading PHY port using C22
@@ -863,7 +871,15 @@ struct mt753x_pcs {
  */
 struct mt753x_info {
 	enum mt753x_id id;
-
+	u32 phy_iac;
+	u32 gmaccr;
+	unsigned int max_mtu;
+	u16 max_rx_pkt_len0;
+	enum dsa_tag_protocol tag_protocol;
+	u8 tag_len;
+	u8 cpu_vlan_egress;
+
+	unsigned long lpi_capabilities;
 	const struct phylink_pcs_ops *pcs_ops;
 
 	int (*sw_setup)(struct dsa_switch *ds);

-- 
2.53.0

