From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net 0/3] net: ethernet: mtk_eth_soc: fix stale and unbound
 offloaded flows
Date: Thu, 31 Dec 2026 19:04:13 +0000
Message-Id: <20261231-mtk-ppe-flow-fixes-v1-0-4db1d50e6e8e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yVN2Q7CIBD8lWaf3WhprMevGB+ADhYPSlg8kqb/L
 ujb3DOTIHkIHZuZEl5e/BQKaVcN2VGHC9gPhZPaqL5VXcuPfOMYwe4+vdn5D4T77W5/MK7TbnB
 UijHhZ5TeiQIynf+iPM0VNte5GjNawCbpYMcqGRSwlqxTrgd1n5blC1dMgGyhAAAA
X-Change-ID: 20261231-mtk-ppe-flow-fixes-65789bf3afdf
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Pablo Neira Ayuso <pablo@netfilter.org>
Cc: Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 netfilter-devel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798743855; l=1890;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=AFDTl+c319T0rIOs13obBb0kxAZeLVJEFMp+jezd0Ds=;
 b=FnbhcI78k+08nxq9NK/80Grc3uFz34frxfoAMGDdwXdyVRDDXBdIS6DmUfhwqKPkGSGiqgVsW
 R9lnJujBAzKCBYa/udiL/xbt4op/AIgd0ihEZ6UKs3kpW1YvB7rIQ+j
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three fixes for the flowtable offload of mtk_eth_soc. They apply
independently of each other.

Patch 1: flows that are still offloaded when the flowtable is deleted
stay in the PPE and in the driver's table, and new flows that reuse
their cookie are rejected.

Patch 2: lastused is computed from a timestamp that was never written
for a flow direction the PPE has not bound. On 32-bit kernels one-way
UDP flows are then removed and added again every few seconds.

Patch 3: a flow that the PPE has aged out is written back as unbound
when its traffic resumes, and stays in software.

Patches 1 and 3 were compared with and without the change on a
Zbtlink Z8102AX (MT7981), and all three patches were run together
there on net/main. The bug of patch 2 needs a 32-bit kernel; it was
seen and tested on a WE826-T2 (MT7620A) with an out-of-tree port of
the PPE code to that SoC. The numbers are in the changelogs.

Patch 1 works around the flow block being unbound before the flows are
destroyed. Other drivers that keep per-flow state may see the same, so
a fix in the flowtable core might be preferable. Comments welcome.

The patches were written with Claude (claude-fable-5-2).

---
Gleb Pesin (3):
      net: ethernet: mtk_eth_soc: remove offloaded flows when their block is unbound
      net: ethernet: mtk_eth_soc: report lastused only for bound flows
      net: ethernet: mtk_eth_soc: do not copy ib1 from an unbound FOE entry

 drivers/net/ethernet/mediatek/mtk_ppe.c         |  12 ++-
 drivers/net/ethernet/mediatek/mtk_ppe.h         |   2 +
 drivers/net/ethernet/mediatek/mtk_ppe_offload.c | 118 ++++++++++++++++++++++--
 3 files changed, 121 insertions(+), 11 deletions(-)
---
base-commit: 32e1a480465c3651c2afcf064910df15726ba5c6
change-id: 20261231-mtk-ppe-flow-fixes-65789bf3afdf

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

