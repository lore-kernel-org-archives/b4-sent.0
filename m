From: Chuan Liu <chuan.liu@amlogic.com>
Date: Tue, 22 Dec 2026 20:30:59 +0800
Subject: [PATCH v4 2/3] opp: Use indexed lookup for multi-clock OPP
 consumers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-opp_core-v4-2-56dd866779b1@amlogic.com>
References: <20261222-opp_core-v4-0-56dd866779b1@amlogic.com>
In-Reply-To: <20261222-opp_core-v4-0-56dd866779b1@amlogic.com>
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797942664; l=2249;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=zuxMR3KUbETyPEijq+0OGgeEd0TGRY23ipXovOaWm7U=;
 b=jpE/PZAG7ehTjesHCmX5+PYPGX/3XqDeiDNZW9QGbPJEabYz6/NYk/7JkvJqJDqFUF+Q7jOlO
 2K6NaoFvdSLBrFiAg/HSeWN6IqxXDNNsmQrCMA/6sWwEUd9N0Vi6J9u
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CPUFreq frequency table and Energy Model helpers use
dev_pm_opp_find_freq_ceil() to look up OPPs. That API intentionally
retains its single-clock semantics.

Use dev_pm_opp_find_freq_ceil_indexed() with clock index 0 when the
OPP table contains multiple clocks. Keep the existing lookup for
single-clock tables.

This allows CPUFreq table initialization and Energy Model registration
to work with multi-clock OPP tables without changing the semantics of
the non-indexed OPP lookup API.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
 drivers/opp/cpu.c | 2 +-
 drivers/opp/of.c  | 6 +++---
 2 files changed, 4 insertions(+), 4 deletions(-)

diff --git a/drivers/opp/cpu.c b/drivers/opp/cpu.c
index 0ea69c5c5001..875b7933819e 100644
--- a/drivers/opp/cpu.c
+++ b/drivers/opp/cpu.c
@@ -58,7 +58,7 @@ int dev_pm_opp_init_cpufreq_table(struct device *dev,
 	for (i = 0, rate = 0; i < max_opps; i++, rate++) {
 		/* find next rate */
 		struct dev_pm_opp *opp __free(put_opp) =
-			dev_pm_opp_find_freq_ceil(dev, &rate);
+			dev_pm_opp_find_freq_ceil_indexed(dev, &rate, 0);
 
 		if (IS_ERR(opp)) {
 			ret = PTR_ERR(opp);
diff --git a/drivers/opp/of.c b/drivers/opp/of.c
index ea9380079578..84de80be87c4 100644
--- a/drivers/opp/of.c
+++ b/drivers/opp/of.c
@@ -1442,7 +1442,7 @@ _get_dt_power(struct device *dev, unsigned long *uW, unsigned long *kHz)
 	opp_freq = *kHz * 1000;
 
 	struct dev_pm_opp *opp __free(put_opp) =
-		dev_pm_opp_find_freq_ceil(dev, &opp_freq);
+		dev_pm_opp_find_freq_ceil_indexed(dev, &opp_freq, 0);
 
 	if (IS_ERR(opp))
 		return -EINVAL;
@@ -1495,7 +1495,7 @@ int dev_pm_opp_calc_power(struct device *dev, unsigned long *uW,
 	Hz = *kHz * 1000;
 
 	struct dev_pm_opp *opp __free(put_opp) =
-		dev_pm_opp_find_freq_ceil(dev, &Hz);
+		dev_pm_opp_find_freq_ceil_indexed(dev, &Hz, 0);
 
 	if (IS_ERR(opp))
 		return -EINVAL;
@@ -1521,7 +1521,7 @@ static bool _of_has_opp_microwatt_property(struct device *dev)
 
 	/* Check if at least one OPP has needed property */
 	struct dev_pm_opp *opp __free(put_opp) =
-		dev_pm_opp_find_freq_ceil(dev, &freq);
+		dev_pm_opp_find_freq_ceil_indexed(dev, &freq, 0);
 
 	if (IS_ERR(opp))
 		return false;

-- 
2.42.0

