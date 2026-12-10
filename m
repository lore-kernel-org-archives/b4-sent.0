From: "Alex A. Mihaylov" <minimumlaw@rambler.ru>
Date: Thu, 10 Dec 2026 14:46:20 +0300
Subject: [PATCH 2/3] ASoC: tlv320aic32x4: Fix PLL P=8 readout and optimize
 P divider selection
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-tlv320aic32x4-fixes-v1-2-243ae2f62b1a@rambler.ru>
References: <20261210-tlv320aic32x4-fixes-v1-0-243ae2f62b1a@rambler.ru>
In-Reply-To: <20261210-tlv320aic32x4-fixes-v1-0-243ae2f62b1a@rambler.ru>
To: Shenghao Ding <shenghao-ding@ti.com>, Kevin Lu <kevin-lu@ti.com>, 
 Baojun Xu <baojun.xu@ti.com>, Sen Wang <sen@ti.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 "Alex A. Mihaylov" <minimumlaw@rambler.ru>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796903186; l=3459;
 i=minimumlaw@rambler.ru; s=20261210; h=from:subject:message-id;
 bh=5VLsDgGzQQX4JhXAUOENU/X3zJu3DhxuJbl5UMgxP6M=;
 b=dcpJi9OscvdiMQLCfnOKI1aLPDWyWMCTMAoLnX8fuceclq8QwwhELLjrDVLCJL5h12+ZYw/PL
 8i5o2Lc45r1DzO92mqFByBmPNbndkckWSKKdcFkmQgfem6mf7Yeuld8
X-Developer-Key: i=minimumlaw@rambler.ru; a=ed25519;
 pk=i0ApWt9Y9H+PQlEAgMFGcUuO62sOAccYMwNok0JTlhg=
X-Endpoint-Received: by B4 Relay for minimumlaw@rambler.ru/20261210 with auth_id=1824
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In Page 0 Register 5 (PLL P/R), a bitfield value of 0 encodes a divider
of P=8 per TI SLAA463B section 2.6.2. Handle settings->p == 0 properly
when reading back PLL parameters.

Additionally, instead of always picking the smallest P, search valid P
values in [1..8] respecting datasheet PLL_CLKIN limits (512 kHz..20 MHz
in integer mode, 10..20 MHz in fractional mode) to find an exact integer
solution (D=0) or the smallest fractional remainder.

Signed-off-by: Alex A. Mihaylov <minimumlaw@rambler.ru>
---
 sound/soc/codecs/tlv320aic32x4-clk.c | 65 +++++++++++++++++++++++++++---------
 1 file changed, 50 insertions(+), 15 deletions(-)

diff --git a/sound/soc/codecs/tlv320aic32x4-clk.c b/sound/soc/codecs/tlv320aic32x4-clk.c
index 8fa8e69f1f72..60860255ed5b 100644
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
@@ -154,35 +156,68 @@ static int clk_aic32x4_pll_calc_muldiv(struct clk_aic32x4_pll_muldiv *settings,
 				       unsigned long rate, unsigned long parent_rate)
 {
 	u64 multiplier;
-
-	settings->p = parent_rate / AIC32X4_MAX_PLL_CLKIN + 1;
-	if (settings->p > 8)
-		return -1;
+	u32 best_rem = U32_MAX;
+	u8 best_p = 0, p;
 
 	/*
-	 * We scale this figure by 10000 so that we can get the decimal part
-	 * of the multiplier.	This is because we can't do floating point
-	 * math in the kernel.
+	 *        Fin * R * J.D
+	 * Fpll = ------------- ; J up to 63 (55 if D != 0), D up to 9999, R up to 4
+	 *              P
+	 *
+	 * Per TI SLAA463B Section 2.6.2 (Table 2-36):
+	 * - 512 kHz <= Fin / P <= 20 MHz when D == 0 (integer mode)
+	 * - 10 MHz  <= Fin / P <= 20 MHz when D != 0 (fractional mode)
+	 * Search P in [1..8] to find an exact integer solution (D == 0) or
+	 * the lowest fractional remainder within datasheet limits.
 	 */
+	for (p = 1; p <= 8; p++) {
+		unsigned long pll_in = parent_rate / p;
+		u64 mult;
+		u32 rem, r;
+
+		if (pll_in > AIC32X4_MAX_PLL_CLKIN || pll_in < 512000)
+			continue;
+
+		mult = (u64)rate * p * 10000;
+		rem = do_div(mult, parent_rate);
+
+		/* Fractional mode requires Fin / P >= 10 MHz */
+		if (rem != 0 && pll_in < 10000000)
+			continue;
+
+		r = ((u32)mult / 640000) + 1;
+		if (r > 4)
+			continue;
+		do_div(mult, r);
+
+		if (mult < 10000)
+			continue;
+		if (rem != 0 && (mult < 40000 || mult > 559999))
+			continue;
+
+		if (rem < best_rem) {
+			best_rem = rem;
+			best_p = p;
+			if (rem == 0)
+				break;
+		}
+	}
+
+	if (!best_p)
+		return -1;
+
+	settings->p = best_p;
 	multiplier = (u64)rate * settings->p * 10000;
 	do_div(multiplier, parent_rate);
 
-	/*
-	 * J can't be over 64, so R can scale this.
-	 * R can't be greater than 4.
-	 */
 	settings->r = ((u32)multiplier / 640000) + 1;
 	if (settings->r > 4)
 		return -1;
 	do_div(multiplier, settings->r);
 
-	/*
-	 * J can't be < 1.
-	 */
 	if (multiplier < 10000)
 		return -1;
 
-	/* Figure out the integer part, J, and the fractional part, D. */
 	settings->j = (u32)multiplier / 10000;
 	settings->d = (u32)multiplier % 10000;
 

-- 
2.53.0

