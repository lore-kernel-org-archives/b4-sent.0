From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Date: Sat, 19 Dec 2026 18:59:15 +0700
Subject: [PATCH] clk: tegra114: Parent mipi-cal to pll_p_out3
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra114-mipi-cal-parent-v1-1-de4abf356c2f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQoCMQwAwK+UnDfQBKm0XxEPtcY1orWkXRGW/
 buox7nMCl1MpUNyK5i8tOuzQnI0OSjXXGdBPUNywJ4DMUUcMlsm2uFDm2LJd2zZpA4U70OIvKf
 CESYHzeSi7199OP7dl9NNyvh+sG0fm9ftLHwAAAA=
X-Change-ID: 20261219-tegra114-mipi-cal-parent-e00669271c29
To: Prashant Gaikwad <pgaikwad@nvidia.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, linux-clk@vger.kernel.org, 
 linux-tegra@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797681554; l=2264;
 i=azkali.limited@gmail.com; s=20261218; h=from:subject:message-id;
 bh=cUbLrS05biTMf8L9KX+G2mppG/rnjGvhWHMR2uiCgQg=;
 b=rLeHf6i9N1Gxprmj9NUdoaV8T7yb7sUvJHSbQY/wuZ0b5EsDn3aRC2MtqGNDFg+zYy+52hHHV
 +js74+0rRRKC63t7cxgw63/mJWTPBejp4ufEQHUZJGnuDbA5bnr6zmy
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=76CMjtryjo7+vXWLhDyPiyjTZndpMKhUlX2ATuW10t4=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20261218 with auth_id=1925
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MIPI calibration logic on Tegra114 runs from PLL_P_OUT3. The
downstream kernel enables it as "mipi-cal-fixed" next to the mipi-cal
gate. Mainline has the gate under clk_m, so nothing turns PLL_P_OUT3 on
and the DSI calibration times out unless the bootloader left it running:

  tegra-dsi 54300000.dsi: MIPI calibration failed: -110

Parent the gate to pll_p_out3, the way Tegra124 has it under clk72mhz.
Drop CLK_SET_RATE_PARENT with it, the gate has no business changing the
rate of a PLL output that other clocks share.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Seen on the NVIDIA SHIELD Portable (roth), where the bootloader leaves
PLL_P_OUT3 off. With this change the calibration passes at boot and on
every panel power up, and PLL_P_OUT3 is on only while it runs.

This uncovers a clock enable leak in the MIPI calibration driver that
keeps PLL_P_OUT3 on after the first panel power down. The fix is at

  https://lore.kernel.org/r/20261219-tegra-mipi-clk-leak-v1-1-92b329c6a8c2@gmail.com

and has no dependency on this patch.

Tested on top of v7.4-rc7, build tested on linux-next.

I wrote the change. The Claude AI assistant found the second clock by
comparing with the downstream kernel, drafted this commit message and ran
the builds and the tests on the device.
---
 drivers/clk/tegra/clk-tegra114.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/tegra/clk-tegra114.c b/drivers/clk/tegra/clk-tegra114.c
index 392eacf91e35..53899f2b1772 100644
--- a/drivers/clk/tegra/clk-tegra114.c
+++ b/drivers/clk/tegra/clk-tegra114.c
@@ -1061,8 +1061,8 @@ static __init void tegra114_periph_clk_init(void __iomem *clk_base,
 				    &emc_lock);
 	clks[TEGRA114_CLK_MC] = clk;
 
-	clk = tegra_clk_register_periph_gate("mipi-cal", "clk_m", 0, clk_base,
-					     CLK_SET_RATE_PARENT, 56,
+	clk = tegra_clk_register_periph_gate("mipi-cal", "pll_p_out3", 0,
+					     clk_base, 0, 56,
 					     periph_clk_enb_refcnt);
 	clks[TEGRA114_CLK_MIPI_CAL] = clk;
 

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261219-tegra114-mipi-cal-parent-e00669271c29

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

