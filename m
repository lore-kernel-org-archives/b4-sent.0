From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net 0/3] net: ethernet: mtk_eth_soc: balance resources on
 open and probe failures
Date: Tue, 15 Dec 2026 00:12:30 +0000
Message-Id: <20261215-mtk-eth-resource-fixes-v1-0-e5e84e87f940@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBQE0KuUWfvBhFKLVxEXTZzYr5hKkopQe
 nfTupw3wyzITMqMc7Mg8aNZp1iDOTR4Jwb97t0FkQXXP+bZPehLZaCKH4d4p+htA3u0nbGmlVd
 5CssodT7NyVP2KwltTzcEZ9mfsK4/+OiPQH8AAAA=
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
 Stanislav Fomichev <sdf@fomichev.me>
Cc: Frank Wunderlich <frank-w@public-files.de>, 
 =?utf-8?q?Ar=C4=B1n=C3=A7_=C3=9CNAL?= <arinc.unal@arinc9.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 John Crispin <john@phrozen.org>, Michael Lee <igvtee@gmail.com>, 
 Stefan Roese <sr@denx.de>, bpf@vger.kernel.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797293553; l=1262;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=lKrpae04TDeciGX6A6ajjyd7HzHcG3rITB5WZbv1WSc=;
 b=fzJsU3vQPPbr0S2KJ3+r2BgoC86TmIdNgzVRqb4oUDaWpBdOK1/OwkpCIedGXh2w9w000fPhM
 rXl3dJ64s6FAOZi5kF2JeJU0zeaWrKlT39gFL3JZe06SRC2VOd/eERg
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A failed open can leave DMA running or stop the shared engine under
a second MAC. Allocate DSA metadata before taking the DMA reference,
then track which MACs own a reference so a second stop is harmless.
The last patch unwinds clock and PM initialization if MT7628 reset
fails during probe.

I built the driver for MIPS, arm64 and x86. Host tests exercised
allocation failures, failed reopens with another MAC up and failed
clock and reset operations using stubs. I have not injected these
errors on multi-MAC or MT7628 hardware.

OpenAI Codex (GPT-6) helped reproduce, fix and test these issues
after independent review with Claude Opus 5.5.

---
Gleb Pesin (3):
      net: ethernet: mtk_eth_soc: allocate DSA metadata before starting DMA
      net: ethernet: mtk_eth_soc: track DMA ownership per MAC
      net: ethernet: mtk_eth_soc: disable clocks on MT7628 reset failure

 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 60 ++++++++++++++++++++---------
 drivers/net/ethernet/mediatek/mtk_eth_soc.h |  2 +
 2 files changed, 44 insertions(+), 18 deletions(-)
---
base-commit: 548a0565220f0d095aa203f03f0c84dd33f5cebc
change-id: 20261214-mtk-eth-resource-fixes-f48ebafb2e87

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

