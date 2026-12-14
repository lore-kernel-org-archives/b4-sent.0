From: Yong Zhang <zy349931@163.com>
Date: Mon, 14 Dec 2026 18:16:25 +0800
Subject: [PATCH v4 2/2] clk: qcom: clk-rcg2: quiet the init-time
 force-enable timeout
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-b4-rcg-v4-v4-2-6cb064cb7c16@163.com>
References: <20261214-b4-rcg-v4-v4-0-6cb064cb7c16@163.com>
In-Reply-To: <20261214-b4-rcg-v4-v4-0-6cb064cb7c16@163.com>
To: sboyd@kernel.org, andersson@kernel.org
Cc: jbrunet+clk@baylibre.com, linux-clk@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, abelvesa@kernel.org, bmasney+clk@redhat.com, 
 Yong Zhang <zy349931@163.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797243386; l=3454;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=NphSG2+YlGXnyydb7tdMGq/Ssk1fZRbDuLZXNqlMt1I=;
 b=H54TczBZPU2QGYOGEOOG7X3OStFsn82LmY5Ulq1lTnaj3FwDVAcK7YHuFRaUz2stsGbQkMcH2
 +qk0ea18uENAUTAm82nS+yrsSgXCg0inxVuLkAGf2xkRn+bP/bJKWY4
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clk_rcg2_shared_init() parks a shared RCG on the always-on safe source.
The force-enable is set before the RCG is switched away from its previous
parent, so if that parent is not running at registration, the force-enable
times out and logs "RCG did not turn on" even though parking succeeds.

Only the init path is expected to hit this; runtime enable/disable and
rate changes keep the error.  Pass a quiet flag to the force-enable
helper and log the init timeout at debug level.

Fixes: 01a0a6cc8cfd ("clk: qcom: Park shared RCGs upon registration")
Signed-off-by: Yong Zhang <zy349931@163.com>
---
 drivers/clk/qcom/clk-rcg2.c | 22 +++++++++++++++-------
 1 file changed, 15 insertions(+), 7 deletions(-)

diff --git a/drivers/clk/qcom/clk-rcg2.c b/drivers/clk/qcom/clk-rcg2.c
index 9e3d7e5c8..316729dff 100644
--- a/drivers/clk/qcom/clk-rcg2.c
+++ b/drivers/clk/qcom/clk-rcg2.c
@@ -1312,7 +1312,7 @@ const struct clk_ops clk_gfx3d_ops = {
 };
 EXPORT_SYMBOL_GPL(clk_gfx3d_ops);
 
-static int clk_rcg2_set_force_enable(struct clk_hw *hw)
+static int clk_rcg2_set_force_enable(struct clk_hw *hw, bool quiet)
 {
 	struct clk_rcg2 *rcg = to_clk_rcg2(hw);
 	const char *name = clk_hw_get_name(hw);
@@ -1334,7 +1334,10 @@ static int clk_rcg2_set_force_enable(struct clk_hw *hw)
 		udelay(1);
 	}
 
-	pr_err("%s: RCG did not turn on\n", name);
+	if (quiet)
+		pr_debug("%s: RCG did not turn on at init\n", name);
+	else
+		pr_err("%s: RCG did not turn on\n", name);
 	return -ETIMEDOUT;
 }
 
@@ -1352,7 +1355,7 @@ clk_rcg2_shared_force_enable_clear(struct clk_hw *hw, const struct freq_tbl *f)
 	struct clk_rcg2 *rcg = to_clk_rcg2(hw);
 	int ret;
 
-	ret = clk_rcg2_set_force_enable(hw);
+	ret = clk_rcg2_set_force_enable(hw, false);
 	if (ret)
 		return ret;
 
@@ -1427,7 +1430,7 @@ static int clk_rcg2_shared_enable(struct clk_hw *hw)
 	 * Set the update bit because required configuration has already
 	 * been written in clk_rcg2_shared_set_rate()
 	 */
-	ret = clk_rcg2_set_force_enable(hw);
+	ret = clk_rcg2_set_force_enable(hw, false);
 	if (ret)
 		return ret;
 
@@ -1443,7 +1446,7 @@ static int clk_rcg2_shared_enable(struct clk_hw *hw)
 	return clk_rcg2_clear_force_enable(hw);
 }
 
-static void clk_rcg2_shared_disable(struct clk_hw *hw)
+static void clk_rcg2_shared_disable_common(struct clk_hw *hw, bool quiet)
 {
 	struct clk_rcg2 *rcg = to_clk_rcg2(hw);
 
@@ -1461,7 +1464,7 @@ static void clk_rcg2_shared_disable(struct clk_hw *hw)
 	 * the safe source is always on while application processor subsystem
 	 * is online. Therefore, the RCG can safely switch its parent.
 	 */
-	clk_rcg2_set_force_enable(hw);
+	clk_rcg2_set_force_enable(hw, quiet);
 
 	regmap_write(rcg->clkr.regmap, rcg->cmd_rcgr + CFG_REG,
 		     rcg->safe_src_index << CFG_SRC_SEL_SHIFT);
@@ -1509,6 +1512,11 @@ clk_rcg2_shared_recalc_rate(struct clk_hw *hw, unsigned long parent_rate)
 	return clk_rcg2_recalc_rate(hw, parent_rate);
 }
 
+static void clk_rcg2_shared_disable(struct clk_hw *hw)
+{
+	clk_rcg2_shared_disable_common(hw, false);
+}
+
 static int clk_rcg2_shared_init(struct clk_hw *hw)
 {
 	/*
@@ -1535,7 +1543,7 @@ static int clk_rcg2_shared_init(struct clk_hw *hw)
 	 * can never get stuck on or off. This ensures the GDSC can't get
 	 * wedged.
 	 */
-	clk_rcg2_shared_disable(hw);
+	clk_rcg2_shared_disable_common(hw, true);
 
 	return 0;
 }

-- 
2.56.1

