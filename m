From: Brien Oberstein <coderbri@gmail.com>
Subject: [PATCH net-next 0/2] net: ethernet: mtk_eth_soc: fix the PPE's
 flow accounting setup
Date: Fri, 11 Dec 2026 13:27:59 -0500
Message-Id: <20261211-mtk-ppe-mib-counting-v1-0-ed2b00f6ffc3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MywqDMBBG4VeRWXfApHihr1K6sMmvHcQxJFEE8
 d0NXX6Lc05KiIJEr+qkiF2SrFpgHhW536ATWHwx2dq2xhrDS545BPAiX3brpll04sb1/dOjGzv
 fUklDxCjHf/smRWbFkelzXTelaH13cAAAAA==
X-Change-ID: 20261211-mtk-ppe-mib-counting-5c883de7f7d6
To: Felix Fietkau <nbd@nbd.name>, Lorenzo Bianconi <lorenzo@kernel.org>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Daniel Golle <daniel@makrotopia.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Brien Oberstein <coderbri@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797013679; l=1567;
 i=coderbri@gmail.com; h=from:subject:message-id;
 bh=QAEvk4gmPOmcf2HHdabgbVn6VF0aBtw+2aPGzo8Mkeg=;
 b=MF7DE/FPv3KbDye2hTHnJch/oeFG5l2m4oJW5gzdI/IpmC4uGLnB+XzTuLuGuI2KLSV+OfcJB
 ApLsfBmkmmPAC+q0j9hK9qy/PR2yZ8/SSDvpcGvF1qYzMBH85JYaz0j
X-Developer-Key: i=coderbri@gmail.com; a=ed25519;
 pk=21O24+mkya41Nqc3fL/I1otkl/+rxkd8PN7Bikxqfh0=
X-Endpoint-Received: by B4 Relay for coderbri@gmail.com/default with auth_id=1844
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes to how mtk_eth_soc sets up the PPE's per-flow counters (MIB),
both dating from the commit that added them, 3fbe4d8c0e53 ("net:
ethernet: mtk_eth_soc: ppe: add support for flow accounting").

Patch 1 turns on the MIB counter cache, which mtk_ppe_start() means to
enable but leaves off. On MT7986 that takes about 150 ns off each packet
the PPE forwards. MT7629 is untested: this driver counts flows there and
MediaTek's own driver does not, so nothing yet shows how its cache
behaves.

Patch 2 sets an entry's MIB counting bit before the write that binds the
entry rather than after it, so no packet forwarded by a newly bound
entry goes uncounted. That race has not been seen.

Neither has a user-visible effect beyond patch 1's latency, hence
net-next. Both were found by an AI coding assistant (Claude) comparing
this driver with MediaTek's SDK driver, and the patches and their
messages were written with it. Each patch says how it was tested.

Daniel, I've included you as the author of 3fbe4d8c0e53. If you have an
MT7629 board, a test of patch 1 there would settle the open question.

---
Brien Oberstein (2):
      net: ethernet: mtk_eth_soc: enable the PPE MIB cache
      net: ethernet: mtk_eth_soc: set MIB counting before a PPE entry binds

 drivers/net/ethernet/mediatek/mtk_ppe.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)
---
base-commit: c8324f589658aa5e06cb8aae62324e6616d5de1d
change-id: 20261211-mtk-ppe-mib-counting-5c883de7f7d6

Best regards,
-- 
Brien Oberstein <coderbri@gmail.com>

