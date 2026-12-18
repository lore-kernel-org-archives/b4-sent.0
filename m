From: Chuan Liu <chuan.liu@amlogic.com>
Date: Fri, 18 Dec 2026 17:12:25 +0800
Subject: [PATCH v3 4/4] opp: Detect current OPP for multi-clock tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-opp_core-v3-4-5ec89ca51b4a@amlogic.com>
References: <20261218-opp_core-v3-0-5ec89ca51b4a@amlogic.com>
In-Reply-To: <20261218-opp_core-v3-0-5ec89ca51b4a@amlogic.com>
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797585176; l=1811;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=aBLSyU/ZyPFd2yaAtbKbtFYeQ0r7veZTfLeZwyBg87c=;
 b=URaeTV0X8iKN76sagP2QKLFiLbKqq+8GFXrPUqzzuSKKMQ682B2cPmuxFb5Tp7An7MIdbPadV
 3Sj2kgmmo/bA7AArhZmxtrKEvKFYLgOwlzN8/tEzF2KtiX1+Yq5HUdN
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For multi-clock OPP tables, the current OPP cannot be detected through
opp_table->clk, which is only used for single-clock tables.

Without detecting the actual current OPP, the OPP core may assume that
the initial OPP is the lowest one. The first transition to a lower
frequency can then be treated as a scaling-up transition, causing
the voltage to be lowered before the clocks.

Use the first clock (index 0) to identify the current OPP for
multi-clock tables. Keep the existing single-clock path unchanged.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
 drivers/opp/core.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/drivers/opp/core.c b/drivers/opp/core.c
index 29f6a03de2f1..84f243e4a0cb 100644
--- a/drivers/opp/core.c
+++ b/drivers/opp/core.c
@@ -769,6 +769,14 @@ static noinline struct dev_pm_opp *_find_freq_ceil(struct opp_table *opp_table,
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
@@ -1261,7 +1269,10 @@ static void _find_current_opp(struct device *dev, struct opp_table *opp_table)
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

-- 
2.42.0

