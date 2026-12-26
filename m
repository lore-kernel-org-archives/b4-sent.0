From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:48:10 +0000
Subject: [PATCH] clk: samsung: Fix 1000x timeout inflation in
 samsung_pll_lock_wait()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-clk-samsung-pll-lock-timeout-v1-1-7a9036e8666c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2OWw6DIBQFt2Lud0kUUaxbafyAy9VSH1jApolx7
 6W1n5NM5pwdAnlLAdpsB08vG6xbEhSXDPCuloGYNYmB57wuOK8ZTiMLag7bMrB1mtjkcGTRzuS
 2yBqBHMtrharRkBKrp96+f/lbd3LY9IMwfpt/w9NzS7vx1ECrQAzdPNvYZjlyjZKk7Bsl0oHK1
 EaVUuWiSdSTNEZo4gK64/gARShtJ8wAAAA=
X-Change-ID: 20261226-clk-samsung-pll-lock-timeout-84c2c395ca8b
To: s.nawrocki@samsung.com, peter.griffin@linaro.org, cw00.choi@samsung.com, 
 jbrunet+clk@baylibre.com, krzk@kernel.org, bmasney+clk@redhat.com, 
 sboyd@kernel.org
Cc: linux-kernel@vger.kernel.org, linux-clk@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, alim.akhtar@samsung.com, 
 linux-arm-kernel@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285689; l=2829;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=PCr4opLN4GFUx1j6K/xaYNm56zdfB1chWw0BySGdSH0=;
 b=y3YoYKWzPmIn3G2fjqUwgoh1HTPsNrhPQfetKA8ELwiWHrh30DWv3dbDgJTmkE6oBulRrwZF4
 Xkdb01hWKbQC9IonRRg/8TehKqOvZjQdb4HKzCI/cFJPkDL4ZKDmw1C
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

samsung_pll_lock_wait() calls readl_relaxed_poll_timeout_atomic() with
delay_us = 0 and timeout_us = PLL_TIMEOUT_LOOPS (20000).

In include/linux/iopoll.h, poll_timeout_us_atomic() initializes
__left_ns = timeout_us * NSEC_PER_USEC (20,000,000). When delay_us is
zero, the udelay() branch is skipped and each loop iteration only
decrements __left_ns by 1 rather than NSEC_PER_USEC. Because
__expired = __timeout_us && __left_ns < 0 is evaluated before each read
and checked after it, a PLL that fails to lock causes 20,000,002 MMIO
reads (~8-30 seconds of atomic spinning given the 0.4-1.5 us single-read
range documented in the comment) instead of the intended 20,000
iterations (~8-30 ms derived from that range).

Replace the misleading readl_relaxed_poll_timeout_atomic() call with an
explicit bounded loop of PLL_TIMEOUT_LOOPS iterations using
readl_relaxed() and cpu_relax(), returning -ETIMEDOUT on expiry, and
drop the now-unused <linux/iopoll.h> include.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
clk: samsung: Fix 1000x timeout inflation in samsung_pll_lock_wait()
---
 drivers/clk/samsung/clk-pll.c | 19 ++++++++++---------
 1 file changed, 10 insertions(+), 9 deletions(-)

diff --git a/drivers/clk/samsung/clk-pll.c b/drivers/clk/samsung/clk-pll.c
index 3d837bd..85793ac 100644
--- a/drivers/clk/samsung/clk-pll.c
+++ b/drivers/clk/samsung/clk-pll.c
@@ -8,8 +8,8 @@
 
 #include <linux/errno.h>
 #include <linux/hrtimer.h>
-#include <linux/iopoll.h>
 #include <linux/delay.h>
+#include <linux/processor.h>
 #include <linux/slab.h>
 #include <linux/clk-provider.h>
 #include <linux/io.h>
@@ -73,8 +73,7 @@ static int samsung_pll_determine_rate(struct clk_hw *hw,
 static int samsung_pll_lock_wait(struct samsung_clk_pll *pll,
 				 unsigned int reg_mask)
 {
-	int ret;
-	u32 val;
+	unsigned int loops = PLL_TIMEOUT_LOOPS;
 
 	/*
 	 * This function might be called when the timekeeping API can't be used
@@ -88,13 +87,15 @@ static int samsung_pll_lock_wait(struct samsung_clk_pll *pll,
 	 * register read time was usually in range 0.4...1.5 us, never less than
 	 * 0.4 us.
 	 */
-	ret = readl_relaxed_poll_timeout_atomic(pll->con_reg, val,
-						val & reg_mask, 0,
-						PLL_TIMEOUT_LOOPS);
-	if (ret < 0)
-		pr_err("Could not lock PLL %s\n", clk_hw_get_name(&pll->hw));
+	while (loops--) {
+		if (readl_relaxed(pll->con_reg) & reg_mask)
+			return 0;
+		cpu_relax();
+	}
+
+	pr_err("Could not lock PLL %s\n", clk_hw_get_name(&pll->hw));
 
-	return ret;
+	return -ETIMEDOUT;
 }
 
 static int samsung_pll3xxx_enable(struct clk_hw *hw)

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-clk-samsung-pll-lock-timeout-84c2c395ca8b

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

