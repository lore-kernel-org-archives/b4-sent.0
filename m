From: Chuan Liu <chuan.liu@amlogic.com>
Date: Fri, 18 Dec 2026 17:12:23 +0800
Subject: [PATCH v3 2/4] cpufreq: dt: Support multi-clock OPP tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-opp_core-v3-2-5ec89ca51b4a@amlogic.com>
References: <20261218-opp_core-v3-0-5ec89ca51b4a@amlogic.com>
In-Reply-To: <20261218-opp_core-v3-0-5ec89ca51b4a@amlogic.com>
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797585176; l=2537;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=WGEArSn02qTWxqdwNr/iMp9D7yUaS9EHJj79lH5jX8I=;
 b=g9MN/ajBoRkSkPBfUzvbYHq4njQ/V7bCfcHL2OqzD0XD5NIsJYwjnfOAQaDR8aLsGoD/pXqQ2
 Gzmbjv1U0PRDsxtdxxLmvZ3JF7FutEKQlqmGr36ZkGxwXDAU1E3RGWS
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The cpufreq-dt driver currently changes frequency through
dev_pm_opp_set_rate(), which is intended for single-clock OPP tables.

For multi-clock OPP tables, use the first clock as the primary
frequency key to find the target OPP, and pass the complete OPP to
dev_pm_opp_set_opp(). This lets the OPP core configure all clocks
through the OPP table's config_clks callback.

Keep the existing dev_pm_opp_set_rate() path for single-clock OPP
tables. Use dev_pm_opp_get_clk_count() to select between the two
paths.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
 drivers/cpufreq/cpufreq-dt.c | 27 +++++++++++++++++++++++++--
 1 file changed, 25 insertions(+), 2 deletions(-)

diff --git a/drivers/cpufreq/cpufreq-dt.c b/drivers/cpufreq/cpufreq-dt.c
index 7d5079fd1688..10189b66c310 100644
--- a/drivers/cpufreq/cpufreq-dt.c
+++ b/drivers/cpufreq/cpufreq-dt.c
@@ -31,6 +31,7 @@ struct private_data {
 	struct device *cpu_dev;
 	struct cpufreq_frequency_table *freq_table;
 	bool have_static_opps;
+	bool have_multi_clks;
 	int opp_token;
 };
 
@@ -51,9 +52,23 @@ static struct private_data *cpufreq_dt_find_data(int cpu)
 static int set_target(struct cpufreq_policy *policy, unsigned int index)
 {
 	struct private_data *priv = policy->driver_data;
-	unsigned long freq = policy->freq_table[index].frequency;
+	struct dev_pm_opp *opp __free(put_opp) = NULL;
+	unsigned long freq = policy->freq_table[index].frequency * 1000UL;
 
-	return dev_pm_opp_set_rate(priv->cpu_dev, freq * 1000);
+	if (!priv->have_multi_clks)
+		return dev_pm_opp_set_rate(priv->cpu_dev, freq);
+
+	/*
+	 * The cpufreq freq table is built from the OPP key, which is the
+	 * rate of the first clock. Look up the target OPP using the first
+	 * clock's rate, then let dev_pm_opp_set_opp() program all clocks
+	 * of the OPP via the OPP table's config_clks callback.
+	 */
+	opp = dev_pm_opp_find_freq_ceil_indexed(priv->cpu_dev, &freq, 0);
+	if (IS_ERR(opp))
+		return PTR_ERR(opp);
+
+	return dev_pm_opp_set_opp(priv->cpu_dev, opp);
 }
 
 /*
@@ -245,6 +260,14 @@ static int dt_cpufreq_early_init(struct device *dev, int cpu)
 				__func__, ret);
 	}
 
+	ret = dev_pm_opp_get_clk_count(cpu_dev);
+	if (ret < 0) {
+		dev_err(cpu_dev, "failed to get OPP clock count: %d\n", ret);
+		goto out;
+	}
+
+	priv->have_multi_clks = ret > 1;
+
 	ret = dev_pm_opp_init_cpufreq_table(cpu_dev, &priv->freq_table);
 	if (ret) {
 		dev_err(cpu_dev, "failed to init cpufreq table: %d\n", ret);

-- 
2.42.0

