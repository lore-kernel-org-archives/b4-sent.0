From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next v3 0/3] net: ethernet: mtk_eth_soc: add
 support for the MT7620A/N frame engine
Date: Thu, 10 Dec 2026 16:00:04 +0000
Message-Id: <20261210-mt7620-ethernet-rfc-20261208-v3-0-f9325975190a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OwW7CMBBEfwX53AXbcZykJySkfgBX1INjb4hR4
 4DtRlQo/44dJMSNHmd29s3cSEBvMZDP1Y14nGywo0ui+FgR3St3RLAmacIpl4zTGoZYSU4BY4/
 eYQTfaXgea1VXtCiFxKYkCXH22Nnrgj+Q/dcue/nJ4TWS70cg/LYn1DGX5HOrAkLrldN9th51m
 w4hRT1ewrMsh3sb4uj/lvUTW1r+N3RiQEGIVvCSGYnSbI+Dsj9rPQ7Lrom/wpo3MJ5gWDGhWV0
 WxlSvsHme71Pfc+dlAQAA
X-Change-ID: 20261208-mt7620-ethernet-rfc-20261208-8a8703546e95
To: netdev@vger.kernel.org, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Lorenzo Bianconi <lorenzo@kernel.org>, Felix Fietkau <nbd@nbd.name>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Russell King <linux@armlinux.org.uk>
Cc: devicetree@vger.kernel.org, Ho Jie Feng <hjf3108@gmail.com>, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796918404; l=4627;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=ZY6ByqjdsO3veNWMTkZjxSkQvgTPfqTmwkm8ZKJ5iLY=;
 b=2jiqgRzIBiOSSNfrhRiWfXtagIj3iTBz+ToCnP9qZ4ThPhwQ0ME5NtBE9/Z+iqLsiPQQbCX/S
 yDQcX59GEInD0/YSLPhie92G0gmC8+Kot5swO6tR7Fif2mxvqtzfisp
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT7620A and MT7620N use legacy PDMA descriptors and a single MAC
connected to the integrated switch. The switch owns the MDIO bus.
This series describes the frame engine in DT, adds support to
mtk_eth_soc and reports CPU GDM1 errors and good frame counts. The
conduit uses software traffic counters. TX checksum, segmentation,
switch tagging and PPE are separate work.

The series applies to the mt7620/fe-prereqs-20261208 branch at:

  https://github.com/dormancygrace/net-next.git

That branch starts at net-next 32f501970f1d. It includes Ho Jie Feng's
PDMA index reset and clock mask fixes (patches 1 and 7 of the RT3883
series [1]), the two PDMA TX fixes now in net v2 [2], and three local
changes for RX checksum toggling, probe cleanup and MAC removal. Alex
Guo has posted a fix for the overlapping probe cleanup path [3].
These prerequisites are available on the branch for testing.

On a ZBT WE826-T2 (MT7620A rev 2 ECO 6), the CPU GDM1 destination
read as 7 immediately after an FE reset. Setting just bits 2:0 to 7
stopped unicast, broadcast and multicast delivery. Setting them back
to zero restored all three. No other destination fields were needed.

The Ethernet binding and the WE826-T2 DTB passed schema validation.
The driver object builds with W=1 and KCFLAGS=-Werror on little-endian
MIPS, arm64, x86 allmodconfig and x86 allyesconfig. On the board,
the DSA user ports passed traffic with RX checksum off and on. Closing
and reopening the conduit preserved statistics. Both ports then passed
traffic again. Valid UDP checksums were accepted and bad checksums
advanced both the hardware and link error counts. The FE also rebound
with the conduit up and down. An instrumented build exercised probe
unwind and a retry after reset deassertion failed. Runtime coverage is
limited to MT7620A ECO 6.

OpenAI Codex (GPT-6) assisted with the binding, driver and statistics
changes. It was used to check review comments against the submitted
base, prepare the edits and run builds and board tests.

[1] https://patchwork.kernel.org/series/1233007/
[2] https://patchwork.kernel.org/series/1237192/
[3] https://patchwork.kernel.org/series/1234587/

---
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

To: Andrew Lunn <andrew+netdev@lunn.ch>
To: "David S. Miller" <davem@davemloft.net>
To: Eric Dumazet <edumazet@kernel.org>
To: Jakub Kicinski <kuba@kernel.org>
To: Paolo Abeni <pabeni@redhat.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Matthias Brugger <matthias.bgg@gmail.com>
To: AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
To: Lorenzo Bianconi <lorenzo@kernel.org>
To: Felix Fietkau <nbd@nbd.name>
To: Philipp Zabel <p.zabel@pengutronix.de>
To: Russell King <linux@armlinux.org.uk>
Cc: netdev@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-arm-kernel@lists.infradead.org
Cc: linux-mediatek@lists.infradead.org

---
Gleb Pesin (3):
      dt-bindings: net: mediatek,net: add the MT7620 frame engine
      net: ethernet: mtk_eth_soc: add the MT7620A/N frame engine
      net: ethernet: mtk_eth_soc: report MT7620 CPU GDM1 statistics

 .../devicetree/bindings/net/mediatek,net.yaml      |  55 ++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        | 380 +++++++++++++++++++--
 drivers/net/ethernet/mediatek/mtk_eth_soc.h        |   9 +
 3 files changed, 417 insertions(+), 27 deletions(-)
---
base-commit: 16442823c8cff3db0768358c89d0f44bff5f2ea5
change-id: 20261208-mt7620-ethernet-rfc-20261208-8a8703546e95

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

