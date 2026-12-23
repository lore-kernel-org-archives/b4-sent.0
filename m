From: Gleb Pesin <dormancygrace@gmail.com>
Date: Wed, 23 Dec 2026 00:34:15 +0000
Subject: [PATCH net v3 6/8] net: ethernet: mtk_eth_soc: update XDP without
 reopening the MAC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-mtk-eth-resource-fixes-v3-6-1d01af3e6104@gmail.com>
References: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
In-Reply-To: <20261223-mtk-eth-resource-fixes-v3-0-1d01af3e6104@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797986055; l=3360;
 i=dormancygrace@gmail.com; s=netdev; h=from:subject:message-id;
 bh=6QW9I3pAFn3rRZ6wYr3O5j+r7s3ElNh+AnStQeHqQeI=;
 b=NMvB9nL+NAW7jwKSvQPW3ILpv+vL4Kx8Tz5vpR0tfZ7JaL0dc3+kz3RA2lTuae128r18XfQaR
 mNn1IA2acFxDUdzAgrUGPUhDdbQ75lN4nf8zmriZFr3rypzO/3TTOqt
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=A9dcnfxBrYDlj5dPQTucdRt6lwNSvfpq1s18faLUrSk=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/netdev with auth_id=1799
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The page pool is shared by the MACs. mtk_xdp_setup() stops and
reopens one MAC when enabling or disabling XDP because the pool
DMA direction depends on the presence of a program. If reopen
fails, IFF_UP remains set while that MAC has no DMA ownership.
A sibling MAC can keep the shared ring alive and wake that
port's TX queue. If the last MAC later closes, XDP redirect
may still reach an already freed ring.

Create page pools with bidirectional DMA mapping from the start
on NETSYS v2/v3. Program changes can then use RCU replacement
without stopping either MAC. Reject native XDP on devices
without a page pool. Detach succeeds even if the device has
subsequently changed MTU or HWLRO state.

An AI code review agent reported the half-open state. OpenAI
Codex (GPT-6) confirmed it with a failing-reopen stub and
IFF_UP still set. A QEMU test with real BPF links attached,
updated and detached programs while two synthetic MACs were
up. After this change no stop or reopen occurred. The test
used fake MAC hardware, and kernel selftests did not cover
this driver. No NETSYS v2/v3 hardware was available. Using
bidirectional DMA for ordinary RX traffic needs hardware
performance testing.

Fixes: 7c26c20da5d4 ("net: ethernet: mtk_eth_soc: add basic XDP support")
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_eth_soc.c | 27 +++++----------------------
 1 file changed, 5 insertions(+), 22 deletions(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_eth_soc.c b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
index 5fb4631b2a4d..f8d36e0271d3 100644
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -1918,14 +1918,14 @@ static struct page_pool *mtk_create_page_pool(struct mtk_eth *eth,
 		.pool_size = size,
 		.nid = NUMA_NO_NODE,
 		.dev = eth->dma_dev,
+		/* A sibling MAC can enable XDP_TX while this pool is live. */
+		.dma_dir = DMA_BIDIRECTIONAL,
 		.offset = MTK_PP_HEADROOM,
 		.max_len = MTK_PP_MAX_BUF_SIZE,
 	};
 	struct page_pool *pp;
 	int err;
 
-	pp_params.dma_dir = rcu_access_pointer(eth->prog) ? DMA_BIDIRECTIONAL
-							  : DMA_FROM_DEVICE;
 	pp = page_pool_create(&pp_params);
 	if (IS_ERR(pp))
 		return pp;
@@ -3815,35 +3815,18 @@ static int mtk_xdp_setup(struct net_device *dev, struct bpf_prog *prog,
 	struct mtk_mac *mac = netdev_priv(dev);
 	struct mtk_eth *eth = mac->hw;
 	struct bpf_prog *old_prog;
-	bool need_update;
 
-	if (eth->hwlro) {
-		NL_SET_ERR_MSG_MOD(extack, "XDP not supported with HWLRO");
+	if (prog && (eth->hwlro || !mtk_page_pool_enabled(eth))) {
+		NL_SET_ERR_MSG_MOD(extack, "XDP unavailable on this device");
 		return -EOPNOTSUPP;
 	}
 
-	if (dev->mtu > MTK_PP_MAX_BUF_SIZE) {
+	if (prog && dev->mtu > MTK_PP_MAX_BUF_SIZE) {
 		NL_SET_ERR_MSG_MOD(extack, "MTU too large for XDP");
 		return -EOPNOTSUPP;
 	}
 
-	need_update = !!eth->prog != !!prog;
-	if (netif_running(dev) && need_update)
-		mtk_stop(dev);
-
 	old_prog = rcu_replace_pointer(eth->prog, prog, lockdep_rtnl_is_held());
-
-	if (netif_running(dev) && need_update) {
-		int err;
-
-		err = mtk_open(dev);
-		if (err) {
-			rcu_assign_pointer(eth->prog, old_prog);
-
-			return err;
-		}
-	}
-
 	if (old_prog)
 		bpf_prog_put(old_prog);
 

-- 
2.53.0

