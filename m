From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net v2 0/8] net: ethernet: mtk_eth_soc: balance resources
 and teardown
Date: Sat, 19 Dec 2026 12:05:09 +0000
Message-Id: <20261219-mtk-eth-resource-fixes-v2-0-0723d5df86db@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNQQ6CMBBFr0Jm7RjaFEVX3MOwgDqFUaGmLURDu
 LulunX53595fwFPjsnDOVvA0cye7RiD3GXwdGT4lboLjBSg/kI/tTfSIWKASHTfjB0hXzcgc3k
 QUigcwh0p9BjP7eQ0YVKhUSW1jWkllcftuWcfrHun+VmkpZ+i+KeYBeZIBZUqOsxJ5VU3NPzYa
 ztAva7rB6czUQ7TAAAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797681915; l=2489;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=QZ2EFxh0Tp0ZRYVJ1/QHI21KcKzfbRU4makIH+RwOMI=;
 b=g73Na2+j0lv1P35nLhI0qboazfKRoxlsJREJLc8pkTpklfp9Ro6wgDfiu05IeFAEcBXmEM49l
 IGnCZYU/pG0A0IFuNVZw688ms3lXV9Y3xfNv3ewtNmeSSmEMt0ZQRqK
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix resource ownership and teardown in mtk_eth_soc after feedback
on v1. The first three patches retain their earlier fixes. Patch 2
also documents its stable prerequisite and the removal path. Five
follow-up fixes address reset work, multi-MAC removal, XDP
program lifetime and TX ownership.

An AI review agent identified the races and open failure. OpenAI
Codex (GPT-6) assisted with the fixes, host reproducer, kernel
tests and this changelog. QEMU used real BPF links on two
synthetic MACs, plus KUnit with real workqueues and lockdep.
The shared ring and fault paths were also checked with host
stubs. MIPS, arm64, x86 allmodconfig and allyesconfig compile,
and sparse reports the same warnings as the baseline.

The WE826-T2 has a NETSYS v1 frame engine. Its RAM kernel was
used for repeated remove and rebind with traffic on the DSA
ports. The native XDP changes apply to NETSYS v2/v3 and had
no matching hardware for a performance or WED client test.
Kernel selftests did not exercise these driver paths.

Patch 2 retains the Tested-by from Piotr Kubik, whose report
covered the same recovery change.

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

 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 184 +++++++++++++++-------------
 drivers/net/ethernet/mediatek/mtk_eth_soc.h |   6 +-
 2 files changed, 100 insertions(+), 90 deletions(-)
---
base-commit: f35ff5412227ea4c0bd0a6f59a5d865ed55a4835
change-id: 20261214-mtk-eth-resource-fixes-f48ebafb2e87

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

