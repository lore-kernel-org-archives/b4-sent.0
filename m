From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next v3 0/8] net: dsa: mt7530: support the switch
 integrated in MT7620A/N
Date: Fri, 11 Dec 2026 21:37:00 +0000
Message-Id: <20261211-mt7620-dsa-rfc-draft-20261208-v3-0-f01d00695875@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42QTU7DMBBGrxJ5jZF/4sTOCgmJA7BFLBx7pjUiC
 dhuVFT17jgpoqVCguV4xm/efAeSIAZIpKsOJMIcUpjGUsibiritHTdAgy81EUw0XDBNh9w2glG
 fLI3oqI8WM/3u1kKg0lpKg0AK4y0Chv3KfyKPD/fL2wiZjrDP5Pk0kHb9C7i8bFna25DyFD9Wo
 5mvH/+5fOaUUWAWmBOtYby/2ww2vN66aVh3zeKCxtlfNFFoXKNjrjW9Z+qSdjypR3jflcjy14G
 9TUBLfwi5q3hT10IL6bRDlL5nbaOl0k4bz7Cue0SFAqxabh4gJbtm3VXXepC3EJfMFseznSx2a
 KRQplXcMHth9yvwnF6aXBhxuuJxyilI6Z0WDWrz89rjJ/izBgUoAgAA
X-Change-ID: 20261208-mt7620-dsa-rfc-draft-20261208-422f588339fe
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797025021; l=6863;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=HRO7U1Grd87HLxXO1cZhLSmFt/jaaD+cjUFJsCwWSfI=;
 b=jsqcLVkJdqg2jxdEdCvwJWsrGEntRy+xKif1cp9/+3KqVIOMduiTW08R5Y6iQqM9Uy1gkOtxS
 8CCxGtDhSX9BLlvVQ4LDA8GklaBekhbm3LnWBKcIeyWZyjAmsIeg1Fa
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MT7620 carries the switch port in the DMA descriptor. The mtk-oob
tagger and the single Ethernet conduit exchange the port number using
METADATA_HW_PORT_MUX. The integrated switch registers as an MMIO member
of the MT7530 family. It uses a 16-slot VID table and five embedded
10/100 PHYs. The PHY driver uses the package identity to tune them.

This series applies on top of the MT7620 Ethernet RFC v3 [1] and the
MT7620 SoC information patch [2], in that order. Both apply in sequence
to the public mt7620/fe-prereqs-20261208 branch [3]. The cover lists
the base commit and both prerequisite Message-IDs.

The shared MT7530 changes cover MAC/MDIO operations, register and frame
format differences and per-chip counters. Feedback on this split and
the boundary between the tagger and the conduit would be appreciated.

The affected objects built with W=1 and KCFLAGS=-Werror on little-endian
MIPS, arm64 and x86. The MT7530 binding and example passed
dt_binding_check. A kernel with the platform patches and WE826-T2 board
description booted on a WE826-T2 (MT7620A rev 2 ECO 6). All five
embedded PHYs bound to the driver. WAN and LAN1 established 100 Mb/s
full-duplex links and passed bidirectional IPv4 traffic. The switch
forwarded within the same VLAN and isolated ports in different VLANs.
Broadcast ARP requests sent by the standalone WAN and LAN1 interfaces
were observed only on the corresponding external port. LAN1 recovered
after a down/up cycle. In v2, immediately after moving LAN1 back to the
common VLAN, 3/4 and 2/4 initial pings arrived in two runs. A subsequent
100-packet run in each direction passed without loss.
In v3 all four initial pings arrived, as did the following 100 pings in
each direction.

On the same board, uncached reads of SYSC RSTCTRL (0x34) showed that
EPHY_RST (bit 24) was clear before assertion and set immediately after.
It was still set 11.019 ms later and read clear after explicit deassertion.
The delay was used only for this measurement.

OpenAI Codex (GPT-6) assisted with the driver integration, series
preparation and testing.

[1] https://lore.kernel.org/r/20261210-mt7620-ethernet-rfc-20261208-v3-0-f9325975190a@gmail.com
[2] https://lore.kernel.org/r/20261208-mt7620-socinfo-rfc-20261208-v1-1-e33dc826f895@gmail.com
[3] https://github.com/dormancygrace/net-next/tree/mt7620/fe-prereqs-20261208

---
Changes in v3:
- Use the explicit exclusive reset getter in the MMIO probe. Keep the
  embedded PHY reset handle local to mt7620_setup() and explicitly
  assert and deassert the reset line, propagating each error.
- Link to v2: https://patch.msgid.link/20261210-mt7620-dsa-rfc-draft-20261208-v2-0-18fc0c79bd05@gmail.com

Changes in v2:
- Move the PHY driver and its Kconfig entry into the MediaTek directory.
  Use phy_package_init_once(), propagate the shared MDIO result, simplify
  the package match data and keep calibration bounds local to config_init.
- Move the tuning tables to file scope and sort Kconfig by prompt.
- Document the port-number interface and switch-index limit of mtk-oob.
- Rebase on Ethernet RFC v3 and write the MT7620 destination bitmap
  directly to each physical PDMA descriptor, without reading it back.
- Identify the Ethernet and SoC prerequisites for b4.
- Link to v1: https://lore.kernel.org/r/20261208-mt7620-dsa-rfc-draft-20261208-v1-0-e0ae0c27901b@gmail.com

To: Andrew Lunn <andrew@lunn.ch>
To: Heiner Kallweit <hkallweit1@gmail.com>
To: Russell King <linux@armlinux.org.uk>
To: "David S. Miller" <davem@davemloft.net>
To: Eric Dumazet <edumazet@kernel.org>
To: Jakub Kicinski <kuba@kernel.org>
To: Paolo Abeni <pabeni@redhat.com>
To: Daniel Golle <daniel@makrotopia.org>
To: Qingfang Deng <dqfext@gmail.com>
To: SkyLake Huang <SkyLake.Huang@mediatek.com>
To: Matthias Brugger <matthias.bgg@gmail.com>
To: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
To: Vladimir Oltean <olteanv@gmail.com>
To: Willem de Bruijn <willemb@google.com>
To: Simon Horman <horms@kernel.org>
To: "Chester A. Unal" <chester.a.unal@arinc9.com>
To: Felix Fietkau <nbd@nbd.name>
To: Lorenzo Bianconi <lorenzo@kernel.org>
To: Andrew Lunn <andrew+netdev@lunn.ch>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Arınç ÜNAL <arinc.unal@arinc9.com>
To: Landen Chao <Landen.Chao@mediatek.com>
To: Sean Wang <sean.wang@mediatek.com>
To: Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux-kernel@vger.kernel.org
Cc: netdev@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-mediatek@lists.infradead.org
Cc: devicetree@vger.kernel.org

---
Gleb Pesin (8):
      net: phy: add a driver for the MT7620 embedded PHYs
      net: dsa: add a tagger for MediaTek DMA descriptor metadata
      net: ethernet: mtk_eth_soc: carry MT7620 DSA ports in DMA descriptors
      dt-bindings: net: dsa: mediatek,mt7530: add the MT7620 switch
      net: dsa: mt7530: describe register and frame format differences in chip data
      net: dsa: mt7530: select MAC, MDIO and TC operations from chip data
      net: dsa: mt7530: separate counter layouts through statistics operations
      net: dsa: mt7530: add the MT7620 integrated switch

 .../bindings/net/dsa/mediatek,mt7530.yaml          |  50 +-
 MAINTAINERS                                        |   2 +
 drivers/net/dsa/Kconfig                            |   3 +-
 drivers/net/dsa/mt7530-mmio.c                      |   5 +-
 drivers/net/dsa/mt7530.c                           | 848 +++++++++++++++++++--
 drivers/net/dsa/mt7530.h                           |  66 +-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        |  95 ++-
 drivers/net/phy/mediatek/Kconfig                   |  10 +
 drivers/net/phy/mediatek/Makefile                  |   1 +
 drivers/net/phy/mediatek/mt7620-ephy.c             | 171 +++++
 include/net/dsa.h                                  |   2 +
 net/dsa/Kconfig                                    |  11 +
 net/dsa/Makefile                                   |   1 +
 net/dsa/tag_mtk_oob.c                              |  96 +++
 14 files changed, 1275 insertions(+), 86 deletions(-)
---
base-commit: 16442823c8cff3db0768358c89d0f44bff5f2ea5
change-id: 20261208-mt7620-dsa-rfc-draft-20261208-422f588339fe
prerequisite-message-id: 20261210-mt7620-ethernet-rfc-20261208-v3-0-f9325975190a@gmail.com
prerequisite-patch-id: a96d2f299753ed7629faedd63b37d3e91d418af0
prerequisite-patch-id: 06529a380842f0e199b0779263f7d5068e6a077c
prerequisite-patch-id: d598ca743611f59ff72046565d546239bbd9c4e4
prerequisite-message-id: 20261208-mt7620-socinfo-rfc-20261208-v1-1-e33dc826f895@gmail.com
prerequisite-patch-id: 5694f4399e0ea540495bbbf6ddd467fed2e8102a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

