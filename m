From: Mayank Raut <msingh2127@gmail.com>
Date: Tue, 22 Dec 2026 09:07:54 +0000
Subject: [PATCH v2 2/4] clk: meson: Allow SoC-specific entries in a shared
 clock table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-sc2-clk-v2-2-028b71d9e1a6@gmail.com>
References: <20261222-sc2-clk-v2-0-028b71d9e1a6@gmail.com>
In-Reply-To: <20261222-sc2-clk-v2-0-028b71d9e1a6@gmail.com>
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Jerome Brunet <jbrunet@baylibre.com>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Kevin Hilman <khilman@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Yu Tu <yu.tu@amlogic.com>, linux-amlogic@lists.infradead.org, 
 linux-clk@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Jian Hu <jian.hu@amlogic.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797930473; l=2331;
 i=msingh2127@gmail.com; s=20261216; h=from:subject:message-id;
 bh=bBF7saU3feEPVb/9T+71Cd54152jOahq8ucBFFlq/08=;
 b=uvHqTPgNcSwNYos+XBrZBfahAdUMkk5gW0PvASOxopgP2paRfLFnrEvCoDlQgr5b8qptYSUEb
 yK+KuqgHEHIDTf/sR6tCmZlN0dwPG7X7r45QasF4opjLyd4Dr5w99/7
X-Developer-Key: i=msingh2127@gmail.com; a=ed25519;
 pk=ovdfAebwOSneWpC4XMCc7d3WfD6+yQ/WxX4HXjHzoWc=
X-Endpoint-Received: by B4 Relay for msingh2127@gmail.com/20261216 with auth_id=1898
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Related controllers can share most clock IDs while implementing only
a few of them differently. Allow a second table to fill holes in the
common one. Use the same lookup for registration and DT consumers so
an absent clock is neither registered nor returned.

This avoids copying the entire S4 peripheral clock list for SC2.

Signed-off-by: Mayank Raut <msingh2127@gmail.com>
---
 drivers/clk/meson/meson-clkc-utils.c | 13 +++++++++++--
 drivers/clk/meson/meson-clkc-utils.h |  2 ++
 2 files changed, 13 insertions(+), 2 deletions(-)

diff --git a/drivers/clk/meson/meson-clkc-utils.c b/drivers/clk/meson/meson-clkc-utils.c
index 870f50548e26..16325b1ca295 100644
--- a/drivers/clk/meson/meson-clkc-utils.c
+++ b/drivers/clk/meson/meson-clkc-utils.c
@@ -12,6 +12,15 @@
 
 #include "meson-clkc-utils.h"
 
+static struct clk_hw *meson_clk_hw_at(const struct meson_clk_hw_data *data,
+				      unsigned int idx)
+{
+	if (data->hws[idx] || !data->soc_hws)
+		return data->hws[idx];
+
+	return data->soc_hws[idx];
+}
+
 struct clk_hw *meson_clk_hw_get(struct of_phandle_args *clkspec, void *clk_hw_data)
 {
 	const struct meson_clk_hw_data *data = clk_hw_data;
@@ -22,7 +31,7 @@ struct clk_hw *meson_clk_hw_get(struct of_phandle_args *clkspec, void *clk_hw_da
 		return ERR_PTR(-EINVAL);
 	}
 
-	return data->hws[idx];
+	return meson_clk_hw_at(data, idx);
 }
 EXPORT_SYMBOL_NS_GPL(meson_clk_hw_get, "CLK_MESON");
 
@@ -40,7 +49,7 @@ static int meson_clkc_init(struct device *dev, struct regmap *map)
 		regmap_multi_reg_write(map, data->init_regs, data->init_count);
 
 	for (i = 0; i < data->hw_clks.num; i++) {
-		hw = data->hw_clks.hws[i];
+		hw = meson_clk_hw_at(&data->hw_clks, i);
 
 		/* array might be sparse */
 		if (!hw)
diff --git a/drivers/clk/meson/meson-clkc-utils.h b/drivers/clk/meson/meson-clkc-utils.h
index ddadf14b4923..baec15dddcac 100644
--- a/drivers/clk/meson/meson-clkc-utils.h
+++ b/drivers/clk/meson/meson-clkc-utils.h
@@ -14,6 +14,8 @@ struct platform_device;
 struct meson_clk_hw_data {
 	struct clk_hw	**hws;
 	unsigned int	num;
+	/* Optional SoC-specific clocks filling holes in hws, also num entries. */
+	struct clk_hw	**soc_hws;
 };
 
 struct clk_hw *meson_clk_hw_get(struct of_phandle_args *clkspec, void *clk_hw_data);

-- 
2.43.0

