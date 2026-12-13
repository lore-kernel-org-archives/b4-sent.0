From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next v5 0/6] net: ethernet: mtk_eth_soc: add
 support for the MT7620A/N frame engine
Date: Sun, 13 Dec 2026 00:17:56 +0000
Message-Id: <20261213-mt7620-ethernet-rfc-20261208-v5-0-a301d5ab45d2@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42SzU4rMQyFX6WaNali58dJhdCVrnQfgC1ikUkcO
 ohpe2dCBUJ9dzIDQkNZlKVj+7N9Tt6akYeOx2azemsGPnZjt9/VwFytmrgNuwcWXapxgxItoHS
 iL2RRCi5bHnZcxJCj+Eq64Egqoy1701TEYeDcvcz4u+b239/pbWra8Utp7j8Kxuf2kWOZhkzpb
 TeW/fA6L3SEufF3s48gpNC61WggWbbpz0Mfuqd13PfzqCMuYf4CDCuMCXQEZ1RKdA5TCxjICzB
 VYdkrNJ4MeBnOYXoJgwswXWE+UtRgMpLLS9jpQ9KB/z9XJ8un8G0YWdR835XNyqGxMlBkU69SQ
 db7bAsAqNlBTs46pjYbPXnR8ziG+QtsVtfnwh1SH8S03nfRWpacdK4ltHDgZv4NocTtDOOqBnM
 CaXzIViuXpnI2ypmUlUX2lgxH+2MJIG+91UQG9RpRISlag3SA6H11nlBrQmWXk+9Pp3cFmvmD5
 wIAAA==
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
 linux-mediatek@lists.infradead.org, 
 Nelson Chang <nelson.chang@mediatek.com>, Ho Jie Feng <hjf3108@gmail.com>, 
 Alex Guo <alexguo1023@gmail.com>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797121085; l=5421;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=9FYcnap/eGRpIrVZ/sCZE/mrpXuhwiAiXv2d0YuXY/k=;
 b=X5xo7mEEs3xA3eUYzaKphcCpwNvmr8pTa/MzXXHuY3mQxoW2D+gAopnPeAdXudrZmLatqd/7d
 e7Wg7zffm2wCPpk2RMAYrDUxlx3gFwvzdX0JR0G+1SzLQ7HURSi9CC3
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT7620A/N frame engine uses legacy PDMA descriptors and a single
internal link to the switch. The first three patches address issues in
the shared driver. The last three add the binding, the frame engine
and CPU GDM1 statistics. MT7620 does not use WED, HW LRO or multiple
MACs. I would appreciate feedback on splitting out the shared fixes
and on the teardown ordering on systems with WED clients.

The base is net-next 82560a7ce5dd with the three PDMA fixes [1], the
required-clock mask fix [2] from the RT3883 series and the MAC probe
cleanup [3], in that order. Patch 2 touches the probe paths changed
by [2] and [3], and patch 3 builds on [3].

I booted this series from RAM on a ZBT WE826-T2 (MT7620A rev 2 ECO 6)
with the board patches, SoC support and DSA RFC v4 [4]. LAN1 and WAN
passed bidirectional traffic with RX checksumming off and on. For
each setting the UDP socket received all three valid IPv4 datagrams
and none of the three with a bad checksum. The netdev rx-csum-bad
counter increased by three each time. Repeated ethtool -S reads
returned the switch CPU port counters. The MAC counters remained
stable while the interface was down. A separate diagnostic build
confirmed the RX checksum decision before GRO on the same board.

I unbound the switch, then unbound and rebound the Ethernet driver
with the conduit up and down. Both ports worked after rebinding.
Bridge forwarding, FDB learning and VLAN isolation passed. This board
cannot exercise the shared DMA teardown across multiple MACs, WED
or HW LRO. I did not run kernel selftests.

OpenAI Codex (GPT-6) helped trace the review findings, implement
the driver changes, prepare the commit messages and run the tests.

[1] https://patchwork.kernel.org/series/1237192/
[2] https://lore.kernel.org/r/20261205172152.3142989-8-hjf3108@gmail.com
[3] https://lore.kernel.org/r/179696477524.2232737.1081229942572447236@gmail.com
[4] https://patchwork.kernel.org/series/1241446/

---
Changes in v5:
- Keep RX checksumming enabled for programmed HW LRO flows and check
  the active features before adding a rule.
- Serialize WED hardware lookup with teardown. Publish WED after all
  MACs have registered.
- Unregister all MACs as a group before releasing the IRQs and NAPI.
- Report checksum errors through netdev qstats (rx-csum-bad).
- Describe how the issues were found and what was tested. The LRO,
  WED, multi-MAC and statistics changes follow Sashiko's review.
- Link to v4: https://patch.msgid.link/20261211-mt7620-ethernet-rfc-20261208-v4-0-9c7c415f278f@gmail.com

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

---
Gleb Pesin (6):
      net: ethernet: mtk_eth_soc: honour the RX checksum feature flag
      net: ethernet: mtk_wed: serialize hardware lookup with teardown
      net: ethernet: mtk_eth_soc: unregister the MACs together on removal
      dt-bindings: net: mediatek,net: add the MT7620 frame engine
      net: ethernet: mtk_eth_soc: add the MT7620A/N frame engine
      net: ethernet: mtk_eth_soc: report MT7620 CPU GDM1 statistics

 .../devicetree/bindings/net/mediatek,net.yaml      |  55 ++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        | 545 +++++++++++++++++----
 drivers/net/ethernet/mediatek/mtk_eth_soc.h        |   9 +
 drivers/net/ethernet/mediatek/mtk_wed.c            |  11 +-
 4 files changed, 512 insertions(+), 108 deletions(-)
---
base-commit: 82560a7ce5dd73a01856b11124e81fd868e7bf54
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

