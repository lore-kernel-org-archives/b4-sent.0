From: Jian Hu <jian.hu@amlogic.com>
Date: Wed, 30 Dec 2026 20:15:41 +0800
Subject: [PATCH RFT v5 02/16] clk: divider: Reject a zero rate in
 divider_get_val()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-meson_refactor_n-v5-2-d2400c9284d9@amlogic.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798632963; l=1461;
 i=jian.hu@amlogic.com; s=20260415; h=from:subject:message-id;
 bh=dAyM87bMWo4tfL/+dd4rEto82y3wpqNGn8LS4wEMG0k=;
 b=GsRY/llc0awHOgkIHgWnX8/UWa2R4PFyG+vnPee7Z2C7XOWqbauCr6v+p6pE63MhnLSDcjhVf
 HsZjWlmyggIBcBcnv8vEZ5EwN2r3Op02cK/0KjLE1K1YsGAGOEfwfsO
X-Developer-Key: i=jian.hu@amlogic.com; a=ed25519;
 pk=zHUE+rNtH9z+Sb8au1/elWknjFQmy5QDVkBoxleuOIA=
X-Endpoint-Received: by B4 Relay for jian.hu@amlogic.com/20260415 with auth_id=735
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

divider_get_val() computes the divisor with
DIV_ROUND_UP_ULL(parent_rate, rate) without checking rate. A zero rate
divides by zero: on architectures where the division traps this is an
oops, and where it returns zero, _is_valid_div() accepts the value when
the clock has no table and is not CLK_DIVIDER_POWER_OF_TWO, so a bogus
divisor is programmed.

A zero rate can reach the set_rate() callback through the rate
propagation: clk_calc_subtree() stores the recalc_rate() result of every
child in child->new_rate, and clk_change_rate() calls set_rate() with
that value, even when it is zero.

This is also needed by the next patch, which makes a divider report 0 Hz.

Return -EINVAL when rate is zero.

Fixes: 9d9f78ed9af0 ("clk: basic clock hardware types")
Reported-by: Sashiko <sashiko-bot@kernel.org>
Link: https://lore.kernel.org/all/sashiko-outbox-260948@kernel.org/
Signed-off-by: Jian Hu <jian.hu@amlogic.com>
---
 drivers/clk/clk-divider.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/clk/clk-divider.c b/drivers/clk/clk-divider.c
index 731eb00f7bed..a7b752934935 100644
--- a/drivers/clk/clk-divider.c
+++ b/drivers/clk/clk-divider.c
@@ -436,6 +436,9 @@ int divider_get_val(unsigned long rate, unsigned long parent_rate,
 {
 	unsigned int div, value;
 
+	if (!rate)
+		return -EINVAL;
+
 	div = DIV_ROUND_UP_ULL((u64)parent_rate, rate);
 
 	if (!_is_valid_div(table, div, flags))

-- 
2.47.1

