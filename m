From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next v4 0/8] net: dsa: mt7530: support the switch
 integrated in MT7620A/N
Date: Sat, 12 Dec 2026 21:38:17 +0000
Message-Id: <20261212-mt7620-dsa-rfc-draft-20261208-v4-0-a2e0513944e9@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42S3WobMRCFX8XsdWU0o39TSqGQB8htyYVWGsUq3
 d10pZiU4HePdpPUjltwL6UZfXPOGT13heZMpdttnruZDrnkaWwH+WnThb0f74nl2M4dctSA3LK
 hGo2cxeLZnAKLs0+V/alKxKSsFcIl6hrjYaaUn1b+9+725ttyN1JlIz3V7u61oTz2PyjUZcpS3
 udSp/n3qugA68P/HH4AxhlxTzygcRz6r/eDzz+3YRrWWQc8owG/RsNGA5sCD8b1katLmjinwTW
 aaLTEIXKunbLmA+34GsRMvx7bAupbXL0vxFp9yHW3sag09yaQitEIz8Eq3QMASrKQotWWTJ+UX
 BIcqBS/bm63+fymwL3re4iDZ8sKPhrtiVOUqbWYeJL2Zd2hr2G/wig5QRSBK+eTlsLGpZ2UsCo
 moZGcNoqC/ksEGKedlsYolFtEgUaYLXALiM5JVAalNCj0xeR/GDkFTXVP82JkSftkRjYzLpggQ
 SU0Nl1Hnv5VmUIe03RBBAaMhIjBok7WqXPi3fH4An6ncpVDAwAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797111502; l=6365;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=tapliZxyBfYZddR6H4/c0raQHOeSCzSREOQ+y+/ULBw=;
 b=9rOgdwFE4Q1XHEgo/U6bLLuRSHUT6BbKfdiEmMBOOzIANtEHOwDnmKPqT5ICOnBBo9mtQ0AZs
 S4MtgcKxCwEBpw0dr3OyD48mcVcP4i8PmsuLrT4CyAhhoe+gAhxHN8M
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MT7620 carries the switch port in the DMA descriptor. The mtk-oob
tagger and the single Ethernet conduit exchange the port number using
METADATA_HW_PORT_MUX. The integrated switch registers as an MMIO member
of the MT7530 family. It uses a 16-slot VID table and five embedded
10/100 PHYs. The PHY driver uses the package identity to tune them.

The shared MT7530 changes cover MAC and MDIO operations, register and
frame format differences and per-chip counters. Feedback on the split
and the interface between the tagger and the conduit would be welcome.

Apply the PDMA fixes [1], the required clocks fix [2] and the probe
cleanup fix [3] to net-next at 82560a7ce5dd. Then apply the MT7620
Ethernet RFC v4 [4] and SoC information patch [5] before this series.

I built the affected objects with W=1 and KCFLAGS=-Werror on
little-endian MIPS, arm64 and x86. Both the MT7530 and Ethernet
bindings and examples passed dt_binding_check. I also built a MIPS
kernel with the platform and WE826-T2 board patches and checked the
board DTB against both bindings.

I booted this series from RAM on a WE826-T2 (MT7620A rev 2 ECO 6)
with the platform and board patches. All five embedded PHYs bound
to the driver. WAN and LAN1 negotiated 100 Mb/s full duplex and
passed IPv4 traffic in both directions. Broadcast ARP requests from
each standalone port appeared only on its own external link. LAN1
recovered after a down/up cycle.

With VLAN filtering enabled, the switch learned both peer addresses
in VLAN 100. Moving LAN1 to VLAN 101 isolated the ports in both
directions. After moving it back, the first four pings passed, then
100 of 100 pings passed in each direction.

OpenAI Codex (GPT-6) assisted with the driver integration, series
preparation and testing.

[1] https://lore.kernel.org/r/20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com
[2] https://lore.kernel.org/r/20261205172152.3142989-8-hjf3108@gmail.com
[3] https://lore.kernel.org/r/179696477524.2232737.1081229942572447236@gmail.com
[4] https://lore.kernel.org/r/20261211-mt7620-ethernet-rfc-20261208-v4-0-9c7c415f278f@gmail.com
[5] https://lore.kernel.org/r/20261208-mt7620-socinfo-rfc-20261208-v1-1-e33dc826f895@gmail.com

---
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
base-commit: 82560a7ce5dd73a01856b11124e81fd868e7bf54
change-id: 20261208-mt7620-dsa-rfc-draft-20261208-422f588339fe
prerequisite-message-id: <20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com>
prerequisite-patch-id: efc6e57c5d10296fe37ff4a0e75e02fdd9f4fc1a
prerequisite-patch-id: 8c2861e231267247e1c92facc4f5a886251e3fe4
prerequisite-patch-id: 95d9279c2fca034932767eb14e44e09f005e6e98
prerequisite-patch-id: ef93eed1059af6438d627de5385df362e9675ec6
prerequisite-message-id: <179696477524.2232737.1081229942572447236@gmail.com>
prerequisite-patch-id: 9cb3729316ed811c6025c3df5c192cab59912daf
prerequisite-message-id: <20261211-mt7620-ethernet-rfc-20261208-v4-0-9c7c415f278f@gmail.com>
prerequisite-patch-id: 79868d6aaa672a5a679ba31d6c9eb426e745df51
prerequisite-patch-id: ceac8d631bbbf584e7c84d62b7a3ef553975c21d
prerequisite-patch-id: a96d2f299753ed7629faedd63b37d3e91d418af0
prerequisite-patch-id: 06529a380842f0e199b0779263f7d5068e6a077c
prerequisite-patch-id: d598ca743611f59ff72046565d546239bbd9c4e4
prerequisite-message-id: <20261208-mt7620-socinfo-rfc-20261208-v1-1-e33dc826f895@gmail.com>
prerequisite-patch-id: 5694f4399e0ea540495bbbf6ddd467fed2e8102a

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

