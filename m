From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 01:58:17 +0800
Subject: [PATCH] clk: qcom: clk-hfpll: Fix inverted lock-bit poll in
 __clk_hfpll_enable()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-06-clk-hfpll-lock-v1-1-9672f899cea8@gmail.com>
X-B4-Tracking: v=1; b=H4sIADgAMGsC/yXMQQ6CMBBA0auQWTNJaaQGrmJYlGGQkRFIS40J4
 e5WXb7F/wdEDsIR2uKAwC+Jsi4ZVVkATX65M8qQDdZYV1l7RU1P8Wgcks44jZsq6koz1n4wTDU
 701wg11vgUd6/8637O6b+wbR/d3CeH+93zlZ7AAAA
X-Change-ID: 20261227-lumia-06-clk-hfpll-lock-5ad0ec5e6094
To: Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Bjorn Andersson <andersson@kernel.org>, Stephen Boyd <sboyd@kernel.org>
Cc: linux-kernel@vger.kernel.org, Abel Vesa <abelvesa@kernel.org>, 
 linux-clk@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798307949; l=2659;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=UQF8oIySRNQtgXlxv6qaU30eIFRdGfWaRcSbKhcRb4c=;
 b=hzxymurqCGRKKitXer4RJpXZQhWuT5R1AtXQEGENSesdQsDQV0A03r4JrCss8sHEAhTJdtQ5u
 UCvft4zX6KLBJqQfen2lq21VnBYdghdo/AFpWEQ5bGNHyGDZmhOHTuF
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit fcfbfe373d41 ("clk: qcom: clk-hfpll: use poll_timeout macro")
converted the do-while lock wait loop in __clk_hfpll_enable() to
regmap_read_poll_timeout(), but kept the loop continuation condition
!(val & BIT(hd->lock_bit)) as the exit condition.

On HFPLL hardware the lock status bit reads 1 once locked (as checked by
clk_hfpll_init()), so the inverted condition exits immediately while the
PLL is still unlocked and enables PLL_OUTCTRL prematurely. Conversely,
if the status bit already reads 1, it busy-waits for the full 100 ms
timeout with interrupts disabled under spin_lock_irqsave(&h->lock).

Furthermore, __clk_hfpll_enable() is called under spin_lock_irqsave()
from both clk_hfpll_enable() and clk_hfpll_set_rate(), so it must use
the atomic polling helper.

Switch to regmap_read_poll_timeout_atomic() with the non-inverted
condition (val & BIT(hd->lock_bit)) and a 1 us poll interval.

Tested on Nokia Lumia 1020 (MSM8960 Krait CPUFreq with schedutil):
eliminated 100 ms IRQ-off stalls during HFPLL frequency transitions and
prevented enabling PLL_OUTCTRL before lock.

Fixes: fcfbfe373d41 ("clk: qcom: clk-hfpll: use poll_timeout macro")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with analyzing live
ftrace/register captures on MSM8960 and drafting this patch; the fix was
verified on real MSM8960 silicon (Nokia Lumia 1020 RM-875) running Linux
6.12 and rebased onto linux-next (next-20261221).
---
 drivers/clk/qcom/clk-hfpll.c | 10 +++++-----
 1 file changed, 5 insertions(+), 5 deletions(-)

diff --git a/drivers/clk/qcom/clk-hfpll.c b/drivers/clk/qcom/clk-hfpll.c
index 9e9118d24..359fdf7ba 100644
--- a/drivers/clk/qcom/clk-hfpll.c
+++ b/drivers/clk/qcom/clk-hfpll.c
@@ -78,12 +78,12 @@ static void __clk_hfpll_enable(struct clk_hw *hw)
 	/* Wait for PLL to lock. */
 	if (hd->status_reg)
 		/*
-		 * Busy wait. Should never timeout, we add a timeout to
-		 * prevent any sort of stall.
+		 * Busy wait inside spin_lock_irqsave(). Lock status bit reads
+		 * 1 once locked (matching clk_hfpll_init()).
 		 */
-		regmap_read_poll_timeout(regmap, hd->status_reg, val,
-					 !(val & BIT(hd->lock_bit)), 0,
-					 100 * USEC_PER_MSEC);
+		regmap_read_poll_timeout_atomic(regmap, hd->status_reg, val,
+						val & BIT(hd->lock_bit), 1,
+						100 * USEC_PER_MSEC);
 	else
 		udelay(60);
 

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-06-clk-hfpll-lock-5ad0ec5e6094

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

