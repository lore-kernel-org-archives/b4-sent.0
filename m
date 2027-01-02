From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net v2 0/3] net: ethernet: mtk_eth_soc: fix stale and
 unbound offloaded flows
Date: Sat, 02 Jan 2027 09:59:44 +0000
Message-Id: <20270102-mtk-ppe-flow-fixes-v2-0-f1dba0cd65bf@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/31OOxKCMBC9CrO1qyQIopX3cCgS2EAUCJNE1GG4u
 wn2dvvevt8CjqwmB5dkAUuzdtqMAfBdAnUnxpZQNwEDT3nBeMZw8A+cJkLVmxcq/SaHRX4qz1J
 lQjUKgnGytD2C7wYjeah+pHvKO9U+xkWZFI5QWjHWXaQkhePgvLA+Fmz5M4/CTjtv7GfbOLMt9
 d+cmWGKx0ayJk+poJKu7SB0v6/NANW6rl+51KHq9AAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798883987; l=2735;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=2klmgGFf9YP5uuH8m5dj9Qs4nUof2gLt9QOzazIVG1U=;
 b=kMlzqrk5BA443LiReWwQMtQD2nhFk5YlCYUYwA1T3IVqguVrQMHMnLaQzzI3nGbCb9OODN6Bx
 Gvp5tYDxQU6DPmXzBMMeVUgKcNUNZ0DVz7bur5HjTYWMju7r3XdeukW
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three fixes for the flowtable offload of mtk_eth_soc.

Patch 1: flows that are still offloaded when the flowtable is deleted
stay in the PPE and in the driver's table, and new flows that reuse
their cookie are rejected.

Patch 2: lastused is computed from a timestamp that was never written
for a flow direction the PPE has not bound. On 32-bit kernels one-way
UDP flows are then removed and added again every few seconds.

Patch 3: a flow that the PPE has aged out is written back as unbound
when its traffic resumes, and stays in software.

The series was compared with net/main on a Zbtlink Z8102AX (MT7981). The
bug of patch 2 needs a 32-bit kernel; it was seen and tested on a
WE826-T2 (MT7620A) with an out-of-tree port of the PPE code to that SoC.
The numbers are in the changelogs. The WED part of patch 1 is only
compile-tested.

Patch 1 works around the flow block being unbound before the flows are
destroyed. Other drivers that keep per-flow state may see the same, so
a fix in the flowtable core might be preferable. Comments welcome.

The patches were written with Claude (claude-fable-5-2,
claude-opus-5-6).

Changes in v2:
- Patch 1: remove leftover flows from the release callback of the block
  instead of on FLOW_BLOCK_UNBIND, so that tc can still destroy its
  filters and keep its offload counters. Track flows in a list per block
  instead of walking the whole table. Cover the WED block callback. Do
  not access PPE registers once the clocks are off. Read the counters of
  a removed flow, so that they are not added to the next one in the slot.
- Patch 2: check the bound state and read the timestamp under ppe_lock.
  Correct the Fixes tag.
- Patch 3: keep the slot of an aged-out entry, so that its last counters
  are still read.
- Update the test results.
- Link to v1: https://lore.kernel.org/r/20261231-mtk-ppe-flow-fixes-v1-0-4db1d50e6e8e@gmail.com

---
Gleb Pesin (3):
      net: ethernet: mtk_eth_soc: remove offloaded flows when their block is unbound
      net: ethernet: mtk_eth_soc: report lastused only for bound flows
      net: ethernet: mtk_eth_soc: do not copy ib1 from an unbound FOE entry

 drivers/net/ethernet/mediatek/mtk_eth_soc.h     |  14 ++-
 drivers/net/ethernet/mediatek/mtk_ppe.c         |  35 ++++++--
 drivers/net/ethernet/mediatek/mtk_ppe.h         |   1 +
 drivers/net/ethernet/mediatek/mtk_ppe_offload.c | 111 +++++++++++++++++-------
 drivers/net/ethernet/mediatek/mtk_wed.c         |  21 +++--
 5 files changed, 135 insertions(+), 47 deletions(-)
---
base-commit: a3aa9c4fb37098bc972a552399045aedb911300c
change-id: 20261231-mtk-ppe-flow-fixes-65789bf3afdf

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

