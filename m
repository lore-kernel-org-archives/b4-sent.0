From: Maksim Kukuruza <cyeteam@proton.me>
Date: Sat, 12 Dec 2026 00:31:27 +0400
Subject: [PATCH net 4/9] net: wwan: t7xx: Add a delay to the atomic polls
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-t7xx-fm350-s1-v1-4-733ff4626976@proton.me>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021083; l=11048;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=eV+wwiK4xpTuje71H24eqvaUWeKv4ZAH6z4F31FEcEY=;
 b=VSD5Y/OMi5+TV4DRI+2EeaR8R0GoJICZI54WGoeFbzFClR8SGZJ6x8Zms6AgjPB6fo2pyeQm5
 0o/nyCbcRqYC4CtLptqrmMnRLKsBYFGOTxhrDdkVWeF9MyzDrDaaCMz
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

All but two of the ioread32_poll_timeout_atomic() calls in
t7xx_dpmaif.c, and the read_poll_timeout_atomic() call in
t7xx_mask_dlq_intr(), pass a delay of 0. Since commit 7349a69cf312
("iopoll: Do not use timekeeping in read_poll_timeout_atomic()") the
atomic helpers don't read the clock. They subtract the delay plus 1 ns
from the timeout on each iteration, so with no delay a 10 ms timeout
allows 10^7 register reads. Over PCIe on my machine that takes 12 to 13
s, and the 100 ms init timeouts would take about two minutes. The mask
polls run in the IRQ thread on every UL and DL done interrupt.

Use DPMAIF_CHECK_DELAY_US (10 us), which the two PIT init polls already
use, for the init and mask polls. The polls on the UL and DL add
registers run for every doorbell, so give them a new
DPMAIF_CHECK_ADD_DELAY_US of 1 us. With a register read taking about 1.2
us here, a poll that times out now gives up after about 1.1 times its
timeout with the 10 us delay and about 2.2 times with the 1 us delay,
where it took about 1200 times before. udelay() only runs after a read
whose condition isn't yet met, so a register that's ready on the first
read pays no extra delay. The zero-delay polls were fine while the
helpers still read the clock. 7349a69cf312 is where they turned into
12-second spins.

This was observed on a machine in real use. On 2026-11-25 the UL add
register stayed busy, and the driver printed "UL add is not ready" 30
times, 12.9 s apart, each print the end of one full poll. I found the
cause by reading iopoll.h with an AI assistant, Claude.

Claude Opus 5.5, running in Claude Code, wrote this patch and this
message.

Tested on an ASUS VivoBook S14 M433IA (Ryzen 5 4500U) with a Fibocom
FM350-GL (14c3:4d75, subsystem 1cf8:3502, firmware 29.23.30) that is the
5G uplink of a home router. These delays have run there out of tree
since 2026-11-26. The driver hasn't logged a timeout of any kind since.
This exact patch was only build-tested on net, and no kernel selftests
cover this driver.

Fixes: 7349a69cf312 ("iopoll: Do not use timekeeping in read_poll_timeout_atomic()")
Cc: stable@vger.kernel.org
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_dpmaif.c | 59 +++++++++++++++++++------------------
 drivers/net/wwan/t7xx/t7xx_dpmaif.h |  1 +
 2 files changed, 31 insertions(+), 29 deletions(-)

diff --git a/drivers/net/wwan/t7xx/t7xx_dpmaif.c b/drivers/net/wwan/t7xx/t7xx_dpmaif.c
index c275f3c5c4af..91fdc2276d06 100644
--- a/drivers/net/wwan/t7xx/t7xx_dpmaif.c
+++ b/drivers/net/wwan/t7xx/t7xx_dpmaif.c
@@ -47,8 +47,8 @@ static int t7xx_dpmaif_init_intr(struct dpmaif_hw_info *hw_info)
 
 	/* Check mask status */
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_AO_UL_AP_L2TIMR0,
-					   value, (value & ul_intr_enable) != ul_intr_enable, 0,
-					   DPMAIF_CHECK_INIT_TIMEOUT_US);
+					   value, (value & ul_intr_enable) != ul_intr_enable,
+					   DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_INIT_TIMEOUT_US);
 	if (ret)
 		return ret;
 
@@ -62,8 +62,8 @@ static int t7xx_dpmaif_init_intr(struct dpmaif_hw_info *hw_info)
 	/* Set DL ISR PD enable mask */
 	iowrite32(~ul_intr_enable, hw_info->pcie_base + DPMAIF_AO_UL_APDL_L2TIMSR0);
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_AO_UL_APDL_L2TIMR0,
-					   value, (value & ul_intr_enable) != ul_intr_enable, 0,
-					   DPMAIF_CHECK_INIT_TIMEOUT_US);
+					   value, (value & ul_intr_enable) != ul_intr_enable,
+					   DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_INIT_TIMEOUT_US);
 	if (ret)
 		return ret;
 
@@ -91,8 +91,8 @@ static void t7xx_dpmaif_mask_ulq_intr(struct dpmaif_hw_info *hw_info, unsigned i
 	iowrite32(ul_int_que_done, hw_info->pcie_base + DPMAIF_AO_UL_AP_L2TIMSR0);
 
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_AO_UL_AP_L2TIMR0,
-					   value, (value & ul_int_que_done) == ul_int_que_done, 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
+					   value, (value & ul_int_que_done) == ul_int_que_done,
+					   DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (ret)
 		dev_err(hw_info->dev,
 			"Could not mask the UL interrupt. DPMAIF_AO_UL_AP_L2TIMR0 is 0x%x\n",
@@ -145,7 +145,8 @@ static int t7xx_mask_dlq_intr(struct dpmaif_hw_info *hw_info, unsigned int qno)
 	iowrite32(q_done, hw_info->pcie_base + DPMAIF_AO_UL_APDL_L2TIMSR0);
 
 	ret = read_poll_timeout_atomic(t7xx_update_dlq_intr, value, value & q_done,
-				       0, DPMAIF_CHECK_TIMEOUT_US, false, hw_info, q_done);
+				       DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_TIMEOUT_US,
+				       false, hw_info, q_done);
 	if (ret) {
 		dev_err(hw_info->dev,
 			"Could not mask the DL interrupt. DPMAIF_AO_UL_AP_L2TIMR0 is 0x%x\n",
@@ -396,8 +397,8 @@ static int t7xx_dpmaif_sram_init(struct dpmaif_hw_info *hw_info)
 	iowrite32(value, hw_info->pcie_base + DPMAIF_AP_MEM_CLR);
 
 	return ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_AP_MEM_CLR,
-					    value, !(value & DPMAIF_MEM_CLR), 0,
-					    DPMAIF_CHECK_INIT_TIMEOUT_US);
+					    value, !(value & DPMAIF_MEM_CLR),
+					    DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_INIT_TIMEOUT_US);
 }
 
 static void t7xx_dpmaif_hw_reset(struct dpmaif_hw_info *hw_info)
@@ -520,8 +521,8 @@ static int t7xx_dpmaif_dl_bat_init_done(struct dpmaif_hw_info *hw_info, bool frg
 	dl_bat_init |= DPMAIF_DL_BAT_INIT_EN;
 
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_DL_BAT_INIT,
-					   value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY), 0,
-					   DPMAIF_CHECK_INIT_TIMEOUT_US);
+					   value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY),
+					   DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_INIT_TIMEOUT_US);
 	if (ret) {
 		dev_err(hw_info->dev, "Data plane modem DL BAT is not ready\n");
 		return ret;
@@ -530,8 +531,8 @@ static int t7xx_dpmaif_dl_bat_init_done(struct dpmaif_hw_info *hw_info, bool frg
 	iowrite32(dl_bat_init, hw_info->pcie_base + DPMAIF_DL_BAT_INIT);
 
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_DL_BAT_INIT,
-					   value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY), 0,
-					   DPMAIF_CHECK_INIT_TIMEOUT_US);
+					   value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY),
+					   DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_INIT_TIMEOUT_US);
 	if (ret)
 		dev_err(hw_info->dev, "Data plane modem DL BAT initialization failed\n");
 
@@ -793,15 +794,15 @@ static void t7xx_dpmaif_dl_all_q_en(struct dpmaif_hw_info *hw_info, bool enable)
 	dl_bat_init |= DPMAIF_DL_BAT_INIT_EN;
 
 	timeout = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_DL_BAT_INIT,
-					       value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY), 0,
-					       DPMAIF_CHECK_TIMEOUT_US);
+					       value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY),
+					       DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (timeout)
 		dev_err(hw_info->dev, "Timeout updating BAT setting to HW\n");
 
 	iowrite32(dl_bat_init, hw_info->pcie_base + DPMAIF_DL_BAT_INIT);
 	timeout = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_DL_BAT_INIT,
-					       value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY), 0,
-					       DPMAIF_CHECK_TIMEOUT_US);
+					       value, !(value & DPMAIF_DL_BAT_INIT_NOT_READY),
+					       DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (timeout)
 		dev_err(hw_info->dev, "Data plane modem DL BAT is not ready\n");
 }
@@ -930,8 +931,8 @@ static int t7xx_dpmaif_hw_init_done(struct dpmaif_hw_info *hw_info)
 	iowrite32(ap_cfg, hw_info->pcie_base + DPMAIF_AP_OVERWRITE_CFG);
 
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_AP_OVERWRITE_CFG,
-					   ap_cfg, !(ap_cfg & DPMAIF_SRAM_SYNC), 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
+					   ap_cfg, !(ap_cfg & DPMAIF_SRAM_SYNC),
+					   DPMAIF_CHECK_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (ret)
 		return ret;
 
@@ -976,8 +977,8 @@ void t7xx_dpmaif_ul_update_hw_drb_cnt(struct dpmaif_hw_info *hw_info, unsigned i
 	ul_update |= DPMAIF_UL_ADD_UPDATE;
 
 	err = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_ULQ_ADD_DESC_CH_n(q_num),
-					   value, !(value & DPMAIF_UL_ADD_NOT_READY), 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
+					   value, !(value & DPMAIF_UL_ADD_NOT_READY),
+					   DPMAIF_CHECK_ADD_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (err) {
 		dev_err(hw_info->dev, "UL add is not ready\n");
 		return;
@@ -986,8 +987,8 @@ void t7xx_dpmaif_ul_update_hw_drb_cnt(struct dpmaif_hw_info *hw_info, unsigned i
 	iowrite32(ul_update, hw_info->pcie_base + DPMAIF_ULQ_ADD_DESC_CH_n(q_num));
 
 	err = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_ULQ_ADD_DESC_CH_n(q_num),
-					   value, !(value & DPMAIF_UL_ADD_NOT_READY), 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
+					   value, !(value & DPMAIF_UL_ADD_NOT_READY),
+					   DPMAIF_CHECK_ADD_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (err)
 		dev_err(hw_info->dev, "Timeout updating UL add\n");
 }
@@ -1009,8 +1010,8 @@ int t7xx_dpmaif_dlq_add_pit_remain_cnt(struct dpmaif_hw_info *hw_info, unsigned
 	dl_update |= DPMAIF_DL_ADD_UPDATE | (dlq_pit_idx << DPMAIF_ADD_DLQ_PIT_CHAN_OFS);
 
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_DL_DLQPIT_ADD,
-					   value, !(value & DPMAIF_DL_ADD_NOT_READY), 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
+					   value, !(value & DPMAIF_DL_ADD_NOT_READY),
+					   DPMAIF_CHECK_ADD_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (ret) {
 		dev_err(hw_info->dev, "Data plane modem is not ready to add dlq\n");
 		return ret;
@@ -1019,8 +1020,8 @@ int t7xx_dpmaif_dlq_add_pit_remain_cnt(struct dpmaif_hw_info *hw_info, unsigned
 	iowrite32(dl_update, hw_info->pcie_base + DPMAIF_DL_DLQPIT_ADD);
 
 	ret = ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_DL_DLQPIT_ADD,
-					   value, !(value & DPMAIF_DL_ADD_NOT_READY), 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
+					   value, !(value & DPMAIF_DL_ADD_NOT_READY),
+					   DPMAIF_CHECK_ADD_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 	if (ret) {
 		dev_err(hw_info->dev, "Data plane modem add dlq failed\n");
 		return ret;
@@ -1044,8 +1045,8 @@ static int t7xx_dl_add_timedout(struct dpmaif_hw_info *hw_info)
 	u32 value;
 
 	return ioread32_poll_timeout_atomic(hw_info->pcie_base + DPMAIF_DL_BAT_ADD,
-					   value, !(value & DPMAIF_DL_ADD_NOT_READY), 0,
-					   DPMAIF_CHECK_TIMEOUT_US);
+					   value, !(value & DPMAIF_DL_ADD_NOT_READY),
+					   DPMAIF_CHECK_ADD_DELAY_US, DPMAIF_CHECK_TIMEOUT_US);
 }
 
 int t7xx_dpmaif_dl_snd_hw_bat_cnt(struct dpmaif_hw_info *hw_info, unsigned int bat_entry_cnt)
diff --git a/drivers/net/wwan/t7xx/t7xx_dpmaif.h b/drivers/net/wwan/t7xx/t7xx_dpmaif.h
index ae292355a33d..7f91dd308a32 100644
--- a/drivers/net/wwan/t7xx/t7xx_dpmaif.h
+++ b/drivers/net/wwan/t7xx/t7xx_dpmaif.h
@@ -28,6 +28,7 @@
 #define DPMAIF_CHECK_TIMEOUT_US		10000
 #define DPMAIF_CHECK_INIT_TIMEOUT_US	100000
 #define DPMAIF_CHECK_DELAY_US		10
+#define DPMAIF_CHECK_ADD_DELAY_US	1
 
 #define DPMAIF_RXQ_NUM			2
 #define DPMAIF_TXQ_NUM			5

-- 
2.56.1

