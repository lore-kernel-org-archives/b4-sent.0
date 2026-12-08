From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH RFC net-next 0/3] net: ethernet: mtk_eth_soc: add support
 for the MT7620A/N frame engine
Date: Tue, 08 Dec 2026 15:46:06 +0000
Message-Id: <20261208-mt7620-ethernet-rfc-20261208-v1-0-44b4251d6e6d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z2NSwrCMBRFt1Le2IdptB+dCi7AqThI4q2NYNQkS
 qF07yYWOrzfM1KAtwi0L0by+Npgny6JclWQ6ZW7ge01aZJC1qUULT9iU0vBiD28Q2TfGV7CVrW
 N2FTbGruK0sXLo7PD//5Mp+Mhe3nkMES6zIXw0XeYmCE51iqAtVfO9NmacesOnKoe77DAaJp+T
 QOdmb4AAAA=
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744782; l=2518;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=AJeuFupqG6ht/E3OKjDe/KP810IcY30Q+LKFZTOkhKo=;
 b=qQaRtua4vC17NALG2cptwoI19EuJ5vi2iX5Cm4FNKrf3YLTSE+I+9n/wHO+s4fEstYCHzvFAP
 Lx6esSv5qBpByxlO1QGxil7x15C9mCwhgMTxUXS0UDAMRSYtC8ODdqy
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
tree. Previous traffic and interface lifecycle tests on a WE826-T2
used the full integration tree. Hardware testing of this standalone
revision is pending.

OpenAI Codex assisted with the driver changes, series preparation and
validation.

[1] https://patchwork.kernel.org/series/1233007/
[2] https://patchwork.kernel.org/series/1235858/
[3] https://patchwork.kernel.org/series/1234587/

---
Gleb Pesin (3):
      dt-bindings: net: mediatek,net: add the MT7620 frame engine
      net: ethernet: mtk_eth_soc: add the MT7620A/N frame engine
      net: ethernet: mtk_eth_soc: expose the MT7620 CPU GDM1 counters

 .../devicetree/bindings/net/mediatek,net.yaml      |  49 ++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.c        | 346 ++++++++++++++++++++-
 drivers/net/ethernet/mediatek/mtk_eth_soc.h        |   8 +
 3 files changed, 384 insertions(+), 19 deletions(-)
---
base-commit: 16442823c8cff3db0768358c89d0f44bff5f2ea5
change-id: 20261208-mt7620-ethernet-rfc-20261208-8a8703546e95

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

