From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next 0/8] net: dsa: mt7530: support the switch
 integrated in MT7620A/N
Date: Tue, 08 Dec 2026 20:33:25 +0000
Message-Id: <20261208-mt7620-dsa-rfc-draft-20261208-v1-0-e0ae0c27901b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z2NwQrCMBBEf6Xs2cU01Vq9Cn6AV/GQpBsboalko
 xRK/92kRY/zZpg3AVNwxHAqJgj0cewGn0K5KcB0yj8IXZsySCHrUooG+3iopcCWFQZrsA3KRvy
 3Oyntvmmq6mgJ0scrkHXj8n+D6+WcmaeInsYI93XAb/0kE7Ml11oxoQ7Kmy6j1bflwThvh8X5s
 8E8fwEqAwjywAAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796762364; l=3522;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=qzONUWN59AJSS74xNTambnLcvqb+mvlPcChqzhvJ7B8=;
 b=6pgHxaru1SxJG0U6MTJbaDEFfZcZ6V7qac1T6It/0wyc+tHN4Hew/uUg9N5rimDw9w0NP+CKK
 jkzUsv7rIWGCPwt7/muPTLLhOxrD7NFM9u/z3268JKhQ6M7FeOWaX2/
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MT7620 carries the switch port in the DMA descriptor. The mtk-oob
tagger and the single Ethernet conduit exchange the port number using
METADATA_HW_PORT_MUX. The integrated switch registers as an MMIO member
of the MT7530 family. It uses a 16-slot VID table and five embedded
10/100 PHYs. The PHY driver uses the package identity to tune them.

Apply the MT7620 SoC information patch on the Ethernet RFC v2 base
at 6a17acad11a4, then apply this series. The linked test tree includes
both prerequisites and the MIPS platform and WE826-T2 board patches.

The shared MT7530 changes cover MAC/MDIO operations, register and frame
format differences and per-chip counters. Feedback on this split and
the boundary between the tagger and the conduit would be appreciated.

The affected switch, PHY, tagger and conduit objects built for
little-endian MIPS and x86 with W=1 and KCFLAGS=-Werror. The switch
binding and its example passed dt_binding_check. A WE826-T2 with an
MT7620A rev 2 ECO 6 ran these patches with board and platform support.
WAN and LAN1 passed bidirectional IPv4 traffic at 100 Mb/s. With VLAN
filtering enabled the switch learned both endpoint MACs, forwarded
within a VLAN and isolated ports in different VLANs. LAN1 recovered
after a down/up cycle. A warm restart restored WAN RX and TX in the
next kernel.

OpenAI Codex assisted with the driver integration, series preparation
and compile checks.

Link: https://lore.kernel.org/netdev/20261208-mt7620-ethernet-rfc-20261208-v1-0-44b4251d6e6d@gmail.com/
Link: https://github.com/dormancygrace/net-next/commit/3850d9b9eb39d78576e4cd9c40108ea46e53f1f3
Link: https://lore.kernel.org/r/20261208-mt7620-socinfo-rfc-20261208-v1-1-e33dc826f895@gmail.com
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
 drivers/net/dsa/mt7530.c                           | 844 +++++++++++++++++++--
 drivers/net/dsa/mt7530.h                           |  68 +-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        |  95 ++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.h        |   1 +
 drivers/net/phy/Kconfig                            |  10 +
 drivers/net/phy/Makefile                           |   1 +
 drivers/net/phy/mt7620-ephy.c                      | 175 +++++
 include/net/dsa.h                                  |   2 +
 net/dsa/Kconfig                                    |  10 +
 net/dsa/Makefile                                   |   1 +
 net/dsa/tag_mtk_oob.c                              |  96 +++
 15 files changed, 1275 insertions(+), 88 deletions(-)
---
base-commit: 168d764e797a65617cfa2bfb9cb8fceda366abf0
change-id: 20261208-mt7620-dsa-rfc-draft-20261208-422f588339fe

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

