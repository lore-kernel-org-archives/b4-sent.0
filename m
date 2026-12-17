From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Date: Thu, 17 Dec 2026 19:23:58 +0100
Subject: [PATCH RFT v3 09/11] clk: meson: pll: add optional prepare_lock
 callback
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-aml_pll_clock-v3-9-a4a73d5a8d9a@aliel.fr>
References: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
In-Reply-To: <20261217-aml_pll_clock-v3-0-a4a73d5a8d9a@aliel.fr>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Jian Hu <jian.hu@amlogic.com>
Cc: Lucas Tanure <tanure@linux.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Ronald Claveau <linux-kernel-dev@aliel.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1724;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=7DnGO9jz3mvVDsdcsPhzED7TMReP7n87JWsK8jfrTsY=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7aKxuk2mevNt51kWuv6Cn6zm8oWrdfc8IFXSu/IN6OAG
 VuC9X93lLIwiHExyIopsvTPtTzx7vLRM1/3qKfAzGFlAhnCwMUpABN5HM3whzfaiYH9iG8xp9Zd
 96C47xs+rDg1r8hkzSS+Tv/A6zJBAYwMkwW4hd5PdWK83ZzY+/lchP6BglXtygd1tj7tPlA270Q
 YBwA=
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some PLLs, such as the HDMI PLL on G12A, require adjusting analog loop
parameters (e.g. CNTL3 to CNTL6) dynamically depending on the computed
multiplier (m) and fractional (frac) values before locking the PLL.

Add an optional prepare_lock() callback to struct meson_clk_pll_data,
invoked in meson_clk_pll_set_rate() right after programming m, n and
frac, and before enabling/locking the PLL.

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

