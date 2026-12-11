From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next v4 0/5] net: ethernet: mtk_eth_soc: add
 support for the MT7620A/N frame engine
Date: Fri, 11 Dec 2026 22:28:36 +0000
Message-Id: <20261211-mt7620-ethernet-rfc-20261208-v4-0-9c7c415f278f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42RwU7DMAyGX6XqmUyJkzjJhBASEg/AFe2QJu5WR
 LfRZtXQtHcn7RAq4zBucWx/v/37VPbUNdSXy+JUdjQ0fbPb5kDdFWXY+O2aWBNzXAIHFMAta5N
 B4IzShrotJdbVgf0krbeGS62QnC4zYt9R3Rwn/Gv58vw0/o1NWzqmcnUp6A/VG4U0iozpTdOnX
 fc5DTSIqfF/2oNgnClVKdAiImF8XLe+eV+EXTtJDTCHuRswyDAyQgVhtYzRXMPkDCb4DZjMsNp
 J0M5o4bifw84XFzr6OGTz07dXle+J5XzbpGURrARVa+tQW+81cQxVfhBC/idEgVFHEnG0r6W+9
 9PVlsX99a772Ho2jvd7z4o4RVXnEjMz7WE6oE9hM8EoL0AUBdfO16ikjWM5aWl1rCUCOTSaAv4
 ZQhiHDpUxGtQC8shGmoXgVgA4l49lQCkDEufKq/P5C3LI+X2aAgAA
X-Change-ID: 20261208-mt7620-ethernet-rfc-20261208-8a8703546e95
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Russell King <linux@armlinux.org.uk>, Sean Wang <sean.wang@mediatek.com>
Cc: netdev@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Ho Jie Feng <hjf3108@gmail.com>, 
 Alex Guo <alexguo1023@gmail.com>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797028117; l=5035;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=Cxrev49aU86P/SlswS8xQRglQS6EDKEFgwm5d/Myo2U=;
 b=uFRCPsme/3pkNbT/7Tk0RvTqQFMewRIFzbltDFwsRO8rqppFHahcy0XpkSxRgR98JwPkhCra+
 QSm2MRa1Zv1DNCb684wphLxpNvyafIJDvsQ6d+pnmX0WyHh+ADAnJOF
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT7620A/N frame engine uses legacy PDMA descriptors and a single
internal link to the switch. This series adds the DT binding, driver
support and CPU GDM1 statistics. It also makes two fixes that were
previously present only on the RFC test branch visible for review:
honour NETIF_F_RXCSUM and quiesce FE reset work before MAC removal.

The public base is net-next c8324f589658. For hardware testing, apply
the three PDMA fixes [1], the required-clock mask fix [2], and the
probe cleanup fix [3] in that order. The clock fix is a single patch
from the RT3883 series. The five prerequisites are available from the
mailing list; none requires a private branch.

I tested this stack on a ZBT WE826-T2 (MT7620A rev 2 ECO 6) using a
RAM image with the board and DSA patches. Both WAN and LAN1 passed
bidirectional traffic with RX checksum off and on. Good UDP datagrams
arrived and invalid ones were dropped in both modes. The conduit
recovered after unbind/bind with the interface up and down. A separate
instrumented build injected a probe reset error and an open reset
error; the clock enable count was restored and a second open passed
traffic. Both builds used the publicly posted prerequisites above.

OpenAI Codex (GPT-6) assisted with preparation, review and testing.

[1] https://patchwork.kernel.org/series/1237192/
[2] https://lore.kernel.org/r/20261205172152.3142989-8-hjf3108@gmail.com
[3] https://lore.kernel.org/r/179696477524.2232737.1081229942572447236@gmail.com

---
Changes in v4:
- Rebase on current net-next and describe the public prerequisites.
- Use Alex Guo's posted v2 probe cleanup.
- Include the RX checksum feature check and MAC teardown before the
  binding and MT7620 support. Disable and drain the monitor and reset
  workers before unregistering the MACs.
- Link to v3: https://lore.kernel.org/r/20261210-mt7620-ethernet-rfc-20261208-v3-0-f9325975190a@gmail.com

Changes in v3:
- Constrain the interrupt name and rule out unrelated MT7620 resources.
- Use the integrated-switch phylink ops and avoid the NETSYS status
  register on RX. Use the zero-initialized PDMA TX destination.
- Balance clocks and runtime PM on probe failure. Preserve DMA mappings
  until reset succeeds and program the three-bit GDMA1 destination.
- Use standard link and MAC statistics. Keep only the checksum error
  count private and serve statistics readers from the cached totals.
- Link to v2: https://patch.msgid.link/20261209-mt7620-ethernet-rfc-20261208-v2-0-e714c1853dd7@gmail.com

Changes in v2:
- Use maxItems: 1 for MT7620 reset-names. The common list already
  specifies "fe" in the first position (Conor Dooley).
- Shorten two comments and wrap the maximum RX length call to address
  the netdev checkpatch warnings.
- Link to v1: https://patch.msgid.link/20261208-mt7620-ethernet-rfc-20261208-v1-0-44b4251d6e6d@gmail.com

To: Felix Fietkau <nbd@nbd.name>
To: Lorenzo Bianconi <lorenzo@kernel.org>
To: Andrew Lunn <andrew+netdev@lunn.ch>
To: "David S. Miller" <davem@davemloft.net>
To: Eric Dumazet <edumazet@kernel.org>
To: Jakub Kicinski <kuba@kernel.org>
To: Paolo Abeni <pabeni@redhat.com>
To: Matthias Brugger <matthias.bgg@gmail.com>
To: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
To: Russell King <linux@armlinux.org.uk>
To: Sean Wang <sean.wang@mediatek.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Philipp Zabel <p.zabel@pengutronix.de>
Cc: netdev@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-mediatek@lists.infradead.org
Cc: devicetree@vger.kernel.org

---
Gleb Pesin (5):
      net: ethernet: mtk_eth_soc: honour the RX checksum feature flag
      net: ethernet: mtk_eth_soc: let unregister_netdev() stop MACs on removal
      dt-bindings: net: mediatek,net: add the MT7620 frame engine
      net: ethernet: mtk_eth_soc: add the MT7620A/N frame engine
      net: ethernet: mtk_eth_soc: report MT7620 CPU GDM1 statistics

 .../devicetree/bindings/net/mediatek,net.yaml      |  55 ++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        | 421 ++++++++++++++++++---
 drivers/net/ethernet/mediatek/mtk_eth_soc.h        |   9 +
 3 files changed, 433 insertions(+), 52 deletions(-)
---
base-commit: c8324f589658aa5e06cb8aae62324e6616d5de1d
change-id: 20261208-mt7620-ethernet-rfc-20261208-8a8703546e95
prerequisite-message-id: <20261209-mt7620-pdma-net-20261208-v2-0-be0ed4f7627d@gmail.com>
prerequisite-patch-id: efc6e57c5d10296fe37ff4a0e75e02fdd9f4fc1a
prerequisite-patch-id: 8c2861e231267247e1c92facc4f5a886251e3fe4
prerequisite-patch-id: 95d9279c2fca034932767eb14e44e09f005e6e98
prerequisite-patch-id: ef93eed1059af6438d627de5385df362e9675ec6
prerequisite-message-id: <179696477524.2232737.1081229942572447236@gmail.com>
prerequisite-patch-id: 9cb3729316ed811c6025c3df5c192cab59912daf

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

