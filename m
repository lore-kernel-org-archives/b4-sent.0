From: Chuan Liu <chuan.liu@amlogic.com>
Date: Tue, 22 Dec 2026 20:31:00 +0800
Subject: [PATCH v4 3/3] opp: Detect current OPP for multi-clock tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-opp_core-v4-3-56dd866779b1@amlogic.com>
References: <20261222-opp_core-v4-0-56dd866779b1@amlogic.com>
In-Reply-To: <20261222-opp_core-v4-0-56dd866779b1@amlogic.com>
To: Viresh Kumar <vireshk@kernel.org>, Nishanth Menon <nm@ti.com>, 
 Stephen Boyd <sboyd@kernel.org>, "Rafael J. Wysocki" <rafael@kernel.org>, 
 Viresh Kumar <viresh.kumar@linaro.org>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Chuan Liu <chuan.liu@amlogic.com>
X-Mailer: b4 0.14.1
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797942664; l=1676;
 i=chuan.liu@amlogic.com; s=20240902; h=from:subject:message-id;
 bh=Z7qGVTMztf0JHw1h0EaBWQ0LXbwVegt5KA3wpZ4Olso=;
 b=TmetrehdevIcuyKo28GXdKYZjfs0CoxTkYj1gLlXnmQ0MV45tPD7zgceysaV+CAhRmZw3nIUz
 F0Ds2FOUT4mA1mPewr8owwO4cDarjrgqH+lF1tlx8tC5wc6aK78Wijc
X-Developer-Key: i=chuan.liu@amlogic.com; a=ed25519;
 pk=fnKDB+81SoWGKW2GJNFkKy/ULvsDmJZRGBE7pR5Xcpo=
X-Endpoint-Received: by B4 Relay for chuan.liu@amlogic.com/20240902 with auth_id=203
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For multi-clock OPP tables, the clock handle is stored in
opp_table->clks instead of opp_table->clk.

Use the first clock in opp_table->clks to get the current frequency when
opp_table->clk is not set.

Use _find_freq_ceil_indexed() with clock index 0 to detect the current
OPP for both single-clock and multi-clock tables.

Signed-off-by: Chuan Liu <chuan.liu@amlogic.com>
---
 drivers/opp/core.c | 16 +++++++++++++---
 1 file changed, 13 insertions(+), 3 deletions(-)

diff --git a/drivers/opp/core.c b/drivers/opp/core.c
index 4ccce7b6afcb..b121dda0fce3 100644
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
@@ -1242,10 +1250,12 @@ static void _find_current_opp(struct device *dev, struct opp_table *opp_table)
 	struct dev_pm_opp *opp = ERR_PTR(-ENODEV);
 	unsigned long freq;
 
-	if (!IS_ERR(opp_table->clk)) {
+	if (!IS_ERR(opp_table->clk))
 		freq = clk_get_rate(opp_table->clk);
-		opp = _find_freq_ceil(opp_table, &freq);
-	}
+	else
+		freq = clk_get_rate(opp_table->clks[0]);
+
+	opp = _find_freq_ceil_indexed(opp_table, &freq, 0);
 
 	/*
 	 * Unable to find the current OPP ? Pick the first from the list since

-- 
2.42.0

