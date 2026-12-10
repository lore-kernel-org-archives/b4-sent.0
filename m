From: Chuan Liu <chuan.liu@amlogic.com>
Date: Thu, 10 Dec 2026 23:00:59 +0800
Subject: [PATCH v2 1/3] opp: Use the first clock for multi-clock frequency
 lookup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-opp_core-v2-1-ee08f482ac24@amlogic.com>
References: <20261210-opp_core-v2-0-ee08f482ac24@amlogic.com>
In-Reply-To: <20261210-opp_core-v2-0-ee08f482ac24@amlogic.com>
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796914875; l=3684;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=Mq6akVhEzKHtzr0pIxY4gs06rIvRFgrAjQh7YRq/QLM=;
 b=3m4Z+qfKRCeDWbJvz303QuwjdlFJXRk9uNWj8BB99b7gvp3gzCNY/nSlBHtJniBBBmPo/gDKv
 a4oeiJB2LAwB6P5wEi6XHdrPnpSkShm+8yiMk6RipiWbO28EuGyJ7MG
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The OPP core supports configuring multiple clocks through the
config_clks callback. However, frequency-based OPP lookup and
initial current OPP detection still assume a single clock in
some paths.

For multi-clock OPP tables, use the first clock as the primary
clock for frequency-based OPP lookup. Keep the single-clock-specific
helpers unchanged, and use indexed lookup for initial current OPP
detection.

Also allow dev_pm_opp_find_freq_ceil() to use clock index 0.
This is needed by users such as CPUFreq table initialization
and Energy Model registration, which use this API without an
explicit clock index.

The primary clock is used only to identify the target OPP.
The OPP configuration callback remains responsible for applying
all clocks associated with the selected OPP.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
 drivers/opp/core.c | 18 +++++++++++++++---
 drivers/opp/opp.h  |  3 ++-
 2 files changed, 17 insertions(+), 4 deletions(-)

diff --git a/drivers/opp/core.c b/drivers/opp/core.c
index 4ccce7b6afcb..69a872522da4 100644
--- a/drivers/opp/core.c
+++ b/drivers/opp/core.c
@@ -769,13 +769,22 @@ static noinline struct dev_pm_opp *_find_freq_ceil(struct opp_table *opp_table,
 					assert_single_clk);
 }
 
+static noinline struct dev_pm_opp *
+_find_freq_ceil_indexed(struct opp_table *opp_table, unsigned long *freq,
+			u32 index)
+{
+	return _opp_table_find_key_ceil(opp_table, freq, index, true, _read_freq,
+					assert_clk_index);
+}
+
 /**
  * dev_pm_opp_find_freq_ceil() - Search for an rounded ceil freq
  * @dev:	device for which we do this operation
  * @freq:	Start frequency
  *
  * Search for the matching ceil *available* OPP from a starting freq
- * for a device.
+ * for a device. For multi-clock OPP tables, the primary clock is used
+ * for frequency-based lookup.
  *
  * Return: matching *opp and refreshes *freq accordingly, else returns
  * ERR_PTR in case of error and should be handled using IS_ERR. Error return
@@ -790,7 +799,7 @@ static noinline struct dev_pm_opp *_find_freq_ceil(struct opp_table *opp_table,
 struct dev_pm_opp *dev_pm_opp_find_freq_ceil(struct device *dev,
 					     unsigned long *freq)
 {
-	return _find_key_ceil(dev, freq, 0, true, _read_freq, assert_single_clk);
+	return _find_key_ceil(dev, freq, 0, true, _read_freq, assert_clk_index);
 }
 EXPORT_SYMBOL_GPL(dev_pm_opp_find_freq_ceil);
 
@@ -1242,7 +1251,10 @@ static void _find_current_opp(struct device *dev, struct opp_table *opp_table)
 	struct dev_pm_opp *opp = ERR_PTR(-ENODEV);
 	unsigned long freq;
 
-	if (!IS_ERR(opp_table->clk)) {
+	if (opp_table->clk_count > 1) {
+		freq = clk_get_rate(opp_table->clks[0]);
+		opp = _find_freq_ceil_indexed(opp_table, &freq, 0);
+	} else if (!IS_ERR(opp_table->clk)) {
 		freq = clk_get_rate(opp_table->clk);
 		opp = _find_freq_ceil(opp_table, &freq);
 	}
diff --git a/drivers/opp/opp.h b/drivers/opp/opp.h
index 9eba63e01a9e..59f6df40e2de 100644
--- a/drivers/opp/opp.h
+++ b/drivers/opp/opp.h
@@ -182,7 +182,8 @@ enum opp_table_access {
  * @supported_hw_count: Number of elements in supported_hw array.
  * @prop_name: A name to postfix to many DT properties, while parsing them.
  * @config_clks: Platform specific config_clks() callback.
- * @clks: Device's clock handles, for multiple clocks.
+ * @clks: Device's clock handles, for multiple clocks. The first clock is
+ *        used as the primary clock for frequency-based OPP lookup
  * @clk: Device's clock handle, for single clock.
  * @clk_count: Number of clocks.
  * @config_regulators: Platform specific config_regulators() callback.

-- 
2.42.0

