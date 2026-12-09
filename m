From: Joseph Telaak <joseph@telaak.dev>
Date: Tue, 08 Dec 2026 22:47:17 -0500
Subject: [PATCH net-next] dt-bindings: net: Move nvmem-cells into the
 bindings that use them
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-ethernet-nvmem-cells-v1-1-8945cd8bf343@telaak.dev>
X-B4-Tracking: v=1; b=H4sIAETPGGsC/yWM0Q6CMBAEf4Xcs5dAo2j9FeOD1C2cgUJ6lZAQ/
 t0Kj5PdmZUUUaB0L1aKmEVlDBmqU0Gue4UWLO/MZEpTV6a8MVKHGJA4zAMGduh75YuzZ99Ye/W
 1oaxOEV6WPfug/Ywl0fNY9Nt84NK/Stv2A6O7OsKCAAAA
X-Change-ID: 20261208-ethernet-nvmem-cells-5c94fb997f62
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, 
 =?utf-8?q?Rafa=C5=82_Mi=C5=82ecki?= <rafal@milecki.pl>, 
 Vladimir Oltean <olteanv@gmail.com>, 
 Claudiu Manoil <claudiu.manoil@nxp.com>, Wei Fang <wei.fang@nxp.com>, 
 Clark Wang <xiaoning.wang@nxp.com>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Mohd Ayaan Anwar <mohd.anwar@oss.qualcomm.com>, 
 Heiko Stuebner <heiko@sntech.de>, Yixun Lan <dlan@kernel.org>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Parthiban Veerasooran <parthiban.veerasooran@microchip.com>, 
 Inochi Amaoto <inochiama@gmail.com>
Cc: Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Broadcom internal kernel review list <bcm-kernel-feedback-list@broadcom.com>, 
 Frank Li <frank.li@nxp.com>, Shenwei Wang <shenwei.wang@nxp.com>, 
 Pengutronix Kernel Team <kernel@pengutronix.de>, 
 Fabio Estevam <festevam@gmail.com>, 
 Troy Mitchell <troy.mitchell@linux.spacemit.com>, 
 Maxime Ripard <mripard@kernel.org>, Florian Fainelli <f.fainelli@gmail.com>, 
 Nicolas Ferre <nicolas.ferre@microchip.com>, 
 Claudiu Beznea <claudiu.beznea@microchip.com>, 
 Paul Cercueil <paul@crapouillou.net>, 
 Gerhard Engleder <gerhard@engleder-embedded.com>, 
 Po-Yu Chuang <ratbert@faraday-tech.com>, Shawn Guo <shawnguo@kernel.org>, 
 NXP Linux Team <linux-imx@nxp.com>, 
 Marcin Wojtas <marcin.s.wojtas@gmail.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Oleksij Rempel <o.rempel@pengutronix.de>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, David Wu <david.wu@rock-chips.com>, 
 Vivian Wang <wangruikang@iscas.ac.cn>, 
 Christophe Roullier <christophe.roullier@foss.st.com>, 
 Stefan Wahren <wahrenst@gmx.net>, Alexey Charkov <alchark@flipper.net>, 
 Michal Gorlas <michal.gorlas@9elements.com>, 
 Marcello Sylvester Bauer <marcello.bauer@9elements.com>, 
 netdev@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-amlogic@lists.infradead.org, 
 imx@lists.linux.dev, linux-arm-msm@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-riscv@lists.infradead.org, 
 spacemit@lists.linux.dev, linux-mediatek@lists.infradead.org, 
 Joseph Telaak <joseph@telaak.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796788039; l=16775;
 i=joseph@telaak.dev; s=20261104; h=from:subject:message-id;
 bh=OUVVWWByQOzm4TqjGIwxa8Kq0N+9ZoSR8NaM+panabs=;
 b=kz0h+J+0D/c54OEQZWgpx92tK8aKXTv0D4VWfI7QJ/IcWfFsfzCglltxYfNrWwqgxY81DBsRV
 X5+etRBYhRZA+VWiGrOOLf9wxZ4khNC03w67x9e8USW5Q5npQRcTCNS
X-Developer-Key: i=joseph@telaak.dev; a=ed25519;
 pk=oQI+UfddlZ0wK2ac4WKOGNjUl1ZEN8j9ZVFSqEDoNP0=
X-Endpoint-Received: by B4 Relay for joseph@telaak.dev/20261104 with auth_id=1404
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ethernet-controller.yaml defines nvmem-cells and nvmem-cell-names for a
single mac-address cell, and every Ethernet binding includes it. A
device with a cell of its own, such as the factory calibration of the
RGMII delay lines on the Siflower SF19A2890 GMAC, cannot add it: the
common schema rejects any other name, and loosening it would let every
binding that does not narrow the properties accept any cell.

Define the properties in each binding that uses them, and drop them
from the common schema. Those are the 16 bindings with nodes that take
their MAC address from nvmem, in net-next or queued in linux-next,
ethernet-switch-port.yaml for the switch ports that do, and four
bindings that listed the properties as "true", leaving the constraint
to the common schema. Each allows the single mac-address cell, as
before. The users were found by running dtbs_check on both trees, on
arm, arm64, mips and riscv, the only architectures whose device trees
use nvmem cells, without the properties in the common schema.

A binding that does not list the properties no longer allows them, so a
board can take its MAC address from nvmem only where its controller's
binding does.

Suggested-by: Rob Herring <robh@kernel.org>
Link: https://lore.kernel.org/r/20261208160129.GA411475-robh@kernel.org
Signed-off-by: Joseph Telaak <joseph@telaak.dev>
---
Rob suggested this on the Siflower SF19A2890 GMAC series [1], whose
binding needs a second nvmem cell for the factory calibration of its
RGMII delay lines. That series will be based on this patch.

With this patch, dtbs_check with CONFIG_OF_ALL_DTBS on arm, arm64, mips
and riscv, and dt_binding_check, report nothing new on net-next or on
next-20261208. One warning goes away: the dm9000 node of ingenic/ci20,
whose name fails ethernet-controller.yaml, no longer also reports its
nvmem cells as unevaluated.

Two of the bindings have users only in linux-next so far:
microchip,lan8650 (imx93-charge-control-y, from the i.MX tree) and
spacemit,k3-dwmac (the K3 CoM260 boards, from the SpacemiT tree).

Two series in review also use these properties. Alexey Charkov's [2]
adds a "unique-id" name to the common definition; with this patch, the
bindings of the controllers that use it would list that name instead.
Michal Gorlas's HPE GXP UMAC binding [3] uses a mac-address cell in its
example, so it would list the properties itself. Whichever lands second
needs the change, and I can rebase on either.

[1] https://lore.kernel.org/r/20261201-sf19a2890-gmac-v2-1-8d2c513db496@telaak.dev
[2] https://lore.kernel.org/r/20261125-rk3576-otp-cpuid-mac-v5-0-b3125c9a5fc8@flipper.net
[3] https://lore.kernel.org/r/20261205-umac-v1-3-0796aa6e51c7@9elements.com
---
 .../devicetree/bindings/net/allwinner,sun8i-a83t-emac.yaml        | 6 ++++++
 Documentation/devicetree/bindings/net/amlogic,meson-dwmac.yaml    | 6 ++++++
 Documentation/devicetree/bindings/net/brcm,amac.yaml              | 6 ++++++
 Documentation/devicetree/bindings/net/brcm,bcm4908-enet.yaml      | 6 ++++++
 Documentation/devicetree/bindings/net/cdns,macb.yaml              | 6 ++++++
 Documentation/devicetree/bindings/net/davicom,dm9000.yaml         | 6 ++++++
 Documentation/devicetree/bindings/net/engleder,tsnep.yaml         | 6 ++++--
 Documentation/devicetree/bindings/net/ethernet-controller.yaml    | 8 --------
 Documentation/devicetree/bindings/net/ethernet-switch-port.yaml   | 6 ++++++
 Documentation/devicetree/bindings/net/faraday,ftgmac100.yaml      | 6 ++++++
 Documentation/devicetree/bindings/net/fsl,enetc.yaml              | 6 ++++++
 Documentation/devicetree/bindings/net/fsl,fec.yaml                | 6 ++++--
 .../devicetree/bindings/net/marvell,armada-370-neta.yaml          | 6 ++++++
 Documentation/devicetree/bindings/net/mediatek,net.yaml           | 6 ++++++
 Documentation/devicetree/bindings/net/microchip,lan8650.yaml      | 6 ++++++
 Documentation/devicetree/bindings/net/microchip,lan95xx.yaml      | 6 ++++--
 Documentation/devicetree/bindings/net/nxp,dwmac-imx.yaml          | 6 ++++--
 Documentation/devicetree/bindings/net/qcom,ethqos.yaml            | 6 ++++++
 Documentation/devicetree/bindings/net/rockchip-dwmac.yaml         | 6 ++++++
 Documentation/devicetree/bindings/net/spacemit,k1-emac.yaml       | 6 ++++++
 Documentation/devicetree/bindings/net/spacemit,k3-dwmac.yaml      | 6 ++++++
 Documentation/devicetree/bindings/net/stm32-dwmac.yaml            | 6 ++++++
 22 files changed, 118 insertions(+), 16 deletions(-)

diff --git a/Documentation/devicetree/bindings/net/allwinner,sun8i-a83t-emac.yaml b/Documentation/devicetree/bindings/net/allwinner,sun8i-a83t-emac.yaml
index 2cae0133b3cd..8698a4135ff6 100644
--- a/Documentation/devicetree/bindings/net/allwinner,sun8i-a83t-emac.yaml
+++ b/Documentation/devicetree/bindings/net/allwinner,sun8i-a83t-emac.yaml
@@ -78,6 +78,12 @@ properties:
       Phandle to the device containing the EMAC or GMAC clock
       register
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - reg
diff --git a/Documentation/devicetree/bindings/net/amlogic,meson-dwmac.yaml b/Documentation/devicetree/bindings/net/amlogic,meson-dwmac.yaml
index e769c9bb70d8..c398c06156ab 100644
--- a/Documentation/devicetree/bindings/net/amlogic,meson-dwmac.yaml
+++ b/Documentation/devicetree/bindings/net/amlogic,meson-dwmac.yaml
@@ -160,6 +160,12 @@ properties:
   power-domains:
     maxItems: 1
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - reg
diff --git a/Documentation/devicetree/bindings/net/brcm,amac.yaml b/Documentation/devicetree/bindings/net/brcm,amac.yaml
index be1bf07985e4..8e01e22de433 100644
--- a/Documentation/devicetree/bindings/net/brcm,amac.yaml
+++ b/Documentation/devicetree/bindings/net/brcm,amac.yaml
@@ -75,6 +75,12 @@ properties:
 
   dma-coherent: true
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 unevaluatedProperties: false
 
 examples:
diff --git a/Documentation/devicetree/bindings/net/brcm,bcm4908-enet.yaml b/Documentation/devicetree/bindings/net/brcm,bcm4908-enet.yaml
index a93d2f165899..7d7d74ad0fa7 100644
--- a/Documentation/devicetree/bindings/net/brcm,bcm4908-enet.yaml
+++ b/Documentation/devicetree/bindings/net/brcm,bcm4908-enet.yaml
@@ -33,6 +33,12 @@ properties:
       - const: rx
       - const: tx
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - reg
   - interrupts
diff --git a/Documentation/devicetree/bindings/net/cdns,macb.yaml b/Documentation/devicetree/bindings/net/cdns,macb.yaml
index 2c8c080a3d88..75f80d8e2869 100644
--- a/Documentation/devicetree/bindings/net/cdns,macb.yaml
+++ b/Documentation/devicetree/bindings/net/cdns,macb.yaml
@@ -104,6 +104,12 @@ properties:
 
   local-mac-address: true
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
   phy-mode: true
 
   phy-handle: true
diff --git a/Documentation/devicetree/bindings/net/davicom,dm9000.yaml b/Documentation/devicetree/bindings/net/davicom,dm9000.yaml
index 66a7c6eec767..1700b8017ca8 100644
--- a/Documentation/devicetree/bindings/net/davicom,dm9000.yaml
+++ b/Documentation/devicetree/bindings/net/davicom,dm9000.yaml
@@ -34,6 +34,12 @@ properties:
 
   vcc-supply: true
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - reg
diff --git a/Documentation/devicetree/bindings/net/engleder,tsnep.yaml b/Documentation/devicetree/bindings/net/engleder,tsnep.yaml
index 34fd24ff6a71..9ae1fa44e85d 100644
--- a/Documentation/devicetree/bindings/net/engleder,tsnep.yaml
+++ b/Documentation/devicetree/bindings/net/engleder,tsnep.yaml
@@ -45,9 +45,11 @@ properties:
 
   mac-address: true
 
-  nvmem-cells: true
+  nvmem-cells:
+    maxItems: 1
 
-  nvmem-cell-names: true
+  nvmem-cell-names:
+    const: mac-address
 
   phy-connection-type:
     enum:
diff --git a/Documentation/devicetree/bindings/net/ethernet-controller.yaml b/Documentation/devicetree/bindings/net/ethernet-controller.yaml
index 30b2a335116e..d07e18c5f321 100644
--- a/Documentation/devicetree/bindings/net/ethernet-controller.yaml
+++ b/Documentation/devicetree/bindings/net/ethernet-controller.yaml
@@ -21,14 +21,6 @@ properties:
     description:
       Specifies maximum speed in Mbit/s supported by the device.
 
-  nvmem-cells:
-    maxItems: 1
-    description:
-      Reference to an nvmem node for the MAC address
-
-  nvmem-cell-names:
-    const: mac-address
-
   phy-connection-type:
     description:
       Specifies interface type between the Ethernet device and a physical
diff --git a/Documentation/devicetree/bindings/net/ethernet-switch-port.yaml b/Documentation/devicetree/bindings/net/ethernet-switch-port.yaml
index d5cf7e40e3c3..c551610e149c 100644
--- a/Documentation/devicetree/bindings/net/ethernet-switch-port.yaml
+++ b/Documentation/devicetree/bindings/net/ethernet-switch-port.yaml
@@ -21,6 +21,12 @@ properties:
   reg:
     description: Port number
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 additionalProperties: true
 
 ...
diff --git a/Documentation/devicetree/bindings/net/faraday,ftgmac100.yaml b/Documentation/devicetree/bindings/net/faraday,ftgmac100.yaml
index d14410018bcf..af1c9f0e0b9e 100644
--- a/Documentation/devicetree/bindings/net/faraday,ftgmac100.yaml
+++ b/Documentation/devicetree/bindings/net/faraday,ftgmac100.yaml
@@ -66,6 +66,12 @@ properties:
     type: boolean
     deprecated: true
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
   mdio:
     $ref: /schemas/net/mdio.yaml#
 
diff --git a/Documentation/devicetree/bindings/net/fsl,enetc.yaml b/Documentation/devicetree/bindings/net/fsl,enetc.yaml
index aac20ab72ace..536dd6e3b49e 100644
--- a/Documentation/devicetree/bindings/net/fsl,enetc.yaml
+++ b/Documentation/devicetree/bindings/net/fsl,enetc.yaml
@@ -40,6 +40,12 @@ properties:
     items:
       - const: ref
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
   mdio:
     $ref: mdio.yaml
     unevaluatedProperties: false
diff --git a/Documentation/devicetree/bindings/net/fsl,fec.yaml b/Documentation/devicetree/bindings/net/fsl,fec.yaml
index 24e863fdbdab..fe5033e19c37 100644
--- a/Documentation/devicetree/bindings/net/fsl,fec.yaml
+++ b/Documentation/devicetree/bindings/net/fsl,fec.yaml
@@ -131,9 +131,11 @@ properties:
 
   mac-address: true
 
-  nvmem-cells: true
+  nvmem-cells:
+    maxItems: 1
 
-  nvmem-cell-names: true
+  nvmem-cell-names:
+    const: mac-address
 
   tx-internal-delay-ps:
     enum: [0, 2000]
diff --git a/Documentation/devicetree/bindings/net/marvell,armada-370-neta.yaml b/Documentation/devicetree/bindings/net/marvell,armada-370-neta.yaml
index 8814977da024..70875f5ff6e4 100644
--- a/Documentation/devicetree/bindings/net/marvell,armada-370-neta.yaml
+++ b/Documentation/devicetree/bindings/net/marvell,armada-370-neta.yaml
@@ -56,6 +56,12 @@ properties:
     description: Pool ID for packets smaller than the long threshold.
     $ref: /schemas/types.yaml#/definitions/uint32
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - reg
diff --git a/Documentation/devicetree/bindings/net/mediatek,net.yaml b/Documentation/devicetree/bindings/net/mediatek,net.yaml
index 6bbd83c6aaf7..05c51c8efb21 100644
--- a/Documentation/devicetree/bindings/net/mediatek,net.yaml
+++ b/Documentation/devicetree/bindings/net/mediatek,net.yaml
@@ -463,6 +463,12 @@ patternProperties:
       reg:
         maxItems: 1
 
+      nvmem-cells:
+        maxItems: 1
+
+      nvmem-cell-names:
+        const: mac-address
+
     required:
       - reg
       - compatible
diff --git a/Documentation/devicetree/bindings/net/microchip,lan8650.yaml b/Documentation/devicetree/bindings/net/microchip,lan8650.yaml
index 1b543ce30763..c7e73ac46691 100644
--- a/Documentation/devicetree/bindings/net/microchip,lan8650.yaml
+++ b/Documentation/devicetree/bindings/net/microchip,lan8650.yaml
@@ -40,6 +40,12 @@ properties:
       Event.
     maxItems: 1
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
   reset-gpios:
     description:
       GPIO connected to the active-low RESET_N pin of the MAC-PHY.
diff --git a/Documentation/devicetree/bindings/net/microchip,lan95xx.yaml b/Documentation/devicetree/bindings/net/microchip,lan95xx.yaml
index 2bf6be9807a7..7a29c66d0006 100644
--- a/Documentation/devicetree/bindings/net/microchip,lan95xx.yaml
+++ b/Documentation/devicetree/bindings/net/microchip,lan95xx.yaml
@@ -46,8 +46,10 @@ properties:
 
   local-mac-address: true
   mac-address: true
-  nvmem-cells: true
-  nvmem-cell-names: true
+  nvmem-cells:
+    maxItems: 1
+  nvmem-cell-names:
+    const: mac-address
 
 required:
   - compatible
diff --git a/Documentation/devicetree/bindings/net/nxp,dwmac-imx.yaml b/Documentation/devicetree/bindings/net/nxp,dwmac-imx.yaml
index b240c76e7dd5..2fa1c7e9b7ac 100644
--- a/Documentation/devicetree/bindings/net/nxp,dwmac-imx.yaml
+++ b/Documentation/devicetree/bindings/net/nxp,dwmac-imx.yaml
@@ -74,9 +74,11 @@ properties:
       Should be phandle/offset pair. The phandle to the syscon node which
       encompases the GPR register, and the offset of the GPR register.
 
-  nvmem-cells: true
+  nvmem-cells:
+    maxItems: 1
 
-  nvmem-cell-names: true
+  nvmem-cell-names:
+    const: mac-address
 
   snps,rmii_refclk_ext:
     $ref: /schemas/types.yaml#/definitions/flag
diff --git a/Documentation/devicetree/bindings/net/qcom,ethqos.yaml b/Documentation/devicetree/bindings/net/qcom,ethqos.yaml
index ef520f810577..948d158ae902 100644
--- a/Documentation/devicetree/bindings/net/qcom,ethqos.yaml
+++ b/Documentation/devicetree/bindings/net/qcom,ethqos.yaml
@@ -89,6 +89,12 @@ properties:
   power-domains:
     maxItems: 1
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - clocks
diff --git a/Documentation/devicetree/bindings/net/rockchip-dwmac.yaml b/Documentation/devicetree/bindings/net/rockchip-dwmac.yaml
index d7b7bb008235..7ebc1f158c89 100644
--- a/Documentation/devicetree/bindings/net/rockchip-dwmac.yaml
+++ b/Documentation/devicetree/bindings/net/rockchip-dwmac.yaml
@@ -136,6 +136,12 @@ properties:
   power-domains:
     maxItems: 1
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - clocks
diff --git a/Documentation/devicetree/bindings/net/spacemit,k1-emac.yaml b/Documentation/devicetree/bindings/net/spacemit,k1-emac.yaml
index 500a3e1daa23..fb96a6f7a6d6 100644
--- a/Documentation/devicetree/bindings/net/spacemit,k1-emac.yaml
+++ b/Documentation/devicetree/bindings/net/spacemit,k1-emac.yaml
@@ -41,6 +41,12 @@ properties:
     description:
       A phandle to syscon with byte offset to control registers for this MAC
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - reg
diff --git a/Documentation/devicetree/bindings/net/spacemit,k3-dwmac.yaml b/Documentation/devicetree/bindings/net/spacemit,k3-dwmac.yaml
index 9e0fb995327a..38f9dd3d7ade 100644
--- a/Documentation/devicetree/bindings/net/spacemit,k3-dwmac.yaml
+++ b/Documentation/devicetree/bindings/net/spacemit,k3-dwmac.yaml
@@ -59,6 +59,12 @@ properties:
   power-domains:
     maxItems: 1
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
   spacemit,apmu:
     $ref: /schemas/types.yaml#/definitions/phandle-array
     items:
diff --git a/Documentation/devicetree/bindings/net/stm32-dwmac.yaml b/Documentation/devicetree/bindings/net/stm32-dwmac.yaml
index 29b878079ff0..6b57ee5c545c 100644
--- a/Documentation/devicetree/bindings/net/stm32-dwmac.yaml
+++ b/Documentation/devicetree/bindings/net/stm32-dwmac.yaml
@@ -124,6 +124,12 @@ properties:
   power-domains:
     maxItems: 1
 
+  nvmem-cells:
+    maxItems: 1
+
+  nvmem-cell-names:
+    const: mac-address
+
 required:
   - compatible
   - clocks

---
base-commit: 32f501970f1d0449b2f30e037de77afc8adc0689
change-id: 20261208-ethernet-nvmem-cells-5c94fb997f62

Best regards,
--  
Joseph Telaak <joseph@telaak.dev>

