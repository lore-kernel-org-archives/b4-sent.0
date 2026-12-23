From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net 0/3] net: ethernet: mtk_eth_soc: balance PPE resource
 lifetimes
Date: Wed, 23 Dec 2026 08:51:49 +0000
Message-Id: <20261223-mtk-ppe-fixes-v1-0-a77496249fd8@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWPzW7DIBCEX8XiXFr+gp2oqvoeVQ4LLAltsV3AU
 aUo714g6XFnZ2e+vZKMKWAmh+FKEl5CDstcB/40kDWhD79990FmLOR4F/NmPtGWKhNSFXuG+YQ
 0uCYIJjQXgtFYvui6Iu0JFHfKMzZ57RRrNwYyUpNgtud2FcuoBXtpfixnepG0G2qQJPfOhD9bZ
 SsPmr62S4yhVFa9Ew6A8UlNdg/GGS6V96P0FkCYyXm/R63GFhUxZ+i0h+H1ASs7bCuuvy1bsv/
 UlYNR7hgHL1Fzpt5PEcL3cy1+I8fb7Q95gDS1PQEAAA==
X-Change-ID: 20261220-mtk-ppe-fixes-e54f008f6d40
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Pablo Neira Ayuso <pablo@netfilter.org>, Elad Yifee <eladwf@gmail.com>
Cc: netdev@vger.kernel.org, linux-mediatek@lists.infradead.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798015914; l=2657;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=VXlOuDlBHs1QcRpgMhMq+3MPi7vZSmXlj4PoQ/4GuJg=;
 b=3ELjbeWp2gkWYCVZ9TNtdyl7Srj+qs/IRB4vT+4ZBBNBfcfQoipuCnhqrcXcCMcBm8BdGeT3d
 +EKXEnXz19KAnBKWKD1fi2AQVLYYyLZZ+xWtwmWVcZP2CtYr0qm/odh
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The per-PPE L2 tables, per-device flow cookie table and per-PPE
debugfs directories have different lifetimes. Check creation of the
L2 table, set up the cookie table only once, and remove debugfs
entries and L2 tables after detaching net devices.

This series is based on the eight Ethernet resource fixes in [1].
In particular, its removal path requires the coordinated MAC teardown.
Apply [1] first, then these three patches.

[1] https://lore.kernel.org/r/20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com

These changes use the existing PPE initialization and probe unwind
paths. They are independent of MT7620 support. Testing with a single
PPE does not exercise a second or third PPE or allocation failure.

On a WE826-T2 using a local MT7620 development stack I checked
two removal and rebind cycles with the conduit up and down.
The PPE debugfs directory disappeared and returned in each cycle.
This does not measure memory reclamation.

The rebased series builds with W=1 for ARM64, MIPS and x86
allmodconfig and allyesconfig, including a MIPS configuration
without DSA. Sparse produced the same diagnostics as the
Ethernet prerequisite without these patches.

OpenAI Codex (GPT-6) assisted with the changes and tests.

---
Gleb Pesin (3):
      net: ethernet: mtk_eth_soc: check PPE L2 table initialization
      net: ethernet: mtk_eth_soc: manage the flow cookie table once per device
      net: ethernet: mtk_eth_soc: release PPE tables and debugfs on removal

 drivers/net/ethernet/mediatek/mtk_eth_soc.c     |  1 +
 drivers/net/ethernet/mediatek/mtk_ppe.c         |  5 ++++-
 drivers/net/ethernet/mediatek/mtk_ppe.h         |  2 +-
 drivers/net/ethernet/mediatek/mtk_ppe_debugfs.c |  6 ++++--
 drivers/net/ethernet/mediatek/mtk_ppe_offload.c | 18 ++++++++++++++++--
 5 files changed, 26 insertions(+), 6 deletions(-)
---
base-commit: 1652daa01848c9abdb134ff73fcaa2b8dff9e647
change-id: 20261220-mtk-ppe-fixes-e54f008f6d40
prerequisite-message-id: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
prerequisite-patch-id: 60b1cfe6e8d6b8310738161dda140daa6d257569
prerequisite-patch-id: 952386c6573211e8455cbd75d14fab5e5b780da3
prerequisite-patch-id: aab1d459aa66eb138fc2f8beb79a212e5ecd105e
prerequisite-patch-id: 8e9a7242c0095ecacf028219b3fd3313a9ce84fb
prerequisite-patch-id: 8a608d45ec97f1a7f7f9f2c0d25b10415646ceaa
prerequisite-patch-id: 366364084050f0905e4d7c324dfa3420403e6ccf
prerequisite-patch-id: 1ef168b50b2e7d1c0858a72b06134d398c2fda52
prerequisite-patch-id: 459c6468db44184e1a654c88528e5dc481c2a037

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

