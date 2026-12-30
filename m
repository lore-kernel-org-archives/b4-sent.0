From: Gleb Pesin <dormancygrace@gmail.com>
Subject: [PATCH net 0/2] net: ethernet: mtk_eth_soc: fix clock and reset
 work teardown
Date: Wed, 30 Dec 2026 22:29:13 +0000
Message-Id: <20261230-mtk-eth-reset-fixes-v1-0-6c2f84c7ce3a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWN2wrCMBBEf6Xss4tNC6X4K+JDsk7tekklG0Uo/
 XcTfZzLmVnJkBRGh2alhLeaLrEIt2tIZh8vYD0XTV3bDa7rW37kGyPPnGDIPOkHxoOEMYy9F+e
 ECvlM+AUFPFJEptPftFe4QnLdq7XgDRySjzJXa5kmFfX3fSG4ftG2fQEBK1bEoAAAAA==
X-Change-ID: 20261230-mtk-eth-reset-fixes-6cb8b83ac11c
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798669755; l=2222;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=A5DdqvA0n/hqvIb5i+e2biUYhxowTwEQEyCRg35N/F0=;
 b=aH48rqSNt51Uu3jUJxP/lTifn/7g6qkVXoWxjB3mgSAlfHi0T7mOiZplr2o/tWMSNp1TFgM8U
 usCQS7jTWpeBr3AXlDfcC2fYEhuaNN5OjjRFoy9FjZ9KoaBH+XX7lJ7
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These two fixes were patches 3 and 4 of "net: ethernet: mtk_eth_soc:
balance resources and teardown" v3. Jakub asked to send them on their
own if they do not depend on the first two patches of that series.
They do not: both apply to net without the rest and build there for
arm64 and MIPS with W=1.

Patch 1 disables the clocks again when the MT7628 reset fails in
mtk_hw_init(). Patch 2 drains the DMA monitor and the reset worker
before the netdevs are freed, in remove and in the failed-probe path.

The code is unchanged from v3. The AI review of v3 raised nothing on
these two patches. Patch 2 has a longer commit message: a note for
stable about disable_work_sync(), and what was run on hardware.

Testing: on a Zbtlink ZBT-Z8102AX (MT7981B, two MACs), with only
these two patches on net, five resets under traffic, ten unbinds
right after a reset and 50 unbind/bind cycles completed. The kernel
without the patches also completed them, so the race of patch 2 was
not reproduced and the run only shows that nothing regressed. Both
kernels still print the unbind warnings that the rest of the series
fixes. The same steps were clean with the full series. On a ZBT
WE826-T2 (MT7620A) unbind right after a TX timeout passed with the
full series. Patch 1 only affects MT7628 and was only build-tested.

The remaining six patches of that series depend on patch 2 and will
follow as v4 once these are applied.

Claude assisted with splitting these patches out of the larger series,
the commit message of patch 2 and the build tests. OpenAI Codex (GPT-6)
assisted with the original patches, as their commit messages say.

Link to v3: https://lore.kernel.org/r/20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com

---
Gleb Pesin (2):
      net: ethernet: mtk_eth_soc: disable clocks on MT7628 reset failure
      net: ethernet: mtk_eth_soc: drain reset work before teardown

 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 25 +++++++++++++++++--------
 1 file changed, 17 insertions(+), 8 deletions(-)
---
base-commit: a522a9955927556602df5ed2d8be68cd72531f16
change-id: 20261230-mtk-eth-reset-fixes-6cb8b83ac11c

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

