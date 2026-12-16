From: Brien Oberstein <coderbri@gmail.com>
Date: Wed, 16 Dec 2026 12:05:53 -0500
Subject: [PATCH net-next v2 1/2] net: ethernet: mtk_eth_soc: enable the PPE
 MIB cache
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-mtk-ppe-mib-counting-v2-1-9c013ce46845@gmail.com>
References: <20261216-mtk-ppe-mib-counting-v2-0-9c013ce46845@gmail.com>
In-Reply-To: <20261216-mtk-ppe-mib-counting-v2-0-9c013ce46845@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797440752; l=4329;
 i=coderbri@gmail.com; h=from:subject:message-id;
 bh=pZRYQkmLFiwP5kQKhJD1dVx+YpT4dO+5yw2SnVTOYeY=;
 b=jYGdfxeURcUvUALPt97/hvUO7YYCLZJeVH+w8yBE4V9EeQKiR4h5lTdxmliAQT1WpCycWRzbx
 QngM7VCSOr0AFyj3+beoad1Bl3F2k8TnBnagxm5aSAYkOFE0DZE1oLW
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
sets bit 0 of this register on every SoC where it counts flows, and
those include every SoC this driver sets up a PPE with accounting for:
MT7622, MT7981, MT7986 and MT7988.

With the cache running, mtk_ppe_stop() has to turn it off, as it does
the entry cache. Otherwise counts still held in the cache outlive the
stop, mtk_ppe_start() sets the enable bit again over a cache that is
still running, and on unbind the cache stays on over a counter table
that is then freed. Switched off at run time, MIB_CACHE_CTL reads 0x6,
bit 2 (MTK_PPE_MIB_CACHE_CTL_FLUSH) set by the hardware, and then 0:
the cache writes itself back as it turns off. The write-back finishes
only while the PPE is enabled: turned off after MTK_PPE_GLO_CFG_EN is
cleared, the cache stays at 0x6 and the wait times out. So once the
PPE is idle, and before it is disabled, clear the enable bit and wait
for bit 2 to clear, and the counts reach the table before anything
can free it. MediaTek's SDK driver never turns this cache off.

The bug was found by an AI coding assistant (Claude) comparing this
driver with MediaTek's SDK driver. It was confirmed by reading the
register back with a loadable module: MIB_CACHE_CTL read 0 on both of
MT7986's PPEs. The latency above was measured by setting and clearing
bit 0 at run time from the same module. With this patch applied,
MIB_CACHE_CTL reads 0x3 on both PPEs (bit 1 is set by the hardware while
the cache runs).

Tested on MT7986 with OpenWrt's 6.12 kernel, with other fixes to this
driver. The disable in mtk_ppe_stop() ran when every frame engine
interface was taken down and brought back up, which stops and starts
the PPEs with no reset between: MIB_CACHE_CTL read 0 on both PPEs while
down, with no timeout, and 0x3 again after. It read 0x3 again after an
FE reset too. Build-tested on net-next (arm64, W=1, no new
warnings). No kernel selftest covers this hardware. The patch and
this message were written with Claude.

Fixes: 3fbe4d8c0e53 ("net: ethernet: mtk_eth_soc: ppe: add support for flow accounting")
Signed-off-by: Brien Oberstein <coderbri@gmail.com>
---
 drivers/net/ethernet/mediatek/mtk_ppe.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/mediatek/mtk_ppe.c b/drivers/net/ethernet/mediatek/mtk_ppe.c
index 244522cb93d1..0601be5a8997 100644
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
 
@@ -1131,6 +1131,17 @@ int mtk_ppe_stop(struct mtk_ppe *ppe)
 	if (mtk_ppe_wait_busy(ppe))
 		return -ETIMEDOUT;
 
+	if (ppe->accounting) {
+		/* the counter cache writes its counts back to the table as it
+		 * turns off, and finishes only while the PPE is enabled
+		 */
+		ppe_clear(ppe, MTK_PPE_MIB_CACHE_CTL, MTK_PPE_MIB_CACHE_CTL_EN);
+		if (readl_poll_timeout(ppe->base + MTK_PPE_MIB_CACHE_CTL, val,
+				       !(val & MTK_PPE_MIB_CACHE_CTL_FLUSH),
+				       20, MTK_PPE_WAIT_TIMEOUT_US))
+			dev_err(ppe->dev, "PPE MIB cache flush timed out");
+	}
+
 	/* disable offload engine */
 	ppe_clear(ppe, MTK_PPE_GLO_CFG, MTK_PPE_GLO_CFG_EN);
 	ppe_w32(ppe, MTK_PPE_FLOW_CFG, 0);

-- 
2.53.0

