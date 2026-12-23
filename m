From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net v3 0/8] net: ethernet: mtk_eth_soc: balance resources
 and teardown
Date: Wed, 23 Dec 2026 00:34:09 +0000
Message-Id: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XQwZLCIAwG4Fdxct64JbZaPe17OB6ABptdW3YAO
 7vj9N2l6MGLR37Il4QbRA7CEQ6rGwSeJIof82HzsYLfwE7+yt0RRk5weoTxar7ZphwD5MT2ejw
 zSrcEVNFWkapxSD/Iqcf83F+DZSwUurplo50hbndLcS8x+fBf2k+qdHoSzTtiUlghN9zW2XD7u
 vo6D1oua+uHMuFEr8z+LUOZqXa06ZrOtdvOvDJzdoyOjCbo0fbLZt45saIvn/knUBERzPMd1qz
 84T4BAAA=
X-Change-ID: 20261214-mtk-eth-resource-fixes-f48ebafb2e87
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Russell King <linux@armlinux.org.uk>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, 
 Jesper Dangaard Brouer <hawk@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Stanislav Fomichev <sdf@fomichev.me>, Sean Wang <sean.wang@mediatek.com>
Cc: Frank Wunderlich <frank-w@public-files.de>, 
 =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 John Crispin <john@phrozen.org>, Michael Lee <igvtee@gmail.com>, 
 Stefan Roese <sr@denx.de>, bpf@vger.kernel.org, 
 Piotr Kubik <piotr@kubik.pl>, Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797986055; l=2714;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=EioN8apVWg1fp7B9dQpctyVvCacBMsTNshRCad6cDKA=;
 b=/7/m6Hte/4zJsIr5hogh69nmIa0nFwaz6IbdGkF4ezQSBf/RcBCnxDCeumdvD3KVzW77PNH/E
 y1CI+ayzLz5AtWNpdEF/CvC5vJGvYBYnlI8sZ+XJtwvbhWdomWYA1vF
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix error recovery and removal with shared DMA rings. Allocate DSA
metadata before DMA starts, account for each MAC's ownership, unwind
clocks on failure and drain reset work. Close the MACs together and
replace XDP programs per MAC without reopening devices.

Patch 8 keeps a failed MAC off the shared ring. In v3 the completion
path checks for stopped queues before taking the lock. The XDP path
rejects a busy ring early and rechecks under the lock.

I tested with two synthetic MACs, BPF links and KUnit under QEMU
with lockdep. I also used a WE826-T2 RAM image with local MT7620
support. This hardware cannot exercise native NETSYS v2/v3 XDP.
I have no hardware XDP performance or WED client results.

An AI review agent identified issues with recovery and locking.
OpenAI Codex (GPT-6) assisted with the fixes, tests and changelog.

Changes in v3:
- Rebase on net after 4b307e743f96. Keep notifier teardown in
  mtk_free_dev() and queue registered MACs in one RTNL section.
- Skip page_lock on TX completions with no active stopped queue.
- Pair stop and completion barriers and recheck before wakeup.
- Restore an early XDP busy check before the locked check.
- Correct the reference to patch 1 in the second commit message.
- Link to v2: https://lore.kernel.org/r/20261219-mtk-eth-resource-fixes-v2-0-0723d5df86db@gmail.com

Changes in v2:
- Clarify the stable prerequisite for DMA ownership tracking.
- Drain reset work before unregistering the frame engine.
- Close all MACs before the first ndo_uninit.
- Remove XDP stop/reopen and scope the XDP program to each MAC.
- Gate TX and XDP redirect on the MAC's DMA ownership.
- Link to v1: https://lore.kernel.org/r/20261215-mtk-eth-resource-fixes-v1-0-e5e84e87f940@gmail.com

---
Gleb Pesin (8):
      net: ethernet: mtk_eth_soc: allocate DSA metadata before starting DMA
      net: ethernet: mtk_eth_soc: track DMA ownership per MAC
      net: ethernet: mtk_eth_soc: disable clocks on MT7628 reset failure
      net: ethernet: mtk_eth_soc: drain reset work before teardown
      net: ethernet: mtk_eth_soc: unregister MACs together on removal
      net: ethernet: mtk_eth_soc: update XDP without reopening the MAC
      net: ethernet: mtk_eth_soc: keep XDP programs per MAC
      net: ethernet: mtk_eth_soc: gate TX on per-MAC DMA ownership

 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 214 ++++++++++++++++------------
 drivers/net/ethernet/mediatek/mtk_eth_soc.h |   6 +-
 2 files changed, 124 insertions(+), 96 deletions(-)
---
base-commit: 1652daa01848c9abdb134ff73fcaa2b8dff9e647
change-id: 20261214-mtk-eth-resource-fixes-f48ebafb2e87

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

