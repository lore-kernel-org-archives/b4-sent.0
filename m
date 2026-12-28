From: Xingjian Du <xingjian.du97@gmail.com>
Date: Sun, 27 Dec 2026 23:38:40 -0500
Subject: [PATCH 2/6] clk: pxa27x: use the memory clock for the card timing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-b4-series-1-pxa27x-fixes-v1-2-a63c1416be8d@gmail.com>
References: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
In-Reply-To: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
To: Daniel Mack <daniel@zonque.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, 
 Robert Jarzmik <robert.jarzmik@free.fr>, 
 Russell King <linux@armlinux.org.uk>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Dominik Brodowski <linux@dominikbrodowski.net>
Cc: Arnd Bergmann <arnd@kernel.org>, soc@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xingjian Du <xingjian.du97@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432719; l=1661;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=sL6pKtPxuJl7nNy0dUKNH3koEIQd5uErj6Qq/LUok1g=;
 b=J56ekRwQruuzJy5JnlKlvnGXbHDy9R7jsHSByx2gS4QCfyVs88JRvq7uljIfqxd+lscAoxbo4
 C1tX3L23QQtBCRYNy2qtCYUq0/HEdkYbNwbshjoRi6zTihR1rjjDmIr
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On PXA27x, PCMCIA and CompactFlash wait states are timed in memory clock
cycles, so the PCMCIA driver queries CLK_MEMC (pxa27x_membus) to
calculate its strobe durations.

Currently pxa27x_membus is parented to lcd_base instead of memory. Those
two clocks only run at the same rate while CCCR[A] is clear. When
CCCR[A] is set (the normal configuration on PXA270 systems such as the
Sharp Zaurus SL-C3200), the memory clock runs at the system bus rate (up
to twice as fast as lcd_base), so the PCMCIA driver underestimates
the clock and programs wait states that are up to half as long as the
card requires.

Reparent pxa27x_membus to memory. Observed in QEMU's terrier machine:
with CCCR = 0x02000210 (CCCR[A] = 1), MCMEM0 changes from 0x0002861f to
0x00050b3e, while timings remain unchanged when CCCR[A] is clear.

Signed-off-by: Xingjian Du <xingjian.du97@gmail.com>
---
 drivers/clk/pxa/clk-pxa27x.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/clk/pxa/clk-pxa27x.c b/drivers/clk/pxa/clk-pxa27x.c
index 2bea89874..63644cd21 100644
--- a/drivers/clk/pxa/clk-pxa27x.c
+++ b/drivers/clk/pxa/clk-pxa27x.c
@@ -119,7 +119,7 @@ PARENTS(pxa27x_pbus) = { "osc_13mhz", "ppll_312mhz" };
 PARENTS(pxa27x_sbus) = { "system_bus", "system_bus" };
 PARENTS(pxa27x_32Mhz_bus) = { "osc_32_768khz", "osc_32_768khz" };
 PARENTS(pxa27x_lcd_bus) = { "lcd_base", "lcd_base" };
-PARENTS(pxa27x_membus) = { "lcd_base", "lcd_base" };
+PARENTS(pxa27x_membus) = { "memory", "memory" };
 
 #define PXA27X_CKEN_1RATE(dev_id, con_id, bit, parents, delay)		\
 	PXA_CKEN_1RATE(dev_id, con_id, bit, parents,			\

-- 
2.98.0

