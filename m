From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Tue, 22 Dec 2026 21:50:21 +0100
Subject: [PATCH RFT v4 09/13] clk: meson: pll: add optional prepare_lock
 callback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-aml_pll_clock-v4-9-ea35e7707803@aliel.fr>
References: <20261222-aml_pll_clock-v4-0-ea35e7707803@aliel.fr>
In-Reply-To: <20261222-aml_pll_clock-v4-0-ea35e7707803@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: Lucas Tanure <tanure@linux.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1721;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=SHFFfcZFNZCWaA2Sf5J/QrQslB6b6rf4xyngpKUat/A=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7bWox177Zwma291FlavbjM/fPJsY1fE+3PZDyumX/yrt
 fMoA2tLRykLgxgXg6yYIkv/XMsT7y4fPfN1j3oKzBxWJpAhDFycAjAR55sMfzi6w9brP56lesp4
 08+vtiVrt00OVq2/MnnD+zCfRfHqTm0M/5NP+y+aXirgtDF+46mNnqfv+ZyYf3/Lix+p62PX8Rq
 X/+YBAA==
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some PLLs, such as the HDMI PLL on G12A, require adjusting analog loop
parameters (e.g. CNTL3 to CNTL6) dynamically depending on the computed
multiplier (m) and fractional (frac) values before locking the PLL.

Add an optional prepare_lock() callback to struct meson_clk_pll_data,
invoked in meson_clk_pll_set_rate() right after programming m and frac,
and before enabling/locking the PLL.

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>
---
 drivers/clk/meson/clk-pll.c | 3 +++
 drivers/clk/meson/clk-pll.h | 4 ++++
 2 files changed, 7 insertions(+)

diff --git a/drivers/clk/meson/clk-pll.c b/drivers/clk/meson/clk-pll.c
index 0f729ac1f9da..d233b81887a9 100644
--- a/drivers/clk/meson/clk-pll.c
+++ b/drivers/clk/meson/clk-pll.c
@@ -500,6 +500,9 @@ static int __meson_clk_pll_set_rate(struct clk_hw *hw, unsigned long rate,
 			meson_parm_write(clk->map, &pll->frac_mode, !!frac);
 	}
 
+	if (pll->prepare_lock)
+		pll->prepare_lock(clk, m, frac);
+
 	/* If the pll is stopped, bail out now */
 	if (!enabled)
 		return 0;
diff --git a/drivers/clk/meson/clk-pll.h b/drivers/clk/meson/clk-pll.h
index c8ca0a037413..1d5127c764ca 100644
--- a/drivers/clk/meson/clk-pll.h
+++ b/drivers/clk/meson/clk-pll.h
@@ -10,6 +10,7 @@
 #include <linux/clk-provider.h>
 #include <linux/regmap.h>
 #include "parm.h"
+#include "clk-regmap.h"
 
 struct pll_mult_range {
 	unsigned int	min;
@@ -35,6 +36,9 @@ struct meson_clk_pll_data {
 	const struct pll_mult_range *range;
 	unsigned int frac_max;
 	u8 flags;
+
+	void (*prepare_lock)(struct clk_regmap *clk, unsigned int m,
+			     unsigned int frac);
 };
 
 extern const struct clk_ops meson_clk_pll_ro_ops;

-- 
2.56.1

