From: Maksim Kukuruza <cyeteam@proton.me>
Date: Tue, 29 Dec 2026 12:54:14 +0400
Subject: [PATCH net v2 1/2] net: wwan: t7xx: Skip TX release when no DRB is
 done
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-b4-t7xx-fm350-s1-v2-1-ec45ade0692a@proton.me>
References: <20261229-b4-t7xx-fm350-s1-v2-0-ec45ade0692a@proton.me>
In-Reply-To: <20261229-b4-t7xx-fm350-s1-v2-0-ec45ade0692a@proton.me>
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Willem de Bruijn <willemb@google.com>, 
 Ilpo Jarvinen <ilpo.jarvinen@linux.intel.com>, 
 Maksim Kukuruza <cyeteam@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798534453; l=2209;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=pUSMzdb0pGL0BIuYYL8GdCVpuDpuoiAJlj6qP2rn5XQ=;
 b=d6oeNP56NobxrflfNPqzy4wDjc6+ItnEQL7L0SlWkBiazgs50N1f12i0qJcCufDGRjNUk3i0d
 fENLo9/UZhfD9v+3YGdfRaA48sqXnNXMW/Hk1g2rNwyN6r4omKFYxMP
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the release and read indices match, rel_cnt is zero and
min_not_zero(budget, 0) returns the budget instead of zero. Because the
only caller passes the full ring size (6144), the release loop runs 6144
iterations with nothing completed. It can unmap and free buffers the modem
still owns, then repeatedly log "DRB check fail, invalid skb".

Cap the release count at rel_cnt even when rel_cnt is zero, while keeping a
zero budget meaning no limit.

I hit these TX stalls on a Fibocom FM350-GL in an ASUS VivoBook S14 M433IA,
with invalid skb messages and DMA unmap warnings in the log. Reading the
code with Claude turned up the empty pass, and an instrumented out-of-tree
driver reproduced it by rejecting a simulated bad read index.

In a local KUnit test with fixed indices and no DMA (on 38541e187605), an
idle pass raised the free count from 6 to 14 on an eight-entry ring before
this fix and kept it at 6 afterward. Partial release, wraparound, and the
net_core KUnit tests all passed. The modem ran an equivalent early return
inside a larger out-of-tree patch, not this exact commit, and I
build-tested this rebased version with GCC and Clang at W=1.

Claude wrote the original fix. Codex revised the expression and commit
message and put together the local tests.

Fixes: d642b012df70 ("net: wwan: t7xx: Add data path interface")
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
index 236d632cf..3fee2925a 100644
--- a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
+++ b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
@@ -143,7 +143,7 @@ static int t7xx_dpmaif_tx_release(struct dpmaif_ctrl *dpmaif_ctrl,
 	rel_cnt = t7xx_ring_buf_rd_wr_count(txq->drb_size_cnt, txq->drb_release_rd_idx,
 					    txq->drb_rd_idx, DPMAIF_READ);
 
-	real_rel_cnt = min_not_zero(budget, rel_cnt);
+	real_rel_cnt = budget ? min(budget, rel_cnt) : rel_cnt;
 	if (real_rel_cnt)
 		real_rel_cnt = t7xx_dpmaif_release_tx_buffer(dpmaif_ctrl, q_num, real_rel_cnt);
 

-- 
2.98.0

