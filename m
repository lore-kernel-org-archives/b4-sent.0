From: Maksim Kukuruza <cyeteam@proton.me>
Date: Sat, 12 Dec 2026 00:31:25 +0400
Subject: [PATCH net 2/9] net: wwan: t7xx: Move on from a TX slot that has
 no skb
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-t7xx-fm350-s1-v1-2-733ff4626976@proton.me>
References: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
In-Reply-To: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Maksim Kukuruza <cyeteam@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021083; l=3844;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=zHkUk6hopHad5IJ9VEL3LRX1spyTaiYYPi/cG9fvKl8=;
 b=RAoKekG/r++NaDsGsmPk3Gi6rsG2SNOchYD9GJo9tUzhpEorv9kzvrQmzuNtAIGk05+Cz50PP
 gyXC20UQOp1Ba/yrXBo0HpNX5HbUcz5AM4szg3V9jHvLeeGsGmlfoxO
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When t7xx_dpmaif_release_tx_buffer() finds a last payload DRB without an
skb, it logs an error and continues the loop. Because the continue skips
the index update and the budget increment at the bottom of the loop, the
next iteration looks at the same slot again. Each pass unmaps the same
buffer again and prints the same error until the release count runs out,
and the slot's budget is never returned.

A slot's skb is cleared when the slot is released, after its buffer has
been unmapped. So a payload DRB without an skb has nothing left to
unmap, and unmapping its address again can tear down an IOVA that now
belongs to another buffer.

That fits what the stock driver did on my machine on 2026-11-24. At
18:12:24, in a burst of these errors with unmap warnings, the IOMMU
reported two read faults from the modem, at 0xcfaad140 and 0xcca38040.

Skip the unmap for such a slot, log the error rate limited, and go on to
the next slot. With patch 1 applied the release loop no longer runs when
rel_cnt is 0, so this patch is a safety net if the software and hardware
indices ever disagree.

I found this by reading the code with an AI assistant, Claude, while
looking into the bursts of "DRB check fail, invalid skb" errors that the
stock driver printed on my machine. A burst of identical lines with
repeated unmap warnings fits one slot being looked at over and over. I
validated the fix with fault injection in an out-of-tree debug build,
where a module parameter freed and cleared the skb of one slot inside
the release loop, just before the check. With the fix the driver logged
one error and moved on, ping through the modem kept 0% loss, and 8000
flood pings right after went through without a TX timeout. I didn't run
the injection without the fix.

Claude Opus 5.5, running in Claude Code, wrote this patch and this
message.

Tested on an ASUS VivoBook S14 M433IA (Ryzen 5 4500U) with a Fibocom
FM350-GL (14c3:4d75, subsystem 1cf8:3502, firmware 29.23.30) that is the
5G uplink of a home router. Moving on from the slot has run there out of
tree since 2026-11-25. That build avoids the second unmap in a different
way, by clearing data_len after the unmap. This exact patch was only
build-tested on net, and no kernel selftests cover this driver.

Fixes: d642b012df70 ("net: wwan: t7xx: Add data path interface")
Cc: stable@vger.kernel.org
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c | 16 ++++++++--------
 1 file changed, 8 insertions(+), 8 deletions(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
index 63a828a78d0a..1e595282519c 100644
--- a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
+++ b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
@@ -99,18 +99,18 @@ static unsigned int t7xx_dpmaif_release_tx_buffer(struct dpmaif_ctrl *dpmaif_ctr
 		cur_drb = drb_base + cur_idx;
 		if (FIELD_GET(DRB_HDR_DTYP, le32_to_cpu(cur_drb->header)) == DES_DTYP_PD) {
 			cur_drb_skb = drb_skb_base + cur_idx;
-			if (!cur_drb_skb->is_msg)
+			/* A slot without an skb has been unmapped already */
+			if (!cur_drb_skb->is_msg && cur_drb_skb->skb)
 				dma_unmap_single(dpmaif_ctrl->dev, cur_drb_skb->bus_addr,
 						 cur_drb_skb->data_len, DMA_TO_DEVICE);
 
 			if (!FIELD_GET(DRB_HDR_CONT, le32_to_cpu(cur_drb->header))) {
-				if (!cur_drb_skb->skb) {
-					dev_err(dpmaif_ctrl->dev,
-						"txq%u: DRB check fail, invalid skb\n", q_num);
-					continue;
-				}
-
-				dev_kfree_skb_any(cur_drb_skb->skb);
+				if (cur_drb_skb->skb)
+					dev_kfree_skb_any(cur_drb_skb->skb);
+				else
+					dev_err_ratelimited(dpmaif_ctrl->dev,
+							    "txq%u: DRB check fail, invalid skb\n",
+							    q_num);
 			}
 
 			cur_drb_skb->skb = NULL;

-- 
2.56.1

