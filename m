From: Chuan Liu <chuan.liu@amlogic.com>
Date: Tue, 01 Dec 2026 17:34:08 +0800
Subject: [PATCH] opp: Allow multiple clocks for primary clock operations
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-opp_core-v1-1-c43c8f010b5f@amlogic.com>
X-B4-Tracking: v=1; b=H4sIAI+UDmsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQ2MD3fyCgvjk/KJUXUMDIN/EPMnSxCxFCai8oCg1LbMCbFR0bG0tADM
 wZP5aAAAA
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796117656; l=3943;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=iEGCwquQM9yLdg8GYvGFatSsiNFmn3sC6uzFLnKzTWg=;
 b=R2KEMeTs4cWc3Tj7EVuvgMZmMwo5y0v+cPV7QxRhbdaVcVzQ+Zdvibk9nCOVNrXVdZm0KMZdm
 5FhYNPXbvMfBvt2GJjUlF3tR1FW2AFo2lX5fFCt1TILNnv7nRMHqdc4
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OPP core supports configuring multiple clocks through the
config_clks callback, but some of its helpers still require the
OPP table to have only one clock.

The CPUFreq helpers use the primary clock (index 0) to build the
frequency table and find the target OPP. They don't require the
OPP table to contain only one clock.

Use assert_clk_index() instead of assert_single_clk() in these
helpers to allow CPUFreq to work with multi-clock OPP tables.

Also, keep the primary clock in opp_table->clk for OPP helpers
that use it to round the target frequency and find the current
OPP. The additional clocks continue to be managed through
opp_table->clks and the config_clks callback.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
This change is motivated by the Amlogic CPUFreq support discussed in the
following series:

https://lore.kernel.org/all/awgLGFpH73_fcnbC@vireshk-B250M-D3H/

Some Amlogic SoCs require the DSU clock to scale alongside the CPU
clock. The OPP core already provides multi-clock configuration through
config_clks, but the single-clock checks in the CPUFreq OPP lookup path
prevent this functionality from being used with cpufreq-dt.

This patch removes that limitation for the primary-clock lookup path,
allowing cpufreq-dt to benefit from the existing multi-clock OPP
support.

The changes are kept intentionally narrow. Other uses of
assert_single_clk() are left unchanged, as they may rely on single-clock
semantics and are not required for this use case. This avoids changing
the behavior of unrelated OPP paths.
---
 drivers/opp/core.c | 32 ++++++++++++++++----------------
 1 file changed, 16 insertions(+), 16 deletions(-)

diff --git a/drivers/opp/core.c b/drivers/opp/core.c
index 4ccce7b6afcb..089d7327d70f 100644
--- a/drivers/opp/core.c
+++ b/drivers/opp/core.c
@@ -766,7 +766,7 @@ static noinline struct dev_pm_opp *_find_freq_ceil(struct opp_table *opp_table,
 						   unsigned long *freq)
 {
 	return _opp_table_find_key_ceil(opp_table, freq, 0, true, _read_freq,
-					assert_single_clk);
+					assert_clk_index);
 }
 
 /**
@@ -790,7 +790,7 @@ static noinline struct dev_pm_opp *_find_freq_ceil(struct opp_table *opp_table,
 struct dev_pm_opp *dev_pm_opp_find_freq_ceil(struct device *dev,
 					     unsigned long *freq)
 {
-	return _find_key_ceil(dev, freq, 0, true, _read_freq, assert_single_clk);
+	return _find_key_ceil(dev, freq, 0, true, _read_freq, assert_clk_index);
 }
 EXPORT_SYMBOL_GPL(dev_pm_opp_find_freq_ceil);
 
@@ -2376,24 +2376,24 @@ static int _opp_set_clknames(struct opp_table *opp_table, struct device *dev,
 	opp_table->clk_count = count;
 	opp_table->config_clks = config_clks;
 
+	/*
+	 * We could have just dropped the "clk" field and used "clks"
+	 * everywhere. Instead we kept the "clk" field around for
+	 * following reasons:
+	 *
+	 * - avoiding clks[0] everywhere else.
+	 * - not running single clk helpers for multiple clk usecase by
+	 *   mistake.
+	 *
+	 * Since some OPP helpers still rely on the primary clock, update
+	 * the "clk" pointer to the first clock.
+	 */
+	opp_table->clk = opp_table->clks[0];
+
 	/* Set generic single clk set here */
 	if (count == 1) {
 		if (!opp_table->config_clks)
 			opp_table->config_clks = _opp_config_clk_single;
-
-		/*
-		 * We could have just dropped the "clk" field and used "clks"
-		 * everywhere. Instead we kept the "clk" field around for
-		 * following reasons:
-		 *
-		 * - avoiding clks[0] everywhere else.
-		 * - not running single clk helpers for multiple clk usecase by
-		 *   mistake.
-		 *
-		 * Since this is single-clk case, just update the clk pointer
-		 * too.
-		 */
-		opp_table->clk = opp_table->clks[0];
 	}
 
 	return 0;

---
base-commit: e237d3ab5ea30ff98c8ca66457863454ec60e4a8
change-id: 20261130-opp_core-1011347b946d

Best regards,
-- 
Chuan Liu <chuan.liu@amlogic.com>

