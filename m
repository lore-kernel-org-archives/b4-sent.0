From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next v2 0/3] net: ethernet: mtk_eth_soc: add
 support for the MT7620A/N frame engine
Date: Wed, 09 Dec 2026 15:54:24 +0000
Message-Id: <20261209-mt7620-ethernet-rfc-20261208-v2-0-e714c1853dd7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OwQ6CMBBEf4Xs2dW2QkFPJiZ+gFfjoZRFaqRoW
 wnG8O9STDx7nNnZefMGT86Qh23yBke98aazkxCLBHSj7IXQVJMGwYTkghXYhlwKhhQacpYCulr
 j71ioImfrLJW0yWCquDuqzTDXn+B42EcvPlkaApy/Af8sr6RDhMRzqTxh6ZTVTbS+uFVNOEUdP
 fwPFsON8aFzr3l9z2fKf0N7jgzTtExFxitJstpdWmVuS921cB7H8QOJWF+tGAEAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796831668; l=3231;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=aqPskxeDaNdvF77r/IbVuPATb1BfjnrnbmKT80V+Q18=;
 b=s7zahL17FWnf3fUBv8S539itYdd00sAPWvJBJXN7jVWAUV086JOvk7R83fatNVcvtTyDf0R8s
 bXI+gzw0enoC0hSCPJWBXKGWjOJ7MAwZ9CCBX6VqUONN4iupolsJLY2
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT7620A and MT7620N use legacy PDMA descriptors and a single MAC
connected to the integrated switch. The switch owns the MDIO bus.
This series describes the frame engine in DT, adds support to
mtk_eth_soc and exposes the twelve clear-on-read CPU GDM1 counters
through ethtool. The driver enables RX checksum offload. TX checksum
and segmentation offloads depend on the silicon revision and are
deferred, along with switch tagging and PPE support.

Feedback on the fixed internal MAC link in the binding and the split
between software interface statistics and the CPU GDM1 counters would
help shape the next revision.

The series applies to the mt7620/fe-prereqs-20261208 branch at:

  https://github.com/dormancygrace/net-next.git

That branch starts at net-next 32f501970f1d. It includes Ho Jie Feng's
PDMA index reset and clock mask fixes (patches 1 and 7 of the RT3883
series [1]), the two PDMA TX fixes posted to net [2], and three local
changes for RX checksum toggling, probe cleanup and MAC removal. Alex
Guo has posted a fix for the overlapping probe cleanup path [3].
These prerequisites are available on the branch for testing.

The driver object builds on little-endian MIPS and arm64 with W=1 and
KCFLAGS=-Werror. The MediaTek Ethernet directory also builds with W=1
under x86 allmodconfig and allyesconfig. The Ethernet binding passes
dt_binding_check and validates the WE826-T2 DTB from the integration
tree. A WE826-T2 (MT7620A rev 2 ECO 6) ran v2 with the integrated
switch and board patches. Both test ports passed IPv4 traffic in both
directions. GDM1 RX/TX packet and byte counters advanced during 100
ICMP echo exchanges. The error counters were unchanged. Traffic also
passed with RX checksumming switched off and back on. A warm restart
returned to OpenWrt with working RX and TX. The tested tree is at [4].

OpenAI Codex assisted with the driver changes, series preparation and
validation.

[1] https://patchwork.kernel.org/series/1233007/
[2] https://patchwork.kernel.org/series/1235858/
[3] https://patchwork.kernel.org/series/1234587/
[4] https://github.com/dormancygrace/net-next/commit/3850d9b9eb39d78576e4cd9c40108ea46e53f1f3

---
Changes in v2:
- Use maxItems: 1 for MT7620 reset-names. The common list already
  specifies "fe" in the first position (Conor Dooley).
- Shorten two comments and wrap the maximum RX length call to address
  the netdev checkpatch warnings.
- Link to v1: https://patch.msgid.link/20261208-mt7620-ethernet-rfc-20261208-v1-0-44b4251d6e6d@gmail.com

---
Gleb Pesin (3):
      dt-bindings: net: mediatek,net: add the MT7620 frame engine
      net: ethernet: mtk_eth_soc: add the MT7620A/N frame engine
      net: ethernet: mtk_eth_soc: expose the MT7620 CPU GDM1 counters

 .../devicetree/bindings/net/mediatek,net.yaml      |  48 ++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        | 346 ++++++++++++++++++++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.h        |   8 +
 3 files changed, 383 insertions(+), 19 deletions(-)
---
base-commit: 16442823c8cff3db0768358c89d0f44bff5f2ea5
change-id: 20261208-mt7620-ethernet-rfc-20261208-8a8703546e95

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

