From: Jian Hu <jian.hu@amlogic.com>
Date: Wed, 30 Dec 2026 20:15:40 +0800
Subject: [PATCH RFT v5 01/16] clk: divider: Fix a division by zero in
 divider_ro_determine_rate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-meson_refactor_n-v5-1-d2400c9284d9@amlogic.com>
References: <20261230-meson_refactor_n-v5-0-d2400c9284d9@amlogic.com>
In-Reply-To: <20261230-meson_refactor_n-v5-0-d2400c9284d9@amlogic.com>
To: Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Michael Turquette <mturquette@baylibre.com>, 
 James Hogan <jhogan@kernel.org>, Michael Turquette <mturquette@linaro.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, Andrew Lunn <andrew@lunn.ch>, 
 Arnd Bergmann <arnd@arndb.de>, Rob Herring <rob.herring@calxeda.com>
Cc: Carlo Caione <ccaione@baylibre.com>, linux-clk@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>, Sashiko <sashiko-bot@kernel.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798632963; l=3340;
 i=jian.hu@amlogic.com; s=20260415; h=from:subject:message-id;
 bh=+9oUUGEydTYi/5QSAoV/GIW7PozXnzOR+RxcF15P8bE=;
 b=taHqimz7ikQFN32f4ZRA6pmdn8VBb6fnVKXuVqXSTNiERHaSvefbpR3ZDJEZWV8f4JXPy4YyG
 ftgOp7oXy3ADQp0Xzs2S24FikPluE7DekWnpIG3t53ZaoRMkTmxWYli
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=zHUE+rNtH9z+Sb8au1/elWknjFQmy5QDVkBoxleuOIA=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20260415 with auth_id=735
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

divider_ro_determine_rate() decodes the divisor from the register with
_get_div() and then uses it as a divisor. Nothing guarantees that the
decoded value is not zero: a divider table may not describe the value
read from the register, and CLK_DIVIDER_ONE_BASED encodes a register
value of zero as a divisor of zero.

With CLK_SET_RATE_PARENT this asks the parent to round a rate of zero,
without it DIV_ROUND_UP_ULL() is called with a zero divisor, which is
undefined and divides by zero.

Treat a zero divisor as a bypass when CLK_DIVIDER_ALLOW_ZERO is set and
fall back to a divisor of one with a warning when the clock does not
set it.

Since _get_div() now handles CLK_DIVIDER_ALLOW_ZERO, the condition of the
WARN in divider_recalc_rate() is always true; simplify it while at it.

Fixes: e6d5e7d90be9 ("clk-divider: Fix READ_ONLY when divider > 1")
Reported-by: Sashiko <sashiko-bot@kernel.org>
Link: https://lore.kernel.org/all/sashiko-outbox-242919@kernel.org/
Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
 drivers/clk/clk-divider.c | 39 ++++++++++++++++++++++++++-------------
 1 file changed, 26 insertions(+), 13 deletions(-)

diff --git a/drivers/clk/clk-divider.c b/drivers/clk/clk-divider.c
index f68216c65d3d..731eb00f7bed 100644
--- a/drivers/clk/clk-divider.c
+++ b/drivers/clk/clk-divider.c
@@ -94,17 +94,26 @@ static unsigned int _get_table_div(const struct clk_div_table *table,
 static unsigned int _get_div(const struct clk_div_table *table,
 			     unsigned int val, unsigned long flags, u8 width)
 {
+	unsigned int div;
+
 	if (flags & CLK_DIVIDER_ONE_BASED)
-		return val;
-	if (flags & CLK_DIVIDER_POWER_OF_TWO)
-		return 1 << val;
-	if (flags & CLK_DIVIDER_MAX_AT_ZERO)
-		return val ? val : clk_div_mask(width) + 1;
-	if (flags & CLK_DIVIDER_EVEN_INTEGERS)
-		return 2 * (val + 1);
-	if (table)
-		return _get_table_div(table, val);
-	return val + 1;
+		div = val;
+	else if (flags & CLK_DIVIDER_POWER_OF_TWO)
+		div = 1 << val;
+	else if (flags & CLK_DIVIDER_MAX_AT_ZERO)
+		div = val ? val : clk_div_mask(width) + 1;
+	else if (flags & CLK_DIVIDER_EVEN_INTEGERS)
+		div = 2 * (val + 1);
+	else if (table)
+		div = _get_table_div(table, val);
+	else
+		div = val + 1;
+
+	/* A zero divisor is a bypass for the clocks which allow it */
+	if (!div && (flags & CLK_DIVIDER_ALLOW_ZERO))
+		div = 1;
+
+	return div;
 }
 
 static unsigned int _get_table_val(const struct clk_div_table *table,
@@ -143,9 +152,8 @@ unsigned long divider_recalc_rate(struct clk_hw *hw, unsigned long parent_rate,
 
 	div = _get_div(table, val, flags, width);
 	if (!div) {
-		WARN(!(flags & CLK_DIVIDER_ALLOW_ZERO),
-			"%s: Zero divisor and CLK_DIVIDER_ALLOW_ZERO not set\n",
-			clk_hw_get_name(hw));
+		WARN(1, "%s: Zero divisor and CLK_DIVIDER_ALLOW_ZERO not set\n",
+		     clk_hw_get_name(hw));
 		return parent_rate;
 	}
 
@@ -380,6 +388,11 @@ int divider_ro_determine_rate(struct clk_hw *hw, struct clk_rate_request *req,
 	int div;
 
 	div = _get_div(table, val, flags, width);
+	if (!div) {
+		WARN(1, "%s: Zero divisor and CLK_DIVIDER_ALLOW_ZERO not set\n",
+		     clk_hw_get_name(hw));
+		div = 1;
+	}
 
 	/* Even a read-only clock can propagate a rate change */
 	if (clk_hw_get_flags(hw) & CLK_SET_RATE_PARENT) {

-- 
2.47.1

