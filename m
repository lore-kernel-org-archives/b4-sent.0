From: Chuan Liu <chuan.liu@amlogic.com>
Date: Tue, 22 Dec 2026 20:30:58 +0800
Subject: [PATCH v4 1/3] cpufreq: dt: Support multi-clock OPP tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-opp_core-v4-1-56dd866779b1@amlogic.com>
References: <20261222-opp_core-v4-0-56dd866779b1@amlogic.com>
In-Reply-To: <20261222-opp_core-v4-0-56dd866779b1@amlogic.com>
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797942664; l=1373;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=vwAEzjCiU9u+pj3BW9ngfMC+0MHR63hF28Mvfsu70E4=;
 b=f5NdRM0k/suQtvqIxIPjKdU57Js98IUp22XYRBSlUoVqsmN67+J2diLCvUoZLXGvqk3GN+VAE
 UbidFsKFr98Cv5nsgh6TtDs8DSxJCbfPMhFLyJ31DmldmxUnTsoO9y8
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use dev_pm_opp_find_freq_ceil_indexed() with clock index 0 to find the
target OPP based on the primary clock.

Then pass the selected OPP to dev_pm_opp_set_opp(), allowing the OPP
core to configure all clocks associated with the OPP through the
config_clks callback.

This enables cpufreq-dt to support multi-clock OPP tables while
retaining support for existing single-clock OPP tables.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
 drivers/cpufreq/cpufreq-dt.c | 9 +++++++--
 1 file changed, 7 insertions(+), 2 deletions(-)

diff --git a/drivers/cpufreq/cpufreq-dt.c b/drivers/cpufreq/cpufreq-dt.c
index 7d5079fd1688..0be527d9ca66 100644
--- a/drivers/cpufreq/cpufreq-dt.c
+++ b/drivers/cpufreq/cpufreq-dt.c
@@ -51,9 +51,14 @@ static struct private_data *cpufreq_dt_find_data(int cpu)
 static int set_target(struct cpufreq_policy *policy, unsigned int index)
 {
 	struct private_data *priv = policy->driver_data;
-	unsigned long freq = policy->freq_table[index].frequency;
+	unsigned long freq = policy->freq_table[index].frequency * 1000UL;
+	struct dev_pm_opp *opp __free(put_opp) =
+		dev_pm_opp_find_freq_ceil_indexed(priv->cpu_dev, &freq, 0);
 
-	return dev_pm_opp_set_rate(priv->cpu_dev, freq * 1000);
+	if (IS_ERR(opp))
+		return PTR_ERR(opp);
+
+	return dev_pm_opp_set_opp(priv->cpu_dev, opp);
 }
 
 /*

-- 
2.42.0

