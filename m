From: Maksim Kukuruza <cyeteam@proton.me>
Date: Sat, 12 Dec 2026 00:31:24 +0400
Subject: [PATCH net 1/9] net: wwan: t7xx: Skip TX release when no DRB is
 done
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-t7xx-fm350-s1-v1-1-733ff4626976@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021083; l=3368;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=A/+ZJZp2ycN18khZcfzFAzd7wojtGDq+MUz6XYu7n9c=;
 b=fcT0rjb4K8cNuxMe7ABuSnegEZjvFoC39C2zlssngaqUQuV1g36nDrZinnRfFH6XONtAhByGl
 TBLgEqbnG5CAXIRgsIxqgcI7WXbZIZTp+Ano3DwFBa8CGvVbcrXn4VO
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

t7xx_dpmaif_tx_release() counts the DRBs the hardware has read since the
last release and then calls

	real_rel_cnt = min_not_zero(budget, rel_cnt);

When the read index hasn't moved, rel_cnt is 0 and min_not_zero()
returns the budget. t7xx_dpmaif_tx_done() passes drb_size_cnt (6144), so
t7xx_dpmaif_release_tx_buffer() runs 6144 iterations from the release
index although the hardware has read nothing new. It unmaps and frees
the buffers of packets the device hasn't fetched yet. Then it unmaps
again slots that were released earlier, whose DRBs still look like
payload descriptors. At the first of those that ends a packet it finds
no skb and logs "DRB check fail, invalid skb". That error path doesn't
advance the index, so the remaining iterations stay on that slot and log
the error again each time.

Return early when there is nothing to release.

This was observed on a machine in real use. With the stock driver, TX on
my FM350-GL stopped five times in about seven hours. Each time the
journal kept 44 to 254 "DRB check fail, invalid skb" errors within 1-3
s, along with iommu_dma_unmap_phys() warnings from
t7xx_dpmaif_tx_done(), and journald reported 150,000 to 310,000 missed
kernel messages. Twice there were AMD-Vi IO_PAGE_FAULT events as well. I
found the cause by reading the code with an AI assistant, Claude. Such
empty passes are common. A debug counter in my out-of-tree build hit 886
of them in three days of normal use, counting every entry with rel_cnt
== 0 without checking whether unfetched packets were in flight at the
time.

Claude Opus 5.5, running in Claude Code, wrote this patch and this
message.

Tested on an ASUS VivoBook S14 M433IA (Ryzen 5 4500U) with a Fibocom
FM350-GL (14c3:4d75, subsystem 1cf8:3502, firmware 29.23.30) that is the
5G uplink of a home router. The same check has run there out of tree
since 2026-11-25, on a 7.2 kernel and since 2026-12-02 on Debian's
6.12.118 and 6.12.121. Outside of fault injection tests the error hasn't
appeared since. Since 2026-12-02 that build also checks the hardware
read index before using it. That check isn't part of this series, and
outside of fault injection tests it has never fired. This exact patch
was only build-tested on net, and no kernel selftests cover this driver.

Fixes: d642b012df70 ("net: wwan: t7xx: Add data path interface")
Cc: stable@vger.kernel.org
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
index 236d632cf591..63a828a78d0a 100644
--- a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
+++ b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
@@ -142,10 +142,11 @@ static int t7xx_dpmaif_tx_release(struct dpmaif_ctrl *dpmaif_ctrl,
 
 	rel_cnt = t7xx_ring_buf_rd_wr_count(txq->drb_size_cnt, txq->drb_release_rd_idx,
 					    txq->drb_rd_idx, DPMAIF_READ);
+	if (!rel_cnt)
+		return 0;
 
 	real_rel_cnt = min_not_zero(budget, rel_cnt);
-	if (real_rel_cnt)
-		real_rel_cnt = t7xx_dpmaif_release_tx_buffer(dpmaif_ctrl, q_num, real_rel_cnt);
+	real_rel_cnt = t7xx_dpmaif_release_tx_buffer(dpmaif_ctrl, q_num, real_rel_cnt);
 
 	return real_rel_cnt < rel_cnt ? -EAGAIN : 0;
 }

-- 
2.56.1

