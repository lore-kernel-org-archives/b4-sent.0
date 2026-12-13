From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:21:00 +0530
Subject: [PATCH v2 09/12] phy: mediatek: xsphy: Add a BC1.2 detection
 submode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-mt6375-v2-9-622da5156ad6@yahoo.com>
References: <20261213-aries-mt6375-v2-0-622da5156ad6@yahoo.com>
In-Reply-To: <20261213-aries-mt6375-v2-0-622da5156ad6@yahoo.com>
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, Lee Jones <lee@kernel.org>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Badhri Jagan Sridharan <badhri@google.com>, 
 Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-usb@vger.kernel.org, 
 mfd@lists.linux.dev, linux-iio@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180652; l=2394;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=083R/TkZUuoI+NB1gFPORXnGv1mXM15QFBIlchxiwiE=;
 b=2sw7OzR1r9CIPiT9V/bjlQN5zQDSjN00C/lW2WaNFoFgNlSklN75LSsoc6wnV7lOvD90Cs50W
 EUZwdpDSUgrDSnleXNqXn3Olj0SEGU7tyNhxIysrZgXKRK124eaq5D0
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

USB charger detection (BC1.2) is done by a detector outside the PHY on
some boards, e.g. in the Type-C port controller of the MediaTek MT6375,
and the USB2 PHY has to hand its D+ and D- lines over to it during the
detection.

Add a PHY_USB_DEVICE_BC12 submode of PHY_MODE_USB_DEVICE for that, and
implement it in the XS-PHY by enabling the BC1.1 switch of the USB2
port. It only routes the lines and leaves the role signals alone. The
lines go back to the transceiver when the PHY is next set to host or
device mode; OTG mode, used while the controller has no role, leaves
them with the detector.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/phy/mediatek/phy-mtk-xsphy.c | 16 ++++++++++++++++
 include/linux/phy/phy.h              |  3 +++
 2 files changed, 19 insertions(+)

diff --git a/drivers/phy/mediatek/phy-mtk-xsphy.c b/drivers/phy/mediatek/phy-mtk-xsphy.c
index 4c2db497a8f8..d9407fdce0e2 100644
--- a/drivers/phy/mediatek/phy-mtk-xsphy.c
+++ b/drivers/phy/mediatek/phy-mtk-xsphy.c
@@ -471,6 +471,15 @@ static int mtk_phy_set_mode(struct phy *phy, enum phy_mode mode, int submode)
 	struct mtk_xsphy *xsphy = dev_get_drvdata(phy->dev.parent);
 	int ret;
 
+	if (mode == PHY_MODE_USB_DEVICE && submode == PHY_USB_DEVICE_BC12) {
+		if (inst->type != PHY_TYPE_USB2)
+			return -EINVAL;
+
+		mtk_phy_set_bits(inst->port_base + XSP_USBPHYACR6,
+				 P2A6_RG_BC11_SW_EN);
+		return 0;
+	}
+
 	if (inst->type != PHY_TYPE_USB2)
 		return 0;
 
@@ -478,6 +487,13 @@ static int mtk_phy_set_mode(struct phy *phy, enum phy_mode mode, int submode)
 	if (ret)
 		return ret;
 
+	/*
+	 * D+/D- stay with the BC1.2 detector until a role needs them, without
+	 * one (OTG mode) there is no data path to give them back to.
+	 */
+	if (mode != PHY_MODE_USB_OTG)
+		mtk_phy_clear_bits(inst->port_base + XSP_USBPHYACR6,
+				   P2A6_RG_BC11_SW_EN);
 	u2_phy_instance_set_mode(xsphy, inst, mode);
 
 	return 0;
diff --git a/include/linux/phy/phy.h b/include/linux/phy/phy.h
index 8de60875a481..1c576c4e761d 100644
--- a/include/linux/phy/phy.h
+++ b/include/linux/phy/phy.h
@@ -51,6 +51,9 @@ enum phy_mode {
 	PHY_MODE_TBT,
 };
 
+/* Submode of PHY_MODE_USB_DEVICE that routes D+/D- to the BC1.2 detector. */
+#define PHY_USB_DEVICE_BC12	1
+
 enum phy_media {
 	PHY_MEDIA_DEFAULT,
 	PHY_MEDIA_SR,

-- 
2.56.1

