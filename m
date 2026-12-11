From: Maksim Kukuruza <cyeteam@proton.me>
Date: Sat, 12 Dec 2026 00:31:26 +0400
Subject: [PATCH net 3/9] net: wwan: t7xx: Don't poll for the UL interrupt
 unmask
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-t7xx-fm350-s1-v1-3-733ff4626976@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021083; l=3520;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=5NZX3UF1uhPePImFPaRJNQ760y1vtCtui1XEfBq5uN0=;
 b=ASiiksvj6KIajscS007fJoM4sUMVOMFxzFzTiQ9wCnmKMTvJ6qlcb5MEJpoxYnKIjGjCyKVsp
 QZN2ss4VnXfA7neC2+y5787LKA9iAhxIGhc3X9tMzcRYecrsnKYpIqE
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

t7xx_dpmaif_unmask_ulq_intr() clears the queue's bit in the UL mask
register and then polls until the bit reads back as clear. The threaded
IRQ handler masks the same bit again when a UL done interrupt arrives.
With packets in flight that can happen right after the write, and then
the poll runs until it times out and prints

  Could not unmask the UL interrupt. DPMAIF_AO_UL_AP_L2TIMR0 is 0xfffe1

Because the IRQ thread masks the bit again whenever the next UL done
interrupt arrives, a poll timeout cannot distinguish a lost write from a
normal re-mask.

Since commit 7349a69cf312 ("iopoll: Do not use timekeeping in
read_poll_timeout_atomic()") a poll with no delay counts its timeout
down by 1 ns per iteration. On my machine the 10 ms timeout took 12.07
s, about 1.2 us per register read. Because this runs at the end of the
TX done work, TX completions stop for that long.

The DL side, t7xx_dpmaif_dlq_unmask_rx_done(), doesn't poll after
clearing its mask bit. Do the same here, with one read of the mask
register to flush the posted write.

This was observed on a machine in real use. Under normal home traffic
the message showed up three times on 2026-11-25 and 2026-11-26, each
time after TX had stalled for about 12 s. A trace of the driver showed
the IRQ thread masking the queue again 13 us after the unmask write. I
found the cause with an AI assistant, Claude.

Claude Opus 5.5, running in Claude Code, wrote this patch and this
message.

Tested on an ASUS VivoBook S14 M433IA (Ryzen 5 4500U) with a Fibocom
FM350-GL (14c3:4d75, subsystem 1cf8:3502, firmware 29.23.30) that is the
5G uplink of a home router. The same change has run there out of tree
since 2026-11-26, and the message hasn't appeared since. This exact
patch was only build-tested on net, and no kernel selftests cover this
driver.

Fixes: 33f78ab5a38a ("net: wwan: t7xx: Data path HW layer")
Cc: stable@vger.kernel.org
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_dpmaif.c | 14 +++++---------
 1 file changed, 5 insertions(+), 9 deletions(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_dpmaif.c b/drivers/net/wwan/t7xx/t7xx_dpmaif.c
index 6d3edadecbec..c275f3c5c4af 100644
--- a/drivers/net/wwan/t7xx/t7xx_dpmaif.c
+++ b/drivers/net/wwan/t7xx/t7xx_dpmaif.c
@@ -102,21 +102,17 @@ static void t7xx_dpmaif_mask_ulq_intr(struct dpmaif_hw_info *hw_info, unsigned i
 void t7xx_dpmaif_unmask_ulq_intr(struct dpmaif_hw_info *hw_info, unsigned int q_num)
 {
 	struct dpmaif_isr_en_mask *isr_en_msk;
-	u32 value, ul_int_que_done;
-	int ret;
+	u32 ul_int_que_done;
 
 	isr_en_msk = &hw_info->isr_en_mask;
 	ul_int_que_done = BIT(q_num + DP_UL_INT_DONE_OFFSET) & DP_UL_INT_QDONE_MSK;
 	isr_en_msk->ap_ul_l2intr_en_msk |= ul_int_que_done;
 	iowrite32(ul_int_que_done, hw_info->pcie_base + DPMAIF_AO_UL_AP_L2TIMCR0);
 
-	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_AO_UL_AP_L2TIMR0,
-					   value, (value & ul_int_que_done) != ul_int_que_done, 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
-	if (ret)
-		dev_err(hw_info->dev,
-			"Could not unmask the UL interrupt. DPMAIF_AO_UL_AP_L2TIMR0 is 0x%x\n",
-			value);
+	/* Flush the posted write, but don't wait for the bit to read back as
+	 * clear: a pending UL done interrupt makes the IRQ thread mask it again.
+	 */
+	ioread32(hw_info->pcie_base + DPMAIF_AO_UL_AP_L2TIMR0);
 }
 
 void t7xx_dpmaif_dl_unmask_batcnt_len_err_intr(struct dpmaif_hw_info *hw_info)

-- 
2.56.1

