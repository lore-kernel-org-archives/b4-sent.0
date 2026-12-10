From: Chuan Liu <chuan.liu@amlogic.com>
Date: Thu, 10 Dec 2026 23:01:00 +0800
Subject: [PATCH v2 2/3] opp: Add dev_pm_opp_get_clk_count() to get the OPP
 clock count
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-opp_core-v2-2-ee08f482ac24@amlogic.com>
References: <20261210-opp_core-v2-0-ee08f482ac24@amlogic.com>
In-Reply-To: <20261210-opp_core-v2-0-ee08f482ac24@amlogic.com>
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796914875; l=2760;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=3fJBYod4rgXAMnT55gOCIl6VYnY+Pv+ADFuoYqQiGwk=;
 b=LJPaT+SsM3r63oz1GFwyQi/rYQ6fywkQN6hvRnvYnsc2ZInu9duFcM5hwt6kQTwzFS+N2wbHX
 2fRlr29lJC5DVmSgqhxxE7BWas4sXhor8xhA4GiSYvImMTqtYLsdiGT
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CPUFreq needs to distinguish single-clock and multi-clock OPP tables
to select the appropriate OPP transition API.

Add dev_pm_opp_get_clk_count() to return the number of clocks
configured in an OPP table. Return a negative error code if the
OPP table cannot be found.

The count reflects the OPP table's clock configuration. OPP tables
which don't let the OPP core manage a clock still use a single rate
entry, as required by the existing OPP representation.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
 drivers/opp/core.c     | 19 +++++++++++++++++++
 include/linux/pm_opp.h |  6 ++++++
 2 files changed, 25 insertions(+)

diff --git a/drivers/opp/core.c b/drivers/opp/core.c
index 69a872522da4..c1b6ad73f535 100644
--- a/drivers/opp/core.c
+++ b/drivers/opp/core.c
@@ -1126,6 +1126,25 @@ int dev_pm_opp_config_clks_simple(struct device *dev,
 }
 EXPORT_SYMBOL_GPL(dev_pm_opp_config_clks_simple);
 
+/**
+ * dev_pm_opp_get_clk_count() - Get the number of clocks configured in OPP table
+ * @dev: device for which the OPP clock count is requested
+ *
+ * Return: The number of clocks in the OPP table, or a negative error code
+ * if the OPP table cannot be found.
+ */
+int dev_pm_opp_get_clk_count(struct device *dev)
+{
+	struct opp_table *opp_table __free(put_opp_table) =
+		_find_opp_table(dev);
+
+	if (IS_ERR(opp_table))
+		return PTR_ERR(opp_table);
+
+	return opp_table->clk_count;
+}
+EXPORT_SYMBOL_GPL(dev_pm_opp_get_clk_count);
+
 static int _opp_config_regulator_single(struct device *dev,
 			struct dev_pm_opp *old_opp, struct dev_pm_opp *new_opp,
 			struct regulator **regulators, unsigned int count)
diff --git a/include/linux/pm_opp.h b/include/linux/pm_opp.h
index 789406d95e69..722ec86b88d8 100644
--- a/include/linux/pm_opp.h
+++ b/include/linux/pm_opp.h
@@ -210,6 +210,7 @@ void dev_pm_opp_clear_config(int token);
 int dev_pm_opp_config_clks_simple(struct device *dev,
 		struct opp_table *opp_table, struct dev_pm_opp *opp, void *data,
 		bool scaling_down);
+int dev_pm_opp_get_clk_count(struct device *dev);
 
 struct dev_pm_opp *dev_pm_opp_xlate_required_opp(struct opp_table *src_table, struct opp_table *dst_table, struct dev_pm_opp *src_opp);
 int dev_pm_opp_xlate_performance_state(struct opp_table *src_table, struct opp_table *dst_table, unsigned int pstate);
@@ -448,6 +449,11 @@ static inline int dev_pm_opp_config_clks_simple(struct device *dev,
 	return -EOPNOTSUPP;
 }
 
+static inline int dev_pm_opp_get_clk_count(struct device *dev)
+{
+	return -EOPNOTSUPP;
+}
+
 static inline struct dev_pm_opp *dev_pm_opp_xlate_required_opp(struct opp_table *src_table,
 				struct opp_table *dst_table, struct dev_pm_opp *src_opp)
 {

-- 
2.42.0

