From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:50 +0530
Subject: [PATCH v2 4/5] phy: mediatek: xsphy: Force the session on ports
 without VBUS and ID
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-usb-v2-4-0ed499698d2f@yahoo.com>
References: <20261213-aries-usb-v2-0-0ed499698d2f@yahoo.com>
In-Reply-To: <20261213-aries-usb-v2-0-0ed499698d2f@yahoo.com>
To: Chunfeng Yun <chunfeng.yun@mediatek.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Vinod Koul <vkoul@kernel.org>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Neill Kapron <nkapron@google.com>
Cc: linux-usb@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-phy@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180646; l=5759;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=KOe8VWqbano9afR0m3JoGwebvil5/wyBqMRud5CZiis=;
 b=3aU7lMFhjjkeSagRKxlDyJWfmMesfLXvisd+aB/WKTdxYzT4mho9lDLkqDY+IGgwBAbb5w7rC
 tP33xlYwhu4C9UwcXmnIfqY9wYjMopgrfyUM13hCL1PzRy+jG3fKfhQ
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the VBUS and ID inputs of a USB2 port aren't wired, the controller
never sees a session: the device MAC waits for VBUS, and the OTG logic
for an ID change.

For ports with mediatek,force-vbus, force all session signals of the
port from the PHY mode: a valid session in host and device modes, and
an ended one in OTG mode, which the device MAC sees as VBUS going away.
Apply them again on power on instead of the default VBUS and session
values, so that they follow the mode rather than the power state.
Until the controller gives the port a role, it starts in OTG mode, with
no session.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/phy/mediatek/phy-mtk-xsphy.c | 102 ++++++++++++++++++++++++-----------
 1 file changed, 72 insertions(+), 30 deletions(-)

diff --git a/drivers/phy/mediatek/phy-mtk-xsphy.c b/drivers/phy/mediatek/phy-mtk-xsphy.c
index 4c2db497a8f8..09d5c8df2072 100644
--- a/drivers/phy/mediatek/phy-mtk-xsphy.c
+++ b/drivers/phy/mediatek/phy-mtk-xsphy.c
@@ -71,11 +71,24 @@
 #define P2D_FORCE_TERMSEL	BIT(17)
 
 #define XSP_U2PHYDTM1		((SSUSB_SIFSLV_U2PHY_COM) + 0x06C)
+#define P2D_FORCE_VBUSVALID	BIT(13)
+#define P2D_FORCE_SESSEND	BIT(12)
+#define P2D_FORCE_BVALID	BIT(11)
+#define P2D_FORCE_AVALID	BIT(10)
 #define P2D_FORCE_IDDIG		BIT(9)
+#define P2D_FORCE_IDPULLUP	BIT(8)
 #define P2D_RG_VBUSVALID	BIT(5)
 #define P2D_RG_SESSEND		BIT(4)
+#define P2D_RG_BVALID		BIT(3)
 #define P2D_RG_AVALID		BIT(2)
 #define P2D_RG_IDDIG		BIT(1)
+#define P2D_RG_IDPULLUP		BIT(0)
+#define P2D_FORCE_SESSION	(P2D_FORCE_VBUSVALID | P2D_FORCE_SESSEND | \
+				 P2D_FORCE_BVALID | P2D_FORCE_AVALID | \
+				 P2D_FORCE_IDPULLUP)
+#define P2D_RG_SESSION		(P2D_RG_VBUSVALID | P2D_RG_SESSEND | \
+				 P2D_RG_BVALID | P2D_RG_AVALID | \
+				 P2D_RG_IDPULLUP)
 
 #define SSPXTP_PHYA_GLB_00		((SSPXTP_SIFSLV_PHYA_GLB) + 0x00)
 #define RG_XTP_GLB_BIAS_INTR_CTRL		GENMASK(21, 16)
@@ -116,6 +129,9 @@ struct xsphy_instance {
 	int eye_src;
 	int eye_vrt;
 	int eye_term;
+	/* VBUS and ID aren't wired to the port */
+	bool force_vbus;
+	enum phy_mode mode;
 };
 
 struct mtk_xsphy {
@@ -201,36 +217,6 @@ static void u2_phy_instance_init(struct mtk_xsphy *xsphy,
 	mtk_phy_set_bits(pbase + XSP_USBPHYACR0, P2A0_RG_INTR_EN);
 }
 
-static void u2_phy_instance_power_on(struct mtk_xsphy *xsphy,
-				     struct xsphy_instance *inst)
-{
-	void __iomem *pbase = inst->port_base;
-	u32 index = inst->index;
-
-	mtk_phy_set_bits(pbase + XSP_USBPHYACR6, P2A6_RG_OTG_VBUSCMP_EN);
-
-	mtk_phy_update_bits(pbase + XSP_U2PHYDTM1,
-			    P2D_RG_VBUSVALID | P2D_RG_AVALID | P2D_RG_SESSEND,
-			    P2D_RG_VBUSVALID | P2D_RG_AVALID);
-
-	dev_dbg(xsphy->dev, "%s(%d)\n", __func__, index);
-}
-
-static void u2_phy_instance_power_off(struct mtk_xsphy *xsphy,
-				      struct xsphy_instance *inst)
-{
-	void __iomem *pbase = inst->port_base;
-	u32 index = inst->index;
-
-	mtk_phy_clear_bits(pbase + XSP_USBPHYACR6, P2A6_RG_OTG_VBUSCMP_EN);
-
-	mtk_phy_update_bits(pbase + XSP_U2PHYDTM1,
-			    P2D_RG_VBUSVALID | P2D_RG_AVALID | P2D_RG_SESSEND,
-			    P2D_RG_SESSEND);
-
-	dev_dbg(xsphy->dev, "%s(%d)\n", __func__, index);
-}
-
 static void u2_phy_instance_set_mode(struct mtk_xsphy *xsphy,
 				     struct xsphy_instance *inst,
 				     enum phy_mode mode)
@@ -252,9 +238,61 @@ static void u2_phy_instance_set_mode(struct mtk_xsphy *xsphy,
 	default:
 		return;
 	}
+	inst->mode = mode;
+
+	/*
+	 * Without VBUS and ID inputs, the mode is the only source of a session:
+	 * report a valid one in host and device modes, and an ended one in OTG
+	 * mode, which the controller sees as VBUS going away.
+	 */
+	if (inst->force_vbus) {
+		tmp &= ~P2D_RG_SESSION;
+		tmp |= P2D_FORCE_SESSION | P2D_RG_IDPULLUP;
+		if (mode == PHY_MODE_USB_OTG)
+			tmp |= P2D_RG_SESSEND;
+		else
+			tmp |= P2D_RG_VBUSVALID | P2D_RG_BVALID | P2D_RG_AVALID;
+	}
 	writel(tmp, inst->port_base + XSP_U2PHYDTM1);
 }
 
+static void u2_phy_instance_power_on(struct mtk_xsphy *xsphy,
+				     struct xsphy_instance *inst)
+{
+	void __iomem *pbase = inst->port_base;
+	u32 index = inst->index;
+
+	mtk_phy_set_bits(pbase + XSP_USBPHYACR6, P2A6_RG_OTG_VBUSCMP_EN);
+
+	/* Forced session signals follow the mode, not the power state */
+	if (inst->force_vbus)
+		u2_phy_instance_set_mode(xsphy, inst, inst->mode);
+	else
+		mtk_phy_update_bits(pbase + XSP_U2PHYDTM1,
+				    P2D_RG_VBUSVALID | P2D_RG_AVALID |
+				    P2D_RG_SESSEND,
+				    P2D_RG_VBUSVALID | P2D_RG_AVALID);
+
+	dev_dbg(xsphy->dev, "%s(%d)\n", __func__, index);
+}
+
+static void u2_phy_instance_power_off(struct mtk_xsphy *xsphy,
+				      struct xsphy_instance *inst)
+{
+	void __iomem *pbase = inst->port_base;
+	u32 index = inst->index;
+
+	mtk_phy_clear_bits(pbase + XSP_USBPHYACR6, P2A6_RG_OTG_VBUSCMP_EN);
+
+	if (!inst->force_vbus)
+		mtk_phy_update_bits(pbase + XSP_U2PHYDTM1,
+				    P2D_RG_VBUSVALID | P2D_RG_AVALID |
+				    P2D_RG_SESSEND,
+				    P2D_RG_SESSEND);
+
+	dev_dbg(xsphy->dev, "%s(%d)\n", __func__, index);
+}
+
 static void phy_parse_property(struct mtk_xsphy *xsphy,
 				struct xsphy_instance *inst)
 {
@@ -270,6 +308,10 @@ static void phy_parse_property(struct mtk_xsphy *xsphy,
 					 &inst->eye_vrt);
 		device_property_read_u32(dev, "mediatek,eye-term",
 					 &inst->eye_term);
+		inst->force_vbus =
+			device_property_read_bool(dev, "mediatek,force-vbus");
+		/* No session until the controller gives the port a role */
+		inst->mode = PHY_MODE_USB_OTG;
 		dev_dbg(dev, "intr:%d, src:%d, vrt:%d, term:%d\n",
 			inst->efuse_intr, inst->eye_src,
 			inst->eye_vrt, inst->eye_term);

-- 
2.56.1

