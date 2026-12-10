From: "Alex A. Mihaylov" <minimumlaw@rambler.ru>
Date: Thu, 10 Dec 2026 15:20:01 +0300
Subject: [PATCH 2/3] ASoC: tlv320aic32x4: Fix PLL P=8 readout and optimize
 P divider selection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-tlv320aic32x4-fixes-v1-2-da719255f913@rambler.ru>
References: <20261210-tlv320aic32x4-fixes-v1-0-da719255f913@rambler.ru>
In-Reply-To: <20261210-tlv320aic32x4-fixes-v1-0-da719255f913@rambler.ru>
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 "Alex A. Mihaylov" <minimumlaw@rambler.ru>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796905217; l=3790;
 i=minimumlaw@rambler.ru; s=20261210; h=from:subject:message-id;
 bh=U7P8q0bLtg9jiBWW84KwW0n0RDpVKAqoKozH4aDITn8=;
 b=SaJZmRMTqAB/9rL5mG55lZbxSAzMNshcSKBLbaZ+1O07mQc0EzWAeTwEiOjzLekpO++hStbT6
 N6aI6clWn4PBgI6GWZPiqvQMu6DLJSqrOJIMsTF06i7MSN0yCVJP3Vo
X-Developer-Key: i=minimumlaw@rambler.ru; a=ed25519;
 pk=i0ApWt9Y9H+PQlEAgMFGcUuO62sOAccYMwNok0JTlhg=
X-Endpoint-Received: by B4 Relay for minimumlaw@rambler.ru/20261210 with auth_id=1824
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In Page 0 Register 5 (PLL P/R), a bitfield value of 0 encodes a divider
of P=8 per TI SLAA463B section 2.6.2. Handle settings->p == 0 properly
when reading back PLL parameters.

Additionally, instead of always picking the smallest P, search valid P
values in [1..8] and evaluate candidate (P, R, J, D) tuples directly
against datasheet limits (512 kHz..20 MHz and J in 1..63 for integer
mode D == 0; 10..20 MHz and J in 4..55 for fractional mode D != 0),
selecting the tuple with minimum frequency error via
clk_aic32x4_pll_calc_rate().

Signed-off-by: Alex A. Mihaylov <minimumlaw@rambler.ru>
---
 sound/soc/codecs/tlv320aic32x4-clk.c | 83 ++++++++++++++++++++++++------------
 1 file changed, 56 insertions(+), 27 deletions(-)

diff --git a/sound/soc/codecs/tlv320aic32x4-clk.c b/sound/soc/codecs/tlv320aic32x4-clk.c
index 8fa8e69f1f72..390d7c24835c 100644
--- a/sound/soc/codecs/tlv320aic32x4-clk.c
+++ b/sound/soc/codecs/tlv320aic32x4-clk.c
@@ -87,6 +87,8 @@ static int clk_aic32x4_pll_get_muldiv(struct clk_aic32x4 *pll,
 		return ret;
 	settings->r = val & AIC32X4_PLL_R_MASK;
 	settings->p = (val & AIC32X4_PLL_P_MASK) >> AIC32X4_PLL_P_SHIFT;
+	if (settings->p == 0)
+		settings->p = 8;
 
 	ret = regmap_read(pll->regmap, AIC32X4_PLLJ, &val);
 	if (ret < 0)
@@ -153,38 +155,65 @@ static unsigned long clk_aic32x4_pll_calc_rate(struct clk_aic32x4_pll_muldiv *se
 static int clk_aic32x4_pll_calc_muldiv(struct clk_aic32x4_pll_muldiv *settings,
 				       unsigned long rate, unsigned long parent_rate)
 {
-	u64 multiplier;
-
-	settings->p = parent_rate / AIC32X4_MAX_PLL_CLKIN + 1;
-	if (settings->p > 8)
-		return -1;
-
-	/*
-	 * We scale this figure by 10000 so that we can get the decimal part
-	 * of the multiplier.	This is because we can't do floating point
-	 * math in the kernel.
-	 */
-	multiplier = (u64)rate * settings->p * 10000;
-	do_div(multiplier, parent_rate);
-
-	/*
-	 * J can't be over 64, so R can scale this.
-	 * R can't be greater than 4.
-	 */
-	settings->r = ((u32)multiplier / 640000) + 1;
-	if (settings->r > 4)
-		return -1;
-	do_div(multiplier, settings->r);
+	struct clk_aic32x4_pll_muldiv best = { };
+	unsigned long best_err = ULONG_MAX;
+	u8 p;
 
 	/*
-	 * J can't be < 1.
+	 *        Fin * R * J.D
+	 * Fpll = ------------- ; J up to 63 (4..55 if D != 0), D up to 9999, R up to 4
+	 *              P
+	 *
+	 * Per TI SLAA463B Section 2.6.2 (Table 2-36):
+	 * - 512 kHz <= Fin / P <= 20 MHz when D == 0 (integer mode)
+	 * - 10 MHz  <= Fin / P <= 20 MHz when D != 0 (fractional mode)
 	 */
-	if (multiplier < 10000)
+	for (p = 1; p <= 8; p++) {
+		unsigned long pll_in = parent_rate / p;
+		struct clk_aic32x4_pll_muldiv cand;
+		unsigned long actual, err;
+		u64 mult;
+		u32 r;
+
+		if (pll_in > AIC32X4_MAX_PLL_CLKIN || pll_in < 512000)
+			continue;
+
+		mult = (u64)rate * p * 10000;
+		do_div(mult, parent_rate);
+
+		r = ((u32)mult / 640000) + 1;
+		if (r > 4)
+			continue;
+		do_div(mult, r);
+
+		cand.p = p;
+		cand.r = r;
+		cand.j = (u32)mult / 10000;
+		cand.d = (u32)mult % 10000;
+
+		if (cand.d == 0) {
+			if (cand.j < 1 || cand.j > 63)
+				continue;
+		} else {
+			if (pll_in < 10000000 || cand.j < 4 || cand.j > 55)
+				continue;
+		}
+
+		actual = clk_aic32x4_pll_calc_rate(&cand, parent_rate);
+		err = actual > rate ? actual - rate : rate - actual;
+
+		if (err < best_err) {
+			best_err = err;
+			best = cand;
+			if (err == 0 && cand.d == 0)
+				break;
+		}
+	}
+
+	if (!best.p)
 		return -1;
 
-	/* Figure out the integer part, J, and the fractional part, D. */
-	settings->j = (u32)multiplier / 10000;
-	settings->d = (u32)multiplier % 10000;
+	*settings = best;
 
 	return 0;
 }

-- 
2.53.0

