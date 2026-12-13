From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next v5 0/8] net: dsa: mt7530: support the switch
 integrated in MT7620A/N
Date: Sun, 13 Dec 2026 23:44:49 +0000
Message-Id: <20261213-mt7620-dsa-rfc-draft-20261208-v5-0-04f79bebed10@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42S3W7bMAyFXyXw9RRQ1H8wDAUG7AF6W/RClqjGw
 2y3lhq0KPLuld128dIB6aVM+uM5h3xpMk0d5Wa3eWkmOnS5G4f6UN82Tdj74Y5YF+u7QUDNESz
 ri9EILGbPphRYnHwq7G9VIiZlrRAuUVMZ9xOl7mnh3zTXv37O3wYqbKCn0ty+NeTH9jeFMk+Zy
 /sul3F6XhQd+PLjF4cfOANG4AkCGge8vbrrffdnG8Z+mXXAFY3DJRpWGrcpQDCujaDOaWJN45d
 ootIS8AignbLmE02uaXiJJivNI4HiwklJbk07vsU60cNjXWd5D7/1mVit913ZbbwSLVVL3LQof
 QhCBgdYQZYHbVRyPnkNSs/76Clnv9zBbvP9XYH70Hcfe8/mhf4bW0tAUabaYuJJ2o/lInwJ+wV
 GyQmiyEHVcVoKG+d2UsKqmIRGclUKhc8iuHHaaWmMQrlFFGiE2XKwHNE5icpUJwaFPpv8HyNcf
 BihsqdpNjKnfTKj5pxFXZvyrVQRLyNPV5rH0A1pPCNyxhkJEYNFnaxTa+Lt8fgKLFBr0JEDAAA
 =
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205491; l=7472;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=bD9Y68BsumAOW4RSJCUTdPXiPl+MjtkGQU2qtu3MbfI=;
 b=7Suzpg8MG5BLbmF6uy9qdz/cTl36M1oSYXSNLtpkzSxPVJU276bYpXn+6QK1SlZd+isRJVs/Z
 yGs+PQcxn3GBYO+e1EcU5J0cE7NhuDd2O6UVGYbFmdffAyJntZNcfY+
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT7620 frame engine and switch carry the port number in a DMA
descriptor. The mtk-oob tagger passes it to and from the conduit in
METADATA_HW_PORT_MUX. The integrated switch is an MMIO member of the
MT7530 family with a 16-slot VID table and five embedded 10/100 PHYs.

The switch link interrupt follows the forced MAC state. On WE826-T2
the interrupt count stayed unchanged during a six-second loss of
carrier with the MAC forced up. Polling the PHYs through phylib lets
phylink apply negotiated or manual pause settings while still tracking
the physical link. Feedback on this choice and the interface between
the tagger and the conduit would be welcome.

Apply the PDMA fixes [1], required clock mask fix [2] and MAC probe
cleanup [3] to net-next at a53bed0517b2, followed by Ethernet RFC v5 [4]
and the SoC information patch [5].

The affected objects built with W=1 and KCFLAGS=-Werror on little-endian
MIPS, arm64 and x86. The switch binding and the WE826-T2 DTB passed
validation. Hardware testing used the board and platform patches in
addition to this series on MT7620A rev 2 ECO 6. MT7620N remains untested
with this series.

All five PHYs bound. WAN and LAN1 negotiated 100 Mb/s full duplex with
symmetric pause. A link cycle on the peer dropped and restored carrier.
At 100 Mb/s a PAUSE frame for 24576 quanta delayed ping replies by about
125 ms with RX pause enabled. With RX pause disabled the maximum RTT
was below 1 ms. During forwarding from a 100 Mb/s port to a 10 Mb/s
port, the ingress MAC reported TX_PAUSE_EVENT only with TX pause enabled.

Standalone ports sent ARP requests on the expected links. The switch
learned both addresses in VLAN 100. Moving LAN1 to VLAN 101 isolated
the ports in both directions. After rejoining, the first four pings
and two runs of 100 pings in each direction passed.

OpenAI Codex (GPT-6) assisted with the implementation, tests, review
and changelogs. The v5 changes address Sashiko's review of v4.

[1] https://lore.kernel.org/r/20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com
[2] https://lore.kernel.org/r/20261205172152.3142989-8-hjf3108@gmail.com
[3] https://lore.kernel.org/r/179696477524.2232737.1081229942572447236@gmail.com
[4] https://lore.kernel.org/r/20261213-mt7620-ethernet-rfc-20261208-v5-0-a301d5ab45d2@gmail.com
[5] https://lore.kernel.org/r/20261208-mt7620-socinfo-rfc-20261208-v1-1-e33dc826f895@gmail.com

---
Changes in v5:
- Retry PHY package tuning after a failed MDIO access.
- Unshare the skb header before replacing its destination.
- Avoid a second DSA pointer lookup in the DMA path and guard OOB
  metadata handling with the tagger configuration.
- Describe the reset lines and tighten the switch binding.
- Select the tagger in Kconfig, omit unsupported C45 operations and
  manage the internal bus across DSA teardown and setup.
- Use phylib polling with the common phylink MAC callbacks.
- Read packed counters once, poll active ports, stop the worker at
  shutdown and avoid exposing duplicate user port statistics.
- Reject port 5, unsupported EEE and mirroring to the source port.
- Build on Ethernet RFC v5.
- Link to v4: https://lore.kernel.org/r/20261212-mt7620-dsa-rfc-draft-20261208-v4-0-a2e0513944e9@gmail.com

Changes in v4:
- Use tag protocol ID 39 in patch 2. Commit 96a7c38bfe06 assigned
  ID 38 to Renesas RZ/T2H ETHSW before v3 was posted.
- Rebase on net-next with Ethernet RFC v4 and list all prerequisites.
- Link to v3: https://patch.msgid.link/20261211-mt7620-dsa-rfc-draft-20261208-v3-0-f01d00695875@gmail.com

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

 .../bindings/net/dsa/mediatek,mt7530.yaml          |  58 +-
 MAINTAINERS                                        |   2 +
 drivers/net/dsa/Kconfig                            |  15 +-
 drivers/net/dsa/mt7530-mmio.c                      |  14 +-
 drivers/net/dsa/mt7530.c                           | 826 +++++++++++++++++++--
 drivers/net/dsa/mt7530.h                           |  64 +-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        |  88 ++-
 drivers/net/phy/mediatek/Kconfig                   |  10 +
 drivers/net/phy/mediatek/Makefile                  |   1 +
 drivers/net/phy/mediatek/mt7620-ephy.c             | 173 +++++
 include/net/dsa.h                                  |   2 +
 net/dsa/Kconfig                                    |  11 +
 net/dsa/Makefile                                   |   1 +
 net/dsa/tag_mtk_oob.c                              | 105 +++
 14 files changed, 1271 insertions(+), 99 deletions(-)
---
base-commit: a53bed0517b24acc34c90244e81c675f9afa6056
change-id: 20261208-mt7620-dsa-rfc-draft-20261208-422f588339fe
prerequisite-message-id: <20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com>
prerequisite-patch-id: efc6e57c5d10296fe37ff4a0e75e02fdd9f4fc1a
prerequisite-patch-id: 8c2861e231267247e1c92facc4f5a886251e3fe4
prerequisite-patch-id: 95d9279c2fca034932767eb14e44e09f005e6e98
prerequisite-patch-id: ef93eed1059af6438d627de5385df362e9675ec6
prerequisite-message-id: <179696477524.2232737.1081229942572447236@gmail.com>
prerequisite-patch-id: 9cb3729316ed811c6025c3df5c192cab59912daf
prerequisite-message-id: <20261213-mt7620-ethernet-rfc-20261208-v5-0-a301d5ab45d2@gmail.com>
prerequisite-patch-id: e8c2ea64e3712b6c76fe0a28d51f90879013f91e
prerequisite-patch-id: 1605ab8559b98bfb38f16963e3fa387c6e414fb5
prerequisite-patch-id: 17e5bfee8d17091e01fef9de55ca10d97c75bc73
prerequisite-patch-id: a96d2f299753ed7629faedd63b37d3e91d418af0
prerequisite-patch-id: 1c6b1ecbc390e71261778cf0f814b8d9355c63cf
prerequisite-patch-id: 106b83e061d42e8e9bd3462a753e1ee7eedefc9f
prerequisite-message-id: <20261208-mt7620-socinfo-rfc-20261208-v1-1-e33dc826f895@gmail.com>
prerequisite-patch-id: 5694f4399e0ea540495bbbf6ddd467fed2e8102a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

