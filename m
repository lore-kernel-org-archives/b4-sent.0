From: Brien Oberstein <coderbri@gmail.com>
Date: Fri, 11 Dec 2026 13:28:00 -0500
Subject: [PATCH net-next 1/2] net: ethernet: mtk_eth_soc: enable the PPE
 MIB cache
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-mtk-ppe-mib-counting-v1-1-ed2b00f6ffc3@gmail.com>
References: <20261211-mtk-ppe-mib-counting-v1-0-ed2b00f6ffc3@gmail.com>
In-Reply-To: <20261211-mtk-ppe-mib-counting-v1-0-ed2b00f6ffc3@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797013679; l=2587;
 i=coderbri@gmail.com; h=from:subject:message-id;
 bh=xUMWevq7lwxHi4T/6i3Bolylf3jKA3lFAp0w4hUGSEk=;
 b=IF3vUsUuWxi8G6/2iN+FmpACGXjXaS58Pcg2dT5MV+YzAWfvHfWQnyH5ak4apK/vVTPj9rc4n
 asOSQ1tEF7EBH6ZNPZttXbtn55S/nKp3+SrmosukR+6849kld9EJgXq
X-Developer-Key: i=coderbri@gmail.com; a=ed25519;
 pk=21O24+mkya41Nqc3fL/I1otkl/+rxkd8PN7Bikxqfh0=
X-Endpoint-Received: by B4 Relay for coderbri@gmail.com/default with auth_id=1844
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mtk_ppe_start() means to enable the MIB counter cache, but it passes
MTK_PPE_MIB_CFG_RD_CLR, bit 1 of MIB_CFG, as the value to set in
MIB_CACHE_CTL under the mask of bit 0, its enable bit. The update clears
the enable bit, and bit 1 does not stay set, so the cache has been off
on every SoC with flow accounting since accounting was added.

With the cache off, each packet the PPE forwards takes about 150 ns
longer. On MT7986, a UDP flow routed through the PPE and timed with the
receiving NIC's hardware timestamps took a median 34.262 us with the
cache off and 34.109 us with it on, and every percentile from p10 to p99
moved by 125 to 300 ns. The forwarding rate (tested up to 0.7 Mpps) did
not change, and a flow's packet count stayed exact with the cache on.

Set MTK_PPE_MIB_CACHE_CTL_EN, as intended. MediaTek's own SDK driver
sets bit 0 of this register on every SoC where it counts flows. That
does not include MT7629, where this driver counts flows and MediaTek's
does not, so on MT7629 this enables a cache the vendor driver has not
been seen to use. It is untested there.

The bug was found by an AI coding assistant (Claude) comparing this
driver with MediaTek's SDK driver. It was confirmed by reading the
register back with a loadable module: MIB_CACHE_CTL read 0 on both of
MT7986's PPEs. The latency above was measured by setting and clearing
bit 0 at run time from the same module. With this patch applied,
MIB_CACHE_CTL reads 0x3 on both PPEs (bit 1 is set by the hardware while
the cache runs).

Tested on MT7986 with OpenWrt's 6.12 kernel, where this patch has run
with other fixes to this driver; build-tested on net-next (arm64, W=1,
no new warnings). No kernel selftest covers this hardware. The patch and
this message were written with Claude.

Fixes: 3fbe4d8c0e53 ("net: ethernet: mtk_eth_soc: ppe: add support for flow accounting")
Signed-off-by: Brien Oberstein <coderbri@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index 244522cb93d1..962d8ab2b216 100644
--- a/drivers/net/ethernet/mediatek/mtk_ppe.c
+++ b/drivers/net/ethernet/mediatek/mtk_ppe.c
@@ -1098,7 +1098,7 @@ void mtk_ppe_start(struct mtk_ppe *ppe)
 		ppe_m32(ppe, MTK_PPE_MIB_CFG, MTK_PPE_MIB_CFG_RD_CLR,
 			MTK_PPE_MIB_CFG_RD_CLR);
 		ppe_m32(ppe, MTK_PPE_MIB_CACHE_CTL, MTK_PPE_MIB_CACHE_CTL_EN,
-			MTK_PPE_MIB_CFG_RD_CLR);
+			MTK_PPE_MIB_CACHE_CTL_EN);
 	}
 }
 

-- 
2.53.0

